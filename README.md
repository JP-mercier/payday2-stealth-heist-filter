# Stealth Heist Filter

SuperBLT mod for PAYDAY 2. Hand-checked stealth heist lists for the Contract Broker and the
CrimeNet lobby search, plus A-Z sorting of the server list. Local only: it changes what you
see, nothing is sent.

## Install

Copy the `Stealth Heist Filter` folder into `PAYDAY 2/mods/`. Requires
[SuperBLT](https://superblt.znix.xyz/).

## Contract Broker

Two extra buttons on the Tactic tab: **Real Stealth** and **High Value**. Vanilla's
"Stealthable" shows a heist if any of its days has a stealth bonus, which lets loud-only heists
such as No Mercy through. These use fixed lists instead.

## CrimeNet filters

Three rows under Tactic in the CrimeNet filters menu:

| Row | Options | Default |
|---|---|---|
| Heist list | Off / Real stealth / High value stealth | Off |
| Always show friends | Off / On | Off |
| Sort by heist | Off / On | On |

**Heist list.** The lobby backend takes one value per filter key, and the heist is a single
numeric job id, so "any of these heists" can't be asked of the server. With a list picked, the
search asks for 200 lobbies (the EOS maximum) with every other vanilla filter still applied,
keeps the ones on the list, and stops at your Maximum servers setting. The list is filled with
matching lobbies instead of fetching the usual amount and thinning it out. Each search logs
`[Stealth Heist Filter] lobby search: N returned, K kept, J joinable` to the BLT log when the
numbers change.

**Always show friends.** A second, friends-only search runs with every normal search. Friends'
lobbies are added to the list whatever the other filters say. They show up one refresh late
(CrimeNet refreshes every 5 s).

**Sort by heist.** Sorts the server list A-Z by heist name (difficulty, then player count, as
tiebreaks) and the Heist dropdown A-Z, with "Any" first.

Vanilla's CrimeNet map shows at most 40 jobs whatever Maximum servers is set to.

## Lists

Job ids with heist names are in `lua/core.lua` (`STEALTH_JOBS`, `HIGH_VALUE_JOBS`). Several ids
per heist cover the variants (pro, day/night, wrappers).

- **Real stealth:** Bank Heist (all), GO Bank, Jewelry Store, Diamond Store, Art Gallery, Car
  Shop, Shadow Raid, Train Heist, Alesso, Four Stores, Nightclub, Ukrainian Job, San Martin
  Bank, Buluc's Mansion, Black Cat, Firestarter, Framing Frame, Election Day, Big Oil, Big
  Bank, The Diamond, Golden Grin, Hoxton Revenge, Scarface Mansion, First World Bank, Diamond
  Heist, Murky Station, Yacht Heist, White House, Shacklethorne Auction, Breakin' Feds, Border
  Crossing, Breakfast in Tijuana, Dragon Heist, Ukrainian Prisoner, Mountain Master, Midland
  Ranch, Lost in Transit, Hostile Takeover, Crude Awakening, and the newer Bain heist `auc`.
- **High value:** Ukrainian Job, Shadow Raid, Big Bank, The Diamond, Golden Grin, Murky
  Station, Shacklethorne Auction, Breakin' Feds, Breakfast in Tijuana, Black Cat, Mountain
  Master, Framing Frame, Election Day, First World Bank, Alesso, Scarface Mansion, `auc`.

Left out on purpose: Rats, Brooklyn Bank, Border Crystals, No Mercy.

## Compatibility

VanillaHUD Plus's FastNet replaces the CrimeNet filter menu and server list functions when it
loads. This mod wraps them afterwards, so it works with and without FastNet.

## Settings

Saved in `saves/stealth_heist_filter.json`.

## License

MIT, see `LICENSE`.
