# Chamrosh Studio — Meta Progression Design Reference

> Design reference only. This file is not a Godot translation and is not loaded at runtime.
> Some values are marked **proposed** and should not be assumed finalized.

| System | Established / Proposed Values |
|---|---|
| Energy maximum | 20 |
| Energy cost per PvP match | 5 |
| Natural regeneration | '+1 every 12 minutes (proposed)' |
| Energy refill | '+5 Energy for 60 Gold (proposed)' |
| Victory reward | 30 Gold + 30 Champion XP |
| Defeat reward | 10 Gold + 10 Champion XP |
| Battle Pass XP | 15 win / 5 defeat (proposed) |
| Champion maximum level | 20 |
| Champion notch capacity | 5 to 20 |
| Battle Pass | 20 tiers, 30-day season (proposed) |
| Gold acquisition | Match rewards, Battle Pass, real-money purchases |
| AI training | Available without online PvP energy |

## Why this file is Markdown instead of CSV

Godot automatically imports `.csv` files as localization/translation files.
The original design CSV used `Established / Proposed Values` as a column header,
which Godot treated as a locale/file suffix and generated an invalid path containing `/`.
Markdown preserves the design reference without entering the translation import pipeline.
