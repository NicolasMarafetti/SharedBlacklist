# Shared Blacklist

**One blacklist shared by all players, for WoW Forever.**

Someone ninja-looted your dungeon, scammed you or left the group at the last boss? Right-click their name, pick a category, and other players get warned when that player joins their group.

## Features

- **Add a player** by right-clicking their name (portrait, group, raid, chat, friends, guild), with the **Add a player** button (type their first and last name), or with `/sbl add First Last`
- WoW Forever names: first name, last name, faction and server type (Normal, PvP, Roleplay, Roleplay PvP, Hardcore)
- Categories: Ninja loot, Toxic, Scam, Left the group, Other, and a short note
- **Alert** with sound when a listed player is in your group or raid, and a line in their **tooltip**
- **Marked portraits**: a red outline and an alert icon on the group and raid frames of listed players; click the icon to open their record
- **Loot log**: who chose Need, Greed, Transmog or Pass on each item in your last 20 dungeons
- **Unusual rolls** (Need on cloth by a class that does not wear cloth, Need on leather by a Warrior or Paladin, Need on crafting materials): a **Report** window shows up right away; the report is marked **Detected by the add-on**, with the rolls of the item as evidence
- **Screenshots**: take one from the report window, or attach your last one
- A list window with search, and edit or remove for your own reports
- English and French

The add-on only warns you. It never kicks, refuses or ignores anyone by itself, and never writes in the chat for you.

## The shared list

The game does not let add-ons talk to the internet. Sharing goes through the small **Shared Blacklist companion app** for Windows. Both the add-on (.zip) and the app can be downloaded from https://shared-blacklist.vercel.app:

1. Run `SharedBlacklist-Setup.exe`: the app installs and opens. The first time it finds the game folder and signs itself up: no account, no code, no question.
2. Let it run while you play: it sits next to the clock and can start with Windows. Its window shows the shared list and the evidence of each report (rolls, screenshots). The list in game updates when you log in or type `/reload`.

Everyone who uses the app shares one list. To keep anyone from smearing someone else, a player only shows up for others once **two different players** reported them, or when a report is **Detected by the add-on** (with the rolls of the item as evidence). You always see your own reports.

The app only reads this add-on's saved data and only writes into the `SharedBlacklist_Data` folder it creates. It never asks for or reads your Battle.net login. Only game data is stored: character name, last name, server type, faction, class, level, guild, category, note, date and in-game screenshots.

Without the app, the add-on works on its own with a local list.

## Commands

| Command | |
|---|---|
| `/sbl` | open or close the list (also the minimap icon: left-click list, right-click loot log) |
| `/sbl add First Last` | add a player (without a name: your target) |
| `/sbl log` | open the loot log |
| `/sbl minimap` | show or hide the minimap icon |
| `/sbl test` | show a test alert |
| `/sbl testroll` | show a test unusual roll |
| `/sbl probe` | check what the game lets the add-on read here (useful in a dungeon, to report a problem) |

## Development

Tests outside the game (Lua VM with simulated WoW API):

```
cd tests
npm install
npm test
```

Design notes: [DESIGN.md](DESIGN.md).
