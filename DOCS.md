# rsg-paletoheist documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
One bank, one heist at a time, in the normal world. The server owns the state of the bank, the crew, how far the gate is burned, what is left in the safe, what every player carries and the pay. Clients report what they do and act out what the server says. Data source: the decompiled story scripts `rural_bank_heist.c` and `rural_bank_setup.c`.

## Requirements
rsg-core 2.14.2 or newer (Discord channel `paletoheist`) and rsg-inventory 2.11.0. Optional: rsg-target (the gate and the safe can then also be used through it), rsg-economy, rsg-reputation 1.2.13, rsg-anticheat.

## The heist
| `phase` | What happens |
|---|---|
| `idle` | The bank is open |
| `held` | Held up. The gate of the vault is shut |
| `vault` | The gate is open and the safe can be emptied |
| `over` | The safe is empty, `HeistMinutes` have passed, or nobody of the crew was on their feet within 100 metres for 45 seconds |
| `closed` | The bank is empty of people until `BankCooldown` has passed since the end. It then opens when nobody is within 40 metres, or 10 minutes later in any case, but never while somebody is in the vault |

- **Crew:** there is no sign-up. Whoever starts it, everybody inside with a weapon in hand at that moment, and whoever burns or fills later is in, up to `MaxCrew`, and gets the cooldown.
- **Gate:** the time burned is kept when somebody stops. The blowtorch is taken from the player who finishes.
- **Safe:** one bag per player at the safe, `PerSecond` dollars a second. A bag of somebody else that was dropped can be carried on top.
- **Knocked out:** the bag drops where the player lies. Everybody of the crew sees it on the map and can pick it up. The time to get away keeps running. Whoever leaves the server with money on them loses it.
- **Silenced weapons:** a shot in the bank starts the heist, silenced or not.

## The sheriffs
- The server decides when a wave comes and asks one crew member's game to make it. It then checks the vehicles and sheriffs (owner, model, number, place), counts who is alive and removes them all.
- A wave comes only while the heist is going on. It waits while more than `maxAlive` would be alive, and is skipped with `skipWithPolice` or more players working as police.
- They are removed when no crew member was on their feet within 200 metres of the bank for 20 seconds, and when the bank closes.

## Pay
- At the meeting point the bag goes through rsg-economy's fare multiplier and is split equally over all crew members on the server, to `PayTo`. Ledger reason: `crime:paletoheist`.
- Later than `EscapeMinutes` after the first money: the bag is lost.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `MaxCrew`, `PlayerCooldown`, `BankCooldown` | Crew size and timers in minutes |
| `MinPolice`, `BlockedJobs`, `Harmless` | Police needed, jobs that cannot take part, and items in hand that do not count as a weapon |
| `AimSeconds`, `AlarmSeconds`, `HeistMinutes` | The hold-up, the alarm and the time limit |
| `Torch` | The item and the seconds to burn through the gate |
| `SafeMoney`, `BagMoney`, `PerSecond`, `PayTo` | The money |
| `EscapeMinutes`, `MeetDistance` | The meeting point |
| `UseTarget`, `Reach` | rsg-target next to the E key, and the distance to the gate and the safe |
| `Sheriffs` | Waves, number, weapons, health and accuracy, or `enabled = false` |
| `Hack` | The computer behind the counter: puzzle, level, delay and lock, or `false` |
| `Reputation` | Points per track, negative to take them, or `false` |
| `Police` | The alert and the mark on the map |
| `BankBlip`, `PanelPosition` | Map and panel |
| `Ace`, `TestCommand` | Staff command and its permission |
| `LogStart`, `LogPaid`, `LogLost`, `LogAdmin` | Discord log switches |

The price of the blowtorch is in rsg-inventory: `Config.Shops.tools`.

`shared/locations.lua` holds the bank, the people, the doors, the vault, the places where the sheriffs stop and the meeting point.

## Why the E key
The work is done with a weapon in hand while sheriffs shoot, so the gate and the safe use the E key like the story does. With `UseTarget` they can be used through rsg-target as well. The meeting point is reached by car, so it is a prompt.

## Commands
`/paletoheist [open]` (`Config.TestCommand`, permission `Config.Ace`). It resets the bank for everybody, also during a heist. Bags that players already carry stay theirs, except the one of whoever uses the command.

## Exports
Server: `IsCarrying(src)` (has money from the bank on them), `GetState()` (`{ phase, alarm }`).

## Database
None of its own. The item is stored in `rsg_items` by rsg-inventory. Heists and cooldowns are not kept after a restart.

## Security
- Position, routing bucket, weapon in hand, job, cooldown, item and being alive are checked on the server, and callbacks are rate limited.
- Burning and filling are counted by the server once a second, only for players who stand in the vault. The safe can never give more than `SafeMoney`.
- The bag is taken off the player before it is paid. Reaching the meeting point faster than 70 m/s on average is refused and reported to rsg-anticheat (`paletoheist_delivery`).
- The server cannot see where a player aims, so a modified client can claim a hold-up without aiming. It still has to stand in the bank with a weapon.
- The people in the bank exist only in each player's own game and cannot be hurt.

## Left out from the story
Scouting and the military hardware mission, the armour and miniguns, the hired crew, the army and the helicopter, the chicken factory, the train and the cutscenes.

## Notes
- Check in game: the vault door (how far it opens is an estimate, `Paleto.doors.vault.open`), the gate and the kick, the people and their animations, the place in front of the gate and the safe, the torch and its flame, the counter door, the alarm, the way the sheriffs arrive and how hard they are, and the meeting point.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## Discord log
Uses the shared webhook system of rsg-core, channel `paletoheist`. Set `set rsg_webhook_paletoheist "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `start`, `paid`, `lost`, `admin` (`Config.LogStart`, `LogPaid`, `LogLost`, `LogAdmin`). Use `/webhooktest paletoheist` to check it.

## 1.0.1: fixes

- The bank check runs less often while the player is unarmed.
- Code cleaned up.

## 1.0.2: police needed
`Config.MinPolice` is now 1, and it counts officers on duty in rsg-police (without rsg-police: everybody working the job). `/paletoheist` skips it, so staff can test alone.

## 1.1.0: security cameras
With rsg-cctv running, the cameras of the bank decide what the police hear when the alarm goes off. Working cameras add a description of the crew. Dark ones leave only the part of the map: no blip and no description. Without rsg-cctv nothing changes.

## 1.2.0: the computer behind the counter
With rsg-puzzles running, somebody of the crew can find the password of the computer behind the counter (`E`). Every wave of sheriffs that is still to come then arrives 45 seconds later. It works once per heist, and is only offered while more sheriffs would come, so not when enough players work as police. Settings: `Config.Hack`. The place is an estimate, please check it in game: `Paleto.computer` in `shared/locations.lua`.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
