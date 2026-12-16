-- Shared Blacklist : textes.
-- L["English text"] renvoie la traduction de la langue du jeu, ou le texte
-- anglais s'il n'y en a pas.

local _, ns = ...

local translations = {}

translations.frFR = {
    -- Catégories
    ["Ninja loot"] = "Ninja loot",
    ["Toxic"] = "Toxique",
    ["Scam"] = "Arnaque",
    ["Left the group"] = "Abandon",
    ["Other"] = "Autre",

    -- Choix de butin
    ["Need"] = "Besoin",
    ["Greed"] = "Cupidité",
    ["Transmog"] = "Transmo",
    ["Pass"] = "Passer",
    ["No choice yet"] = "Pas encore choisi",
    ["Hidden by the game"] = "Caché par le jeu",

    -- Liste
    ["%s added (%s)."] = "%s ajouté (%s).",
    ["%s updated."] = "%s modifié.",
    ["%s removed from the list."] = "%s retiré de la liste.",
    ["%d change(s) refused by the server: %s"] = "%d modification(s) refusée(s) par le serveur : %s",

    -- Menu du clic droit
    ["Add to the blacklist"] = "Ajouter à la liste noire",
    ["Edit my report…"] = "Modifier mon signalement…",
    ["Remove my report"] = "Retirer mon signalement",
    ["… and %d more"] = "… et %d autre(s)",
    ["Remove %s from the Shared Blacklist?"] = "Retirer %s de la Shared Blacklist ?",

    -- Fenêtre d'ajout
    ["Add to the Shared Blacklist"] = "Ajouter à la Shared Blacklist",
    ["Edit my report"] = "Modifier mon signalement",
    ["Category (required)"] = "Catégorie (obligatoire)",
    ["Note (optional)"] = "Note (facultative)",
    ["Save"] = "Enregistrer",
    ["Cancel"] = "Annuler",
    ["Level %d"] = "Niveau %d",
    ["Evidence: %s on %s (%s, %s)"] = "Preuve : %s sur %s (%s, %s)",

    -- Alerte
    ["Blacklisted player in your group"] = "Joueur de la liste noire dans ton groupe",
    ["In your group:"] = "Dans ton groupe :",
    ["by %s, %s"] = "par %s, %s",
    ["Shared Blacklist: %s is in your group (%s)"] = "Shared Blacklist : %s est dans ton groupe (%s)",
    ["The game hides the name of %d group member(s) here: they cannot be checked until you leave the instance."] = "Le jeu cache ici le nom de %d membre(s) du groupe : impossible de les vérifier avant la sortie de l'instance.",
    ["Need on Linen Cloth"] = "Besoin sur Étoffe de lin",

    -- Journal des jets
    ["Loot log"] = "Journal des jets",
    ["%s on %s (%s)"] = "%s sur %s (%s)",
    ["%d item(s), %d Need by others"] = "%d objet(s), %d Besoin des autres",
    ["%d hidden by the game"] = "%d caché(s) par le jeu",
    ["in progress"] = "en cours",
    ["No item rolled yet."] = "Aucun objet tiré au sort pour l'instant.",
    ["won"] = "gagné",
    ["Report"] = "Signaler",
    ["Clear the log"] = "Vider le journal",
    ["Clear the whole loot log?"] = "Vider tout le journal des jets ?",
    ["Who chose what in your last 20 dungeons. Click a dungeon to open or close it."] = "Qui a choisi quoi dans tes 20 derniers donjons. Clique sur un donjon pour l'ouvrir ou le fermer.",
    ["No dungeon recorded yet.\n\nIn a dungeon or raid, every Need, Greed or Pass is noted here. After the run, click “Report” next to a player to add them with the roll as evidence."] = "Aucun donjon noté pour l'instant.\n\nEn donjon ou en raid, chaque Besoin, Cupidité ou Passer est noté ici. Après la sortie, clique sur « Signaler » à côté d'un joueur pour l'ajouter avec le jet comme preuve.",
    ["The loot log is turned off (see the box below)."] = "Le journal des jets est désactivé (case en bas).",

    -- Fenêtre principale
    ["Blacklist (%d)"] = "Liste noire (%d)",
    ["Edit"] = "Modifier",
    ["Remove"] = "Retirer",
    ["evidence"] = "preuve",
    ["not sent yet"] = "pas encore envoyé",
    ["local"] = "local",
    ["shared"] = "partagé",
    ["disputed"] = "contesté",
    ["No match."] = "Aucun résultat.",
    ["The list is empty.\n\nTo add someone, right-click their name (portrait, group, raid or chat) and choose “Add to the blacklist”, or click “Add a player”."] = "La liste est vide.\n\nPour ajouter quelqu'un, fais un clic droit sur son nom (portrait, groupe, raid ou chat) et choisis « Ajouter à la liste noire », ou clique sur « Ajouter un joueur ».",
    ["Last sync: %s"] = "Dernière synchro : %s",
    ["shared list"] = "liste commune",
    ["only you see it until a 2nd player reports them"] = "visible par toi seul tant qu'un 2e joueur ne l'a pas signalé",
    ["reported by %d players"] = "signalé par %d joueurs",
    ["Local list only: the companion app has not synced yet, nothing is shared."] = "Liste locale seulement : l'application compagnon n'a pas encore synchronisé, rien n'est partagé.",
    ["%d change(s) waiting to be sent"] = "%d modification(s) en attente d'envoi",
    ["The list only updates at login or /reload, never in real time."] = "La liste ne se met à jour qu'à la connexion ou au /reload, jamais en temps réel.",
    ["Alert when in my group"] = "Alerte dans mon groupe",
    ["Sound"] = "Son",
    ["Tooltip line"] = "Ligne dans l'infobulle",
    ["Mark group frames"] = "Repère sur les portraits",
    ["Click to open their record."] = "Clic : ouvrir sa fiche.",
    ["Minimap icon"] = "Icône de la minimap",

    -- Icône de la minimap
    ["%d player(s) in the list"] = "%d joueur(s) dans la liste",
    ["Never synced (local list)"] = "Jamais synchronisé (liste locale)",
    ["Left-click: the list"] = "Clic gauche : la liste",
    ["Right-click: the loot log"] = "Clic droit : le journal des jets",
    ["Drag: move this icon"] = "Glisser : déplacer l'icône",

    -- Commandes
    ["Right-click a player and choose “Add to the blacklist”. Other commands:"] = "Clic droit sur un joueur, puis « Ajouter à la liste noire ». Autres commandes :",
    ["open or close the list"] = "ouvrir ou fermer la liste",
    ["add a player (without a name: your target)"] = "ajouter un joueur (sans nom : ta cible)",
    ["open the loot log"] = "ouvrir le journal des jets",
    ["show or hide the minimap icon"] = "afficher ou cacher l'icône de la minimap",
    ["show a test alert"] = "afficher une alerte de test",
    ["check what the game lets the add-on read here"] = "vérifier ce que le jeu laisse lire ici",
    ["You cannot add yourself."] = "Tu ne peux pas t'ajouter toi-même.",
    ["“%s” is not a valid character name."] = "« %s » n'est pas un nom de personnage valide.",
    ["First Last"] = "Prénom Nom",
    ["show a test unusual roll"] = "afficher un jet anormal de test",

    -- Identité
    ["Normal (PvE)"] = "Normal (JcE)",
    ["PvP"] = "JcJ",
    ["Roleplay"] = "Jeu de rôle",
    ["Roleplay PvP"] = "Jeu de rôle JcJ",
    ["Hardcore"] = "Hardcore",
    ["same first name as %s?"] = "même prénom que %s ?",

    -- Fenêtre d'ajout
    ["Check the last name"] = "Vérifie le nom de famille",
    ["First name"] = "Prénom",
    ["Last name"] = "Nom",
    ["Faction"] = "Faction",
    ["Server type"] = "Type de serveur",
    ["Choose a category."] = "Choisis une catégorie.",
    ["Type a valid first name (letters only)."] = "Tape un prénom valide (lettres seulement).",
    ["The last name must be a single word of letters."] = "Le nom doit être un seul mot, en lettres.",
    ["Screenshots (sent by the companion app)"] = "Captures d'écran (envoyées par l'application)",
    ["Take a screenshot"] = "Prendre une capture",
    ["Attach my last screenshot (%s)"] = "Joindre ma dernière capture (%s)",
    ["No recent screenshot"] = "Aucune capture récente",
    ["The screenshot failed."] = "La capture d'écran a échoué.",
    ["Screenshot taken at %s"] = "Capture d'écran du %s",
    ["already shared"] = "déjà partagée",
    ["to send"] = "à envoyer",
    ["Detected by the add-on"] = "Détecté par l'add-on",
    ["%d screenshot(s)"] = "%d capture(s)",
    ["Add a player"] = "Ajouter un joueur",

    -- Jets anormaux
    ["Report unusual rolls"] = "Signaler les jets anormaux",
    ["Unusual roll spotted"] = "Jet anormal repéré",
    ["Later"] = "Plus tard",
    ["%d more waiting"] = "%d autre(s) en attente",
    ["%d unusual"] = "%d anormal(aux)",
    ["Test"] = "Test",
    ["Need on cloth armor: a %s does not wear cloth"] = "Besoin sur de l'armure en tissu : un %s ne porte pas de tissu",
    ["Need on leather armor: a %s wears mail"] = "Besoin sur de l'armure en cuir : un %s porte de la maille",
    ["Need on a crafting material"] = "Besoin sur un composant d'artisanat",
    ["Loot log: %d item(s) recorded in %s, %d unusual roll(s). Right-click the minimap icon to review them."] = "Journal des jets : %d objet(s) noté(s) dans %s, %d jet(s) anormal(aux). Clic droit sur l'icône de la minimap pour les revoir.",

    ["Probe saved. Type /reload to write it to the SavedVariables."] = "Résultat gardé. Tape /reload pour l'écrire dans les SavedVariables.",
}

local active = translations[(GetLocale and GetLocale()) or "enUS"]

ns.L = setmetatable({}, {
    __index = function(_, key)
        return (active and active[key]) or key
    end,
})

function ns.IsFrench()
    return active == translations.frFR
end
