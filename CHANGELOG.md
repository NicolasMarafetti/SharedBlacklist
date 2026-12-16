# Shared Blacklist

## 0.3.0

- One list shared by all players: no more circles or invite codes. The companion app signs itself up the first time, without any question.
- A player shows up for others once two different players reported them, or when the add-on detected an unusual roll. Your own reports always show, with "only you see it" until a second player reports them.
- The record shows how many players reported someone.
- Loot log: the rolls are now also read from the loot messages of the chat ("X has selected Need for…", "Need Roll - 54 for… by X"), in the language of the game. On WoW Forever the game's loot history stays empty, so nothing was recorded before and the **Report** window never showed up.
- `/sbl probe` shows how many loot messages were recognised; the last 30 loot messages are kept in the saved data to help understand what the game sends.

## 0.2.0

- First version for testing.
- Add a player by right-clicking their name (portrait, group, raid, chat, friends, guild), with the **Add a player** button of the window (type the first and last name), or with `/sbl add First Last`. When adding from a right-click, the first and last name stay editable so you can check them.
- WoW Forever names: players are recorded with their first name, last name, faction and server type (Normal, PvP, Roleplay, Roleplay PvP, Hardcore).
- Categories: Ninja loot, Toxic, Scam, Left the group, Other, plus a short note.
- Alert with sound when a listed player is in your group or raid, and a line in their tooltip.
- Listed players are marked on the group and raid frames: a pulsing red outline and an alert icon. Hover the icon to see the report, click it to open their record.
- Loot log: who chose Need, Greed, Transmog or Pass on each item in your last 20 dungeons.
- Unusual rolls (Need on cloth by a class that does not wear cloth, Need on leather by a Warrior or Paladin, Need on crafting materials) show a **Report** window right away. Such reports are marked **Detected by the add-on**, with the rolls of the item as evidence.
- Screenshots: take one from the report window, or attach your last one. The companion app sends it with the report. Each screenshot has a **Remove** button, also for screenshots already shared (up to 8 per report).
- Sharing goes through the Shared Blacklist companion app; without it the list stays on your computer.
- English and French.
