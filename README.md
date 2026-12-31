# rsg-paletoheist

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

A bank robbery at the Blaine County Savings Bank in Paleto Bay, for 1 to 4 players. The people in the bank, the vault gate, the torch, the safe, the alarm, the places where the sheriffs stop and the meeting point come from the game's own story mission. The bank is part of the base game, so no MLO is needed.

## How it works
1. Buy a **blowtorch** at YouTool ($250).
2. Walk into the bank and hold a weapon on somebody for a second, or fire a shot. Everybody with a weapon in hand inside the bank is in on it. The alarm goes off after 2 seconds.
3. Go behind the counter and burn through the gate of the vault (`E`, 40 seconds). It uses up the blowtorch. When one player stops, another player with a blowtorch can go on.
4. Fill your bags at the safe (`E`). There is $5,000 in it, a bag holds $2,500, and two players can fill at the same time. The safe locks itself 8 minutes after the start.
5. Sheriffs arrive 45 seconds after the alarm, and again after 2 and 3.5 minutes. They only go after the crew.
6. Bring the money to the meeting point behind the liquor store in Sandy Shores within 20 minutes. Everybody of the crew who is online gets the same part of each bag.

Whoever is knocked out drops their bag. The others of the crew can pick it up.

`X` stops burning or filling.

## Install
1. Requires rsg-core 2.14.2 or newer (it adds the Discord channel) and rsg-inventory 2.11.0 (it sells the blowtorch and tells the server what is in your hand). rsg-target, rsg-economy and rsg-reputation (1.2.13 adds the text) are used when they run.
2. Add `ensure rsg-paletoheist` to server.cfg after rsg-core and rsg-inventory.
3. No database tables and nothing to import. The item `blowtorch` (1,200 g, stacks to 2) is made on the first start.

Settings: `shared/config.lua`. The bank is in `shared/locations.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

To try it (permission `rsg.admin`): `/paletoheist` makes the bank ready again, clears your cooldown and sets a waypoint. `/paletoheist open` also starts the heist with the gate already open.

See DOCS.md for details.

## rsg-banking
The branch in Paleto Bay keeps working as a bank. The stolen money does not come out of the accounts of players, nor out of the vault of the branch's owner.

## Police and reputation
- When the alarm goes off, everybody working as police gets a message and a mark on the map for 4 minutes. With 2 or more players working as police, no computer-controlled sheriffs are sent. At least 1 officer has to be on duty before it can start (`Config.MinPolice`).
- Whoever is working as police or medic cannot take part.
- **Reputation:** everybody who is paid gets 10 Street points and loses 10 Citizen points, once per heist, when rsg-reputation is running. Change it with `Config.Reputation`, or set it to `false`.

## Discord log
Uses the shared webhook system of rsg-core, channel `paletoheist`. Set `set rsg_webhook_paletoheist "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: heists started (`Config.LogStart`), money shared (`Config.LogPaid`), money lost (`Config.LogLost`) and the staff command (`Config.LogAdmin`).

## 1.0.1: fixes

- The bank check runs less often while the player is unarmed.
- Code cleaned up.

## 1.1.0: security cameras
With rsg-cctv running, the cameras of the bank decide what the police hear when the alarm goes off. Working cameras add a description of the crew. Dark ones leave only the part of the map: no blip and no description. Without rsg-cctv nothing changes.

## 1.2.0: the computer behind the counter
With rsg-puzzles running, somebody of the crew can find the password of the computer behind the counter (`E`). Every wave of sheriffs that is still to come then arrives 45 seconds later. It works once per heist, and is only offered while more sheriffs would come, so not when enough players work as police. Settings: `Config.Hack`. The place is an estimate, please check it in game: `Paleto.computer` in `shared/locations.lua`.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
