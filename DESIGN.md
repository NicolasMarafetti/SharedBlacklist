# Shared Blacklist : conception

Statut : **phase 1 codée** (cercles privés d'amis). Phase 2 (liste publique modérée) **conçue, pas codée** (section 8).

Dossiers et identifiants : `SharedBlacklist`, `SharedBlacklist_Data`, `SharedBlacklistDB`, commande `/sbl`.
Dépôts : add-on `github.com/NicolasMarafetti/SharedBlacklist` (public), serveur + application `github.com/NicolasMarafetti/shared-blacklist`.
Serveur : `https://shared-blacklist.vercel.app` (Vercel + Neon, Francfort).

## 0. Ce qui a été vérifié, et ce qui reste à vérifier en jeu

| API / événement | Source | Statut |
|---|---|---|
| `LOOT_HISTORY_UPDATE_DROP` + `C_LootHistory.GetSortedInfoForDrop` → `rollInfos[]` (`playerName`, `playerClass`, `state`, `roll`, `isWinner`, `isSelf`) | ForeverDungeonJournal, Better Loot Rolls | existe sur Forever |
| `Enum.EncounterLootDropRollState` | idem | existe |
| `UnitName(unit)` → prénom, **nom de famille** | TradeSkillMaster (`SessionInfo.lua`) | existe sur Forever |
| `C_GameRules.IsGameRuleActive(Enum.GameRule.PvPRuleset / RPRuleset / HardcoreRuleset)` | TradeSkillMaster | existe sur Forever ; repli : mots du nom interne du royaume |
| `issecretvalue(v)` | Wowhead Looter, ForeverDungeonJournal | existe ; appelé sur tout ce qui vient d'une unité, du chat ou du butin |
| `Menu.ModifyMenu("MENU_UNIT_…")`, `TooltipDataProcessor` | API Retail | **à vérifier en jeu** (`/sbl probe` compte les menus modifiés) |
| `PartyFrame.MemberFrameN`, `CompactUnitFrame_UpdateAll` (repères sur les portraits, `Markers.lua`) | API Retail | **à vérifier en jeu** (`/sbl probe`, ligne « group frames ») |
| Noms et jets des autres joueurs **dans** un donjon | — | **inconnu** : `/sbl probe` en donjon le dira |
| `Screenshot()`, `SCREENSHOT_SUCCEEDED` | API Retail | **à vérifier en jeu** |

Si le jeu rend secrets les noms ou les jets en donjon, l'add-on le montre (« Caché par le jeu ») et relit l'historique à la sortie. Pas de contournement.

L'add-on **n'utilise pas** : journal de combat, messages d'add-on, envoi dans le chat. Il avertit, il n'exclut ni ne refuse jamais personne tout seul.

## 1. Les trois composants

```
Jeu ──(SavedVariables, à la déconnexion ou /reload)──► Application ──HTTPS + jeton──► Serveur Next.js / Neon
Jeu ◄──(SharedBlacklist_Data\Data.lua, lu au chargement)── Application ◄────────────── Serveur
```

- **`SharedBlacklist`** (add-on) : interface, alertes, journal des jets, file d'envoi. SavedVariables : `SharedBlacklistDB`.
- **`SharedBlacklist_Data`** (add-on de données) : créé et réécrit **uniquement par l'application** (`.toc` + `Data.lua`). Il n'est pas dans le paquet CurseForge : une mise à jour de l'add-on ne l'efface donc pas.
- **Application compagnon** : lit seulement `WTF\Account\*\SavedVariables\SharedBlacklist.lua` (sans exécuter le Lua), écrit seulement dans `Interface\AddOns\SharedBlacklist_Data\`, lit les captures du dossier `Screenshots` qui sont jointes à un signalement. Aucun identifiant Battle.net.

Accusé de réception sans écrire dans les SavedVariables : chaque modification locale a une référence unique (`ref`). L'application envoie toute la file à chaque synchronisation ; le serveur ne l'applique qu'une fois ; `Data.lua` liste les `ref` acceptées (`acked`) ou refusées (`rejected`) ; au chargement suivant, l'add-on les retire de sa file.

## 2. Identité d'un joueur sur WoW Forever

Prénom + nom de famille (« Harald Köttgrotta ») + **règles du serveur** (Normal, PvP, Roleplay, Roleplay PvP, Hardcore) + région. Il n'y a pas de royaumes nommés : un royaume par ensemble de règles et par région. On note aussi la faction (Alliance/Horde).

- Clé dans l'add-on : `"harald köttgrotta@PVP"` (minuscules, accents compris). Clé serveur : `"harald köttgrotta@PVP@EU"`.
- Nom de famille illisible (menus du chat, etc.) : recherche par prénom seul, affichée comme « même prénom que … ? ».
- Un joueur rencontré en groupe est sur nos règles ; à l'ajout par nom, faction et règles se choisissent (par défaut les nôtres).

## 3. SavedVariables : `SharedBlacklistDB` (par compte, schéma 2)

```lua
SharedBlacklistDB = {
  schema = 2, seq = 12,
  settings = { alert = true, sound = true, tooltip = true, markers = true, rollLog = true, detect = true },
  outbox = {
    ["Agouha Naincroyable:1797294395:7"] = {
      op = "add", seq = 7, at = 1797294395, author = "Agouha Naincroyable",
      player = { name = "Harald", surname = "Köttgrotta", ruleset = "PVP", region = "EU",
                 faction = "Alliance", class = "PALADIN", level = 22 },
      category = "NINJA", note = "Besoin sur du tissu",
      evidence = {
        { kind = "roll_log", instance = "Les Mortemines", boss = "Edwin VanCleef", at = …, itemID = 6795,
          itemName = "…", player = "Harald Köttgrotta", class = "PALADIN", choice = "NEED", roll = 87,
          detected = "CLOTH_NOT_CLASS", rolls = { { name, surname, class, choice, roll, winner }, … } },
        { kind = "screenshot", at = 1797294410 },
      },
    },
    -- op = "edit" { id, category, note, evidence } ; op = "remove" { id }
  },
  rollLog = { … 20 sorties au plus, 300 objets chacune },
  minimap = { angle = 200 }, probes = { … résultats de /sbl probe },
}
```

Migration du schéma 1 (version 0.1.0, « royaume » à la place du nom de famille) au premier chargement.

## 4. `SharedBlacklist_Data\Data.lua`

```lua
SharedBlacklist_Data = {
  format = 2, syncedAt = 1797300000,
  group = { id = "…", name = "Les copains" },
  acked = { ["Agouha Naincroyable:1797294395:7"] = "<id du signalement>" },
  rejected = { ["…"] = "not_author" },
  entries = {
    { id, name, surname, ruleset, region, faction, class, level, guild, category, note,
      author = "Agouha Naincroyable", createdAt, updatedAt,
      disputed, hasEvidence, detected, screenshots, mine },
  },
}
```

## 5. Jets anormaux (« Détecté par l'add-on »)

Règles volontairement prudentes (un Besoin, jamais le sien) :

| Règle | Cas |
|---|---|
| `CLOTH_NOT_CLASS` | Besoin sur une armure en tissu (hors capes) par une classe qui n'en porte pas (tout sauf mage, prêtre, démoniste) |
| `LEATHER_NOT_CLASS` | Besoin sur une armure en cuir par un guerrier ou un paladin |
| `NEED_TRADE_GOODS` | Besoin sur un composant d'artisanat |

Une petite fenêtre « Jet anormal repéré » propose **Signaler** tout de suite (désactivable). Le signalement porte les jets de l'objet en preuve et le serveur le marque `source = addon_detected`.

Limite honnête : la preuve vient des fichiers du joueur, qu'il peut modifier à la main. C'est un indice fort, pas une preuve infalsifiable.

## 6. Postgres (Neon) : tables

`server/src/lib/db/schema.ts` (Drizzle), migrations dans `server/drizzle/`, appliquées à chaque déploiement.

- `members` (une personne, un jeton ; `token_hash` SHA-256 seulement), `groups` (`kind` private/public), `memberships` (`role` owner/moderator/member), `invites` (`code_hash`, expiration 7 jours, 10 usages).
- `players` (`key` unique, nom, nom de famille, règles, région, faction, classe, niveau, guilde).
- `reports` (groupe, joueur, auteur, personnage de l'auteur, `client_ref` unique par auteur, catégorie, note ≤ 120, `source` manual/addon_detected, `status` active/disputed/removed). Un seul signalement actif par auteur, joueur et groupe.
- `evidence` (`kind` roll_log/screenshot, `client_key` contre les doublons, `payload` jsonb, `detected`, `taken_at`), `screenshots` (image JPEG/PNG ≤ 4 Mo en `bytea`).
- `rate_limits` (limitation de débit partagée entre les fonctions serverless).

## 7. API (`/api/v1`)

Authentification : `Authorization: Bearer sbl_…` (32 octets aléatoires). Validation zod ; texte nettoyé (pas de `|`, pas de retours à la ligne).

| Méthode | Route | Qui | Rôle |
|---|---|---|---|
| GET | `/api/health` | public | serveur et base |
| POST | `/groups` | public (5/h par adresse) ou membre | `{ groupName, memberName }` → cercle + jeton (si nouveau) + code d'invitation |
| POST | `/join` | public (20/h par adresse) ou membre | `{ code, memberName }` → jeton (si nouveau) + cercle |
| GET / PATCH | `/me` | membre | qui suis-je, mes cercles / changer son nom |
| POST | `/me/token` | membre | nouveau jeton (l'ancien ne marche plus) |
| POST | `/groups/:id/invites` | membre | nouveau code |
| GET | `/groups/:id/members` | membre | membres, nombre de signalements |
| DELETE | `/groups/:id/members/:memberId` | propriétaire, ou soi-même | retire le membre et ses signalements du cercle |
| POST | `/sync` | membre | `{ groupId, ops }` → `{ acked, rejected, entries, uploads, syncedAt }` (idempotent) |
| GET | `/reports/:id` | membre du cercle | détail et preuves |
| PUT / GET | `/evidence/:id/screenshot` | auteur / membre du cercle | envoyer / lire une capture |

Pas de secret d'administration : n'importe qui peut créer son cercle privé (limité en débit).

## 8. Application compagnon

`companion/` (Node.js + TypeScript), aussi en exécutable autonome `SharedBlacklist.exe` (Node SEA). Réglages et jeton : `%APPDATA%\SharedBlacklist\config.json`.

- Double-clic : la première fois, trouve le dossier du jeu, propose de rejoindre (code) ou de créer un cercle ; ensuite surveille les SavedVariables (toutes les 3 s) et synchronise à chaque changement, plus toutes les 5 minutes pour les ajouts des amis.
- Commandes : `creer-cercle`, `rejoindre`, `inviter`, `membres`, `retirer`, `quitter-cercle`, `synchroniser`, `surveiller`, `voir "Prénom Nom" [--captures]`, `statut`, `dossier-wow`, `renommer`, `nouveau-jeton`.
- Captures : le serveur dit lesquelles manquent (`uploads`) ; l'application cherche dans `Screenshots` le fichier `WoWScrnShot_MMJJAA_HHMMSS.jpg` pris à cette heure (± 10 s) et l'envoie.

## 9. Phase 2 (conçue, pas codée)

- Liste publique = un groupe `kind = 'public'`, rejoint sans code.
- Un signalement public entre en attente de relecture, **preuve obligatoire** (jets du journal ou capture). Les `moderator` approuvent ou rejettent ; chaque action va dans un journal de modération (`moderation_log` : signalement, acteur, action, motif, date).
- Expiration par défaut (`expires_at`, 90 jours) pour qu'un joueur ne reste pas marqué indéfiniment.
- Contestation : table `disputes` (signalement, motif ≤ 500, statut open/upheld/rejected, résolu par, date) ; le statut `disputed` existe déjà et l'add-on l'affiche. La personne signalée pourra contester via une page web, sans compte.
- Un signalement d'un cercle privé ne passe jamais dans la liste publique sans une nouvelle soumission explicite.
- Les captures publiques sortiraient de Postgres vers un stockage d'objets (Vercel Blob) avec liens signés.
