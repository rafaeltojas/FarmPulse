# Farm Pulse

Track the estimated gold per hour of a farming session in World of Warcraft Forever. Choose between the standard Auction House-style window and a small translucent tracker with a thin bronze border.

[What's new in each version](CHANGELOG.md)

## Install

1. Download **FarmPulse-x.y.z.zip** from the [latest release](https://github.com/rafaeltojas/FarmPulse/releases/latest).
2. Extract the **FarmPulse** folder into `World of Warcraft\_forever_\Interface\AddOns\`.
3. Open the tracker with the minimap button or `/farmpulse`. Drag its title bar to move it.

## Resize the tracker

The **Standard** layout is the default. To switch, right-click the tracker's header, then select **Minimal** or **Standard**. You can also type `/farmpulse layout minimal` or `/farmpulse layout standard`. The choice is saved per character. Switching layouts keeps your session running.

**Minimal** shows gold per hour, the estimated total and elapsed time. Hover over the numbers for the location, item value, looted coins and pricing source. The text controls below let you manage the session or open **Items** and **History**. Click the active detail tab again to collapse it.

Open the game's **Edit Mode** from the **Esc** menu. The **Farm Pulse scale** slider previews sizes from **60% to 150%** in steps of 5%. Choose **Reset to 100%** to restore the original size. Scale is saved immediately for the current character. If the tracker was hidden, it appears for the preview and hides again when you leave Edit Mode.

During normal play, right-click the tracker's title bar or type `/farmpulse scale` to open the same slider. To set a size directly, type a percentage such as `/farmpulse scale 85`.

## Track a session

Personal loot and coins appear on the left for six seconds, even with the tracker closed or the session paused. Only loot collected during an active session contributes to its totals.

Click **Start session** while farming. **Pause** and **Resume** control the active time. The tracker adds looted coins to the estimated value of items you loot or gather. It uses the higher of the vendor price and the last available Auctionator quote for eligible items. Poor-quality and soulbound-on-pickup items use vendor value. Auctionator is optional.

Use the navigation bar inside the tracker to switch between **Session**, **Items** and **History**. **Items** shows quantities, pricing sources and item tooltips. **Save session** records the location, active time, total value and estimated gold per hour for this character. In **History**, choose **Sessions** to browse individual runs or **By spot** to compare locations by total gold divided by total active time. Click **Session** or click the active detail tab again to return to the compact view.

## XP and dungeon resets

Both layouts show **XP / hour**, **XP left**, **Last pull** and **Level in** while your character is leveling. Start a session to measure XP from all sources, including quests. The rate and time-to-level estimate use active session time. Last pull counts XP gained during the most recent combat, including awards arriving just after combat ends. Level-capped characters see only the dungeon rows. Saved sessions with XP show the amount and rate in the History tooltip.

**Runs / 24h** counts dungeon copies observed on this character over the past 24 hours. **Resets / h** shows available entries for the current or most recently visited dungeon, followed by the estimated time until one entry returns. The counter runs between sessions and survives logout. It recognizes confirmed resets and different instance copies when an NPC identifier is available. Re-entering the same observed copy uses the same entry. Runs before installation or while the addon was disabled can be missing. The hourly estimate follows the [Forever dungeon hotfix](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-november-25-2026/2403040/14).

To start another run, leave the instance and click **Reset dungeons** beneath the dungeon counters. The game asks for confirmation and resets all eligible instances. In a group, the leader performs the reset. Your farm session keeps running, and the tracker counts the next entry into a fresh copy.

## Releases

The version comes from `FarmPulse/FarmPulse.toc`. Pushing a new version to `main` runs the Lua 5.1 checks and publishes an installable ZIP. To build the same archive locally, run `python tools/package.py`.
