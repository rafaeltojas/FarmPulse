# Farm Pulse

Track the estimated gold per hour of a farming session in World of Warcraft Forever. The compact tracker uses the game's window, tabs and Auction House styling.

## Install

1. Download **FarmPulse-x.y.z.zip** from the [latest release](https://github.com/rafaeltojas/FarmPulse/releases/latest).
2. Extract the **FarmPulse** folder into `World of Warcraft\_forever_\Interface\AddOns\`.
3. Open the tracker with the minimap button or `/farmpulse`. Drag its title bar to move it.

## Resize the tracker

Open the game's **Edit Mode** from the **Esc** menu. The **Farm Pulse scale** slider previews sizes from **60% to 150%** in steps of 5%. Choose **Reset to 100%** to restore the original size. Scale is saved immediately for the current character. If the tracker was hidden, it appears for the preview and hides again when you leave Edit Mode.

During normal play, right-click the tracker's title bar or type `/farmpulse scale` to open the same slider. To set a size directly, type a percentage such as `/farmpulse scale 85`.

## Track a session

Personal loot and coins appear on the left for six seconds, even with the tracker closed or the session paused. Only loot collected during an active session contributes to its totals.

Click **Start session** while farming. **Pause** and **Resume** control the active time. The tracker adds looted coins to the estimated value of items you loot or gather. It uses the higher of the vendor price and the last available Auctionator quote for eligible items. Poor-quality and soulbound-on-pickup items use vendor value. Auctionator is optional.

Use the navigation bar inside the tracker to switch between **Session**, **Items** and **History**. **Items** shows quantities, pricing sources and item tooltips. **Save session** records the location, active time, total value and estimated gold per hour for this character. In **History**, choose **Sessions** to browse individual runs or **By spot** to compare locations by total gold divided by total active time. Click **Session** or click the active detail tab again to return to the compact view.

## Releases

The version comes from `FarmPulse/FarmPulse.toc`. Pushing a new version to `main` runs the Lua 5.1 checks and publishes an installable ZIP. To build the same archive locally, run `python tools/package.py`.
