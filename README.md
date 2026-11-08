# Bagnon Bagshui

A [Bagnon](https://github.com/Jaliborc/Bagnon) extension that makes Bagnon's bags and bank look and work like [Bagshui](https://github.com/veechs/Bagshui), the Vanilla 1.12 inventory addon.

Built for WoW Forever (Interface 16001). Requires Bagnon.

## Features

- Rule-based auto-categories ported from Bagshui (Food, Drink, Health, Mana, Buffs, Trade Goods, Quest Items, Bind on Equip, Class Items, and more)
- Groups laid out in right-aligned rows, items filling from the bottom-right
- All empty slots collapsed into one "Empty" slot with a count
- Item badges: new (starburst), stack count up/down (arrows), quest item (?)
- Unusable items tinted red (already known recipes green), with optional unusable and quality badges
- Colorblind Mode: always shows the quality and unusable badges
- All of Bagshui's rule functions, including `Usable()`, `ProfessionCraft()`/`ProfessionReagent()` (recorded when you open a profession window), `PeriodicTable()` (the sets Bagshui's default categories use, see `ATTRIBUTIONS.md`), `Outfit()` (Equipment Manager, ItemRack, Outfitter) and `Wishlist()` (built-in wishlist from the Edit Mode item menu, plus AtlasLoot's)
- Localization table (`locale/enUS.lua`); food and drink are recognized on any client language
- Highlight Changes: dims everything except new or changed items
- Edit mode: show all groups, move groups between rows, assign items to categories
- Bagshui toolbar and menu, sort orders, Bagshui's art

Not yet implemented: Catalog, the Categories/Sort Orders/Profiles editor windows, translations other than English, PeriodicTable sets beyond the ones listed above.

## Install

Copy this folder to `Interface/AddOns/Bagnon_Bagshui`, then restart the client or log out to character select so it is detected. Disable `Bagnon_ItemGroups` if installed.

## Usage

- `/bagshui` (or `/bshui`): toggle on/off
- `/bagshui edit`: edit mode
- Top-left bag icon in the window opens the menu

## Credits

Category rules, default profile, sort orders, layout logic and art are derived from Bagshui by veechs (MIT). Data and logic credits in `ATTRIBUTIONS.md`, icon credits in `Images/ATTRIBUTIONS-Bagshui.md`.
