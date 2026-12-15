# SharedBlacklist : proposition de conception (à valider)

Statut : **proposition**, rien n'est codé.

Nom retenu : **Shared Blacklist** (titre affiché, `## Title:` du .toc). Dossiers et identifiants : `SharedBlacklist`, `SharedBlacklist_Data`, `SharedBlacklistDB`, commande `/sbl`.

## 0. Ce qui a été vérifié, et ce qui reste à vérifier en jeu

| API / événement | Source | Statut |
|---|---|---|
| `LOOT_HISTORY_UPDATE_DROP(encounterID, lootListID)` + `C_LootHistory.GetSortedInfoForDrop` → `rollInfos[]` (`playerName`, `playerClass`, `state`, `roll`, `isWinner`, `isSelf`) | utilisé par ForeverDungeonJournal (installé, `Systems/RunLog.lua`) et Better Loot Rolls | **existe sur Forever** |
| `Enum.EncounterLootDropRollState` (NeedMainSpec, NeedOffSpec, Transmog, Greed, Pass, NoRoll) | idem | existe |
| `CHAT_MSG_LOOT` + chaînes `LOOT_ROLL_NEED`, `LOOT_ROLL_GREED`, `LOOT_ROLL_PASSED`… | Etiquette, ForeverDungeonJournal | existe ; **peut être « secret » en instance** |
| `issecretvalue(v)` | Wowhead Looter, ForeverDungeonJournal | existe, à appeler sur tout ce qui vient d'une unité, du chat ou du butin |
| `Menu.ModifyMenu("MENU_UNIT_…")`, `TooltipDataProcessor` (type Unit) | API Retail 11.x, `TooltipDataProcessor` déjà utilisé par GearAutopilot | probable, **à vérifier** |
| Noms des membres du groupe (`UnitName("partyN")`) **dans** un donjon | — | **inconnu** : les noms de créatures sont secrets en instance, ceux des joueurs à vérifier |
| Jets des autres joueurs (`playerName`, `state`) **dans** un donjon | aucun auteur ne l'a testé | **inconnu** |

Conséquence : le premier livrable de l'add-on contient une commande `/sbl probe` qui affiche, en donjon, ce qui est lisible ou secret. Si les jets ou les noms sont secrets en instance, je te le dis et on adapte (par exemple : lire l'historique `/loot` après la sortie du donjon, quand il n'est plus secret). Pas de contournement.

Ce que l'add-on **n'utilise pas** : journal de combat, messages d'add-on (`SendAddonMessage`, bloqués en instance de toute façon), envoi dans le chat.

## 1. Les trois composants

```
Jeu ──(SavedVariables à /reload)──► App compagnon ──HTTPS + jeton──► Serveur Next.js / Neon
Jeu ◄──(Data.lua lu à /reload)───── App compagnon ◄────────────────── Serveur
```

- `SharedBlacklist` : logique, interface, journal des jets. SavedVariables : `SharedBlacklistDB`.
- `SharedBlacklist_Data` : un seul fichier `Data.lua`, **réécrit uniquement par l'app**. Jamais modifié par le jeu.
- L'app ne lit que `WTF\Account\*\SavedVariables\SharedBlacklist.lua` et n'écrit que `SharedBlacklist_Data\Data.lua`.

Accusé de réception sans écrire dans les SavedVariables : l'add-on donne à chaque modification locale un identifiant (`ref`). L'app l'envoie, puis écrit dans `Data.lua` la liste des `ref` acceptées. Au `/reload` suivant, l'add-on les retire de sa file d'attente.

## 2. SavedVariables : `SharedBlacklistDB` (par compte)

```lua
SharedBlacklistDB = {
  schema = 1,
  settings = { alert = true, sound = true, tooltip = true, rollLog = true },
  window = { point = "CENTER", x = 0, y = 0 },

  -- Modifications locales pas encore confirmées par le serveur (file d'envoi)
  outbox = {
    ["Agouha-Ysondre-1797294395-1"] = {          -- ref : auteur + horodatage + compteur
      op = "add",                                 -- "add" | "edit" | "remove"
      seq = 1,                                    -- ordre des opérations
      id = nil,                                   -- id serveur (pour edit / remove)
      at = 1797294395,
      author = "Agouha-Ysondre",                  -- personnage qui a fait le signalement
      player = {
        name = "Toto", realm = "Ysondre",         -- royaume normalisé (sans espaces)
        faction = "Alliance", class = "MAGE", level = 24, guild = "Les Fous",
      },
      category = "NINJA",                         -- NINJA | TOXIC | SCAM | ABANDON | OTHER
      note = "Besoin sur Étoffe de lin x3",       -- 120 caractères max
      -- Facultatif, si le signalement vient du journal des jets : liste des jets
      -- copiés en entier (le journal ne garde que 20 sorties). Signaler le même
      -- joueur une deuxième fois ajoute un jet à la liste.
      evidence = {
        { kind = "roll_log", instance = "Les Mortemines", boss = "Edwin VanCleef",
          at = 1797292000, itemID = 2589, itemName = "Étoffe de lin",
          player = "Toto-Ysondre", choice = "NEED", roll = 87,
          rolls = { { name = "Toto", realm = "Ysondre", class = "MAGE", choice = "NEED", roll = 87, winner = true } } },
      },
    },
  },

  -- Liste locale : sert aussi sans app (add-on testable seul)
  localOnly = false,   -- true tant qu'aucune synchro n'a eu lieu

  -- Journal des jets : 20 dernières sorties en donjon
  rollLog = {
    { key = "r12", instance = "Les Mortemines", difficulty = 1,
      startedAt = 1797290000, endedAt = 1797293000,
      drops = {
        { item = "|cffffffff|Hitem:2589::...|h[Étoffe de lin]|h|r", quality = 1,
          winner = "Toto-Ysondre",
          rolls = { { name = "Toto-Ysondre", class = "MAGE", choice = "NEED", roll = 87 },
                    { name = "Agouha-Ysondre", class = "PALADIN", choice = "GREED", roll = 12 } } },
      } },
  },
}
```

Clé d'un joueur partout : `Nom-Royaume` (royaume normalisé comme `GetNormalizedRealmName()`), affiché « Nom Royaume ».

## 3. `SharedBlacklist_Data\Data.lua` (écrit par l'app)

Sur le modèle de TSM AppHelper : une seule table littérale, pas de code. L'app échappe toutes les chaînes (guillemets, `\`, retours à la ligne, `|` des codes couleur WoW).

```lua
-- Généré par SharedBlacklist Companion. Ne pas modifier : réécrit à chaque synchro.
SharedBlacklist_Data = {
  format = 1,
  syncedAt = 1797294395,                         -- affiché dans l'add-on
  appVersion = "0.1.0",
  group = { id = "8f2c…", name = "Les amis d'Agouha" },
  acked    = { ["Agouha-Ysondre-1797294395-1"] = "c1d0…" },   -- ref -> id serveur
  rejected = { ["Agouha-Ysondre-1797290000-4"] = "NOT_AUTHOR" },
  entries = {
    { id = "c1d0…", name = "Toto", realm = "Ysondre", faction = "Alliance",
      class = "MAGE", level = 24, guild = "Les Fous",
      category = "NINJA", note = "Besoin sur Étoffe de lin x3",
      author = "Agouha", authorRealm = "Ysondre",
      createdAt = 1797294395, updatedAt = 1797294395,
      disputed = false, hasEvidence = true,
      mine = true },          -- écrit par le membre de ce jeton : modifiable en jeu
  },
}
```

`SharedBlacklist.toc` déclare `## OptionalDeps: SharedBlacklist_Data` pour que les données soient chargées avant. L'add-on fusionne `entries` (partagées) et `outbox` (en attente, marquées « non envoyé »).

## 4. Postgres (Neon) : prêt pour la phase 2

```sql
-- Un « membre » = un jeton. Aucune donnée réelle : juste un nom de personnage principal.
create table members (
  id            uuid primary key default gen_random_uuid(),
  display_name  text not null,               -- ex. "Agouha-Ysondre"
  token_hash    text not null unique,        -- sha256 du jeton, jamais le jeton
  created_at    timestamptz not null default now(),
  revoked_at    timestamptz
);

create type group_kind as enum ('private', 'public');      -- public = phase 2
create table groups (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  kind        group_kind not null default 'private',
  created_by  uuid not null references members(id),
  created_at  timestamptz not null default now()
);

create type member_role as enum ('owner', 'moderator', 'member');
create table memberships (
  group_id   uuid references groups(id) on delete cascade,
  member_id  uuid references members(id) on delete cascade,
  role       member_role not null default 'member',
  joined_at  timestamptz not null default now(),
  primary key (group_id, member_id)
);

create table invites (
  code_hash   text primary key,              -- sha256 du code
  group_id    uuid not null references groups(id) on delete cascade,
  created_by  uuid not null references members(id),
  expires_at  timestamptz,
  max_uses    int,
  uses        int not null default 0,
  revoked_at  timestamptz
);

-- Le joueur signalé (données de jeu uniquement)
create table players (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  realm      text not null,
  faction    text, class text, level int, guild text,
  updated_at timestamptz not null default now(),
  unique (name, realm)
);

create type report_category as enum ('NINJA', 'TOXIC', 'SCAM', 'ABANDON', 'OTHER');
-- Phase 1 : 'active' puis 'removed'. Phase 2 : pending_review -> approved / rejected, expired.
create type report_status as enum ('active', 'pending_review', 'approved', 'rejected', 'removed', 'expired');
create table reports (
  id               uuid primary key default gen_random_uuid(),
  group_id         uuid not null references groups(id) on delete cascade,
  player_id        uuid not null references players(id),
  author_id        uuid not null references members(id),
  author_character text not null,            -- personnage qui a signalé
  category         report_category not null,
  note             varchar(120),
  status           report_status not null default 'active',
  client_ref       text not null,            -- ref de l'add-on : envoi idempotent
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  expires_at       timestamptz,              -- phase 2 : entrées qui expirent
  unique (author_id, client_ref)
);
create index on reports (group_id, updated_at);

create type evidence_kind as enum ('roll_log', 'screenshot');   -- screenshot = phase 2
create table evidence (
  id          uuid primary key default gen_random_uuid(),
  report_id   uuid not null references reports(id) on delete cascade,
  kind        evidence_kind not null,
  payload     jsonb not null,                -- roll_log : instance, date, objets, choix de chacun
  storage_url text,                          -- phase 2 (Vercel Blob)
  created_at  timestamptz not null default now()
);

create type dispute_status as enum ('open', 'upheld', 'rejected');
create table disputes (
  id           uuid primary key default gen_random_uuid(),
  report_id    uuid not null references reports(id) on delete cascade,
  opened_by    uuid references members(id),  -- phase 2 : null si la personne signalée conteste via un formulaire
  reason       varchar(500) not null,
  status       dispute_status not null default 'open',
  resolved_by  uuid references members(id),
  resolved_at  timestamptz,
  created_at   timestamptz not null default now()
);

-- Journal de modération (qui a fait quoi) : utile dès la phase 1 pour les retraits
create table moderation_log (
  id          bigserial primary key,
  report_id   uuid references reports(id) on delete set null,
  actor_id    uuid not null references members(id),
  action      text not null,                 -- remove, restore, approve, reject, resolve_dispute…
  reason      text,
  created_at  timestamptz not null default now()
);
```

Accès ORM : Drizzle (léger, marche bien avec Neon serverless). À remplacer par ce que tu utilises déjà si tu préfères.

## 5. API du serveur (`/api/v1`, Next.js Route Handlers)

Authentification : `Authorization: Bearer <jeton>`. Jeton aléatoire de 32 octets, stocké haché.

| Méthode | Route | Qui | Rôle |
|---|---|---|---|
| POST | `/groups` | `ADMIN_SECRET` (phase 1) | créer un groupe ; renvoie le jeton du propriétaire et un code d'invitation |
| POST | `/join` | public, limité en débit | `{ inviteCode, displayName }` → `{ token, group }` |
| GET | `/me` | membre | qui suis-je, mes groupes, mon rôle |
| POST | `/groups/:id/invites` | owner | nouveau code (expiration, nombre d'usages) |
| DELETE | `/groups/:id/members/:memberId` | owner | exclure un membre (son jeton ne marche plus) |
| GET | `/groups/:id/reports?since=<iso>` | membre | entrées actives + entrées retirées depuis `since` (pour les effacer côté client) |
| POST | `/groups/:id/reports/sync` | membre | lot d'opérations de l'outbox `[{ ref, op, … }]` → `{ acked, rejected }`, idempotent grâce à `ref` |
| PATCH | `/reports/:id` | auteur | modifier catégorie / note |
| DELETE | `/reports/:id` | auteur ou owner | retrait (statut `removed`, ligne gardée + `moderation_log`) |
| POST | `/reports/:id/disputes` | membre | contester `{ reason }` |
| POST | `/disputes/:id/resolve` | owner | `upheld` (l'entrée est retirée) ou `rejected` |

Validation avec zod ; limites : note 120 caractères, nom 2–12 lettres, catégorie de l'enum.

## 6. App compagnon (Node.js + TypeScript, Windows, ligne de commande)

- `sbl-companion join <code> <Personnage-Royaume>` : appelle `/join`, enregistre le jeton dans `%APPDATA%\SharedBlacklist\config.json` (chiffré avec DPAPI si possible).
- `sbl-companion` : surveille `WTF\Account\*\SavedVariables\SharedBlacklist.lua` (chokidar), lit la table Lua (parseur Lua, pas d'exécution), envoie l'outbox, télécharge la liste, réécrit `Data.lua` (écriture atomique : fichier temporaire puis renommage). Synchro aussi toutes les 5 minutes pour récupérer les ajouts des amis.
- Plus tard : icône dans la barre des tâches, lancement au démarrage.

## 7. Phase 2 (conçue, pas codée)

Liste publique = un groupe `kind = 'public'`. Un signalement y entre en `pending_review`, avec preuve obligatoire (`evidence` : journal des jets, capture via Vercel Blob). Les `moderator` l'approuvent ou le rejettent (`moderation_log`). `expires_at` par défaut à 90 jours. Contestation ouverte à la personne signalée (formulaire web, `disputes.opened_by = null`). Les entrées d'un cercle privé ne passent jamais dans la liste publique sans une nouvelle soumission.
