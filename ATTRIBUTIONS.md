# Attributions

Bagnon_Bagshui ports code, data and art from [Bagshui](https://github.com/veechs/Bagshui) by veechs (MIT, see `Images/LICENSE-Bagshui.txt`). Bagshui's own credits are in `Images/ATTRIBUTIONS-Bagshui.md`.

## Data
* `periodictable.lua`:
  * `Tokens` and `Tokens.*` sets: Bagshui `Config/PeriodicTable.lua` (MIT).
  * `Consumable.Bandage` (with its `Basic`, `Alterac`, `Arathi`, `Warsong` subsets) and `Misc.Antivenom`: item ID lists from the Misc element of PeriodicTable 1.x by [Tekkub](https://github.com/TekNoLogic), as bundled with Bagshui (`Libs/PeriodicTable`). PeriodicTable carries no license file, so only the sets that Bagshui's default categories use are included, not the whole library.

## Logic
* Unusable item detection (`usable.lua`) follows Bagshui `ItemInfo:IsUsable()`, which is based on [EquipColor](https://github.com/mrrosh/EquipColor) by Mr_Rosh.
* Profession crafts/reagents tracking (`character.lua`) follows Bagshui `Components/Character.lua`.
