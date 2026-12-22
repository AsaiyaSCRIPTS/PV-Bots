# PV-Bots

Two bot scripts for the KINZARO radar (relay.worst.homes), to compare.

| File | What it is |
|---|---|
| `Test-Bot.lua` | Their PVFINDER V3 scanner (catalog, zones, Halloween eggs, light mode, teleport), with everything that talked to their services replaced by our relay's bot routes. Bots show on the dashboard Bots tab, follow our hunts, and report full lists (robbed works). |
| `Current-Bot.lua` | Our own PV-Radar script (same as W-LOADER `PV-Radar`), set to always use its own bot. |

## Running a bot

Bots keep using the usual line. While the test runs, `PV-Radar` hands bot mode over to `Test-Bot.lua`:

```lua
getgenv().Kinzaro_BOT = true; loadstring(game:HttpGet("https://raw.githubusercontent.com/AsaiyaSCRIPTS/W-LOADER/refs/heads/main/PV-Radar"))()
```

To run our own bot instead, add `getgenv().Kinzaro_BOT_SCRIPT = "current"` before it, or load `Current-Bot.lua`.

Options for both: `getgenv().Kinzaro_BOT_HOP = false` (stay in one server), `getgenv().Kinzaro_BOT_LIGHT = false` (keep drawing the game). The old `PV_BOT` names still work.

## Ending the test

Remove the `TEST (Dec 20, 2026)` block near the top of W-LOADER `PV-Radar`, or point it at `Current-Bot.lua`.
