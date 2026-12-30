![Spawn Inside cover: a driver sits in a teal coupe by the beach at sunset](images/SpawnInside.png)

# Spawn Inside

**Order a car through Scooter Bros and start in the driver's seat.** A free GTA VI story mode mod for Windows, by ywsav.

When the delivery cuts away, Spawn Inside waits for the game to come back and puts you behind the wheel of the car you ordered. If the car just appears nearby without a cutscene, you stay on foot.

[**Download 0.1.4**](https://github.com/ywsav/SpawnInside/releases/download/v0.1.4/SpawnInside-0.1.4.zip) · [Install](#install) · [Not working?](#not-working) · [Changelog](CHANGELOG.md) · [**Join the Discord**](https://discord.gg/Pkmt8JjHfd)

## Install

You need GTA VI build 1.0.2.1 on Windows, in offline story mode, with [VISE](https://github.com/letilav0/VISE/releases) and its Luau plugin turned on.

1. Close the game.
2. Open your runner's folder, the one that contains `vise.ini`.
3. Copy the `scripts` folder from the zip into it. You should end up with `scripts/SpawnInside.luau`. Merge the folders, don't replace yours.
4. Start story mode and order a car like you normally would. There are no keybinds, menus or settings.

**Tried an earlier test build?** Move the old file out of `scripts` first, even if it has a different name. Keep only one copy.

**To uninstall,** close the game and delete `scripts/SpawnInside.luau`. Leave the rest of the `scripts` folder alone.

## What to expect

- The game still picks the car, its upgrades and where it's delivered. Spawn Inside never creates a second car.
- It leaves you on foot if someone is in the driver's seat, the car is moving, or more than one car nearby matches. Just get in as usual.
- It only tries once per delivery.
- **It can miss a delivery,** mostly if you pick a car very quickly on the phone. Taking a moment on the car's page helps it notice.

## What has been tested

| Runner | Status |
|---|---|
| **VODKA RDNA** with VISE 1.2.0 | Working: a full delivery put the player in the right car |
| VIctory Bogdy 3.2.0 and 3.2.0 Deluxe | Files checked only, not tested in the game |
| LMB, LARP and other Windows runners with VISE | Untested, please tell me how it goes |
| Linux, macOS, ViceHook without VISE | Not supported |

## Not working?

| Problem | Try this |
|---|---|
| Nothing happens after a cutscene | Check that `vise.log` says `[Spawn Inside 0.1.4] ready`. If not, the file is in the wrong folder or Luau is off. |
| You stayed on foot, no cutscene | That's normal. It only works after a delivery that cuts away. |
| It worked once, then missed | Order again and stay on the car's page for a second. |

Still stuck? Post on [Discord](https://discord.gg/Pkmt8JjHfd) with the car you ordered, your runner and VISE version, whether you were already in a car, and whether the screen cut away. Copy the lines with `[Spawn Inside` from `vise.log` **before you start the game again**, and remove any personal info.

## Credits and license

Thanks to the Kerosene Scooter Bros preview contributors, including Daniel210191, for documenting the phone selection layout. The download contains no game files, Kerosene files or VISE files. The cover is AI-generated artwork, not a screenshot.

Copyright (c) 2026 ywsav (Aries). All rights reserved. Free to use in single-player, and to feature in videos and streams with credit. No reuploads, packs, edited releases or selling without written permission. See [LICENSE.txt](LICENSE.txt).

An unofficial fan project, not affiliated with Rockstar Games or Take-Two Interactive.
