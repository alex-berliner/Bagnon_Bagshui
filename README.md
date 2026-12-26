# Bagnon Bagshui

A [Bagnon](https://github.com/Jaliborc/Bagnon) extension that makes Bagnon's bags and bank look and work like [Bagshui](https://github.com/veechs/Bagshui), the Vanilla 1.12 inventory addon.

Built for WoW Forever (Interface 16001). Requires Bagnon.

![Bags with auto-categorized groups](Screenshots/bags.png)

![Account-wide Catalog](Screenshots/catalog.png)

## Features

- Rule-based auto-categories ported from Bagshui (Food, Drink, Health, Mana, Buffs, Trade Goods, Quest Items, Bind on Equip, Class Items, and more)
- Groups laid out in right-aligned rows, items filling from the bottom-right
- Compact Rows (on by default): a row moves up into the row below when there is room, so the window stays as short as possible
- The window keeps its size while open (it only grows if items no longer fit) and resizes when reopened
- All empty slots collapsed into one "Empty" slot with a count
- Item badges: new (starburst), stack count up/down (arrows), quest item (?)
- Unusable items tinted red (already known recipes green), with optional unusable and quality badges
- Colorblind Mode: always shows the quality and unusable badges
- All of Bagshui's rule functions, including `Usable()`, `ProfessionCraft()`/`ProfessionReagent()` (recorded when you open a profession window), `PeriodicTable()` (the sets Bagshui's default categories use, see `ATTRIBUTIONS.md`), `Outfit()` (Equipment Manager, ItemRack, Outfitter) and `Wishlist()` (built-in wishlist from the Edit Mode item menu, plus AtlasLoot's)
- Localization table (`locale/enUS.lua`); food and drink are recognized on any client language
- Highlight Changes: dims everything except new or changed items
- Edit mode: show all groups, move groups between rows, assign items to categories
- Bagshui toolbar and menu, sort orders, Bagshui's art
- Optional currency display next to the money (off by default): turn on Settings > Design: View > Currencies, then mark currencies "Show on Backpack" in the character window's Currency tab
- Deposit All Materials button in the bank toolbar and main menu (Bagnon's deposit: left click deposits, right click for options)
- Settings window (menu > Settings, or `/bagshui settings`) with Bags and Bank tabs: sizing, colors, view toggles, stock change timer, window scale and lock
- Categories manager: create, duplicate, edit and delete custom categories; edit or reset built-ins; rule editor with validation and an Add Rule Function menu; directly assigned item list; shows which groups use each category
- Sort Orders manager: create, duplicate, edit and delete custom sort orders with Bagshui's sort fields, per-field direction and reversed word order; custom orders appear in the group menu and the default sort order setting
- Profiles: named Structure (groups, rows, empty slot stacking, default sort order) and Design (sizes, colors, view) profiles, picked per character for the bags and the bank; create, copy, rename, replace and delete them in the Profiles manager; new characters get a copy of the default profile
- Import/Export: share profiles, categories and sort orders as text in Bagshui's export format (compressed and encoded, or readable)
- Catalog: account-wide, searchable list of every item on every character (bags, keyring, bank, equipped) from Bagnon's cache, with per-character and per-location counts; sort by name, quality or count, or group by type or character

Not yet implemented: translations other than English (Bagshui ships English only), PeriodicTable sets beyond the ones listed above.

## Install

Copy this folder to `Interface/AddOns/Bagnon_Bagshui`, then restart the client or log out to character select so it is detected. Disable `Bagnon_ItemGroups` if installed.

## Usage

- `/bagshui` (or `/bshui`): toggle on/off
- `/bagshui edit`: edit mode
- `/bagshui settings`: settings window
- `/bagshui catalog [search]`: account-wide inventory
- Top-left bag icon in the window opens the menu

## Credits

Category rules, default profile, sort orders, layout logic and art are derived from Bagshui by veechs (MIT). Data and logic credits in `ATTRIBUTIONS.md`, icon credits in `Images/ATTRIBUTIONS-Bagshui.md`.
