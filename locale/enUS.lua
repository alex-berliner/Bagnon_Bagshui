--[[
	Bagnon_Bagshui: localization (enUS, the default)
	Port of Bagshui Locale/enUS.lua and Components/Localization.lua. Bagshui only ships enUS, so there are no
	translations to port; instead, on non-English clients strings that have a Blizzard global equivalent use it,
	and the tooltip/name strings that rules match against come from the client's own data where possible:
	- spell names (C_Spell.GetSpellName) for food, drink and Well Fed;
	- Blizzard global strings (ITEM_BIND_QUEST, ITEM_SPELL_KNOWN, ...).

	To translate, add locale/<locale>.lua after this file in the TOC:
		local ADDON, ns = ...
		ns:AddLocale('deDE', { Food = 'Essen', ... })
	Keys are the left-hand names below (plus the ones in core.lua). Missing keys fall back to English.
	Strings ending in "Identifier" are matched against item names or tooltips by the built-in category rules;
	text between slashes is a Lua pattern and its magic characters must stay intact.
--]]

local ADDON, ns = ...
local L = ns.L or {}
ns.L = L

local LOCALE = GetLocale and GetLocale() or 'enUS'
local ENGLISH = LOCALE:sub(1, 2) == 'en'

-- Blizzard global string on non-English clients (free translation), English text otherwise
local function G(global, text)
	local value = not ENGLISH and _G[global]
	return (type(value) == 'string' and value ~= '') and value or text
end

-- the client's name for a spell, so it matches item use spells on every locale
local function SpellName(spellID, text)
	local name
	if C_Spell and C_Spell.GetSpellName then
		name = C_Spell.GetSpellName(spellID)
	elseif GetSpellInfo then
		name = GetSpellInfo(spellID)
	end
	return (type(name) == 'string' and name ~= '') and name or text
end

local strings = {
	-- core.lua strings with Blizzard equivalents
	Bank = G('BANK', L.Bank or 'Bank'),
	Keyring = G('KEYRING', L.Keyring or 'Keyring'),
	Settings = G('SETTINGS', L.Settings or 'Settings'),
	Search = G('SEARCH', L.Search or 'Search'),
	Character = G('CHARACTER', L.Character or 'Character'),
	Category = G('CATEGORY', L.Category or 'Category'),
	Delete = G('DELETE', L.Delete or 'Delete'),
	Hide = G('HIDE', L.Hide or 'Hide'),
	New = G('NEW', L.New or 'New'),

	-- Settings (Bagshui Config/Settings.lua names). menus.lua's existing labels have keys here for the Settings window.
	Setting_windowMaxColumns = 'Maximum Columns',
	Setting_itemSize = 'Item Size',
	Setting_defaultSortOrder = 'Default Sort Order',
	Setting_stackEmptySlots = 'Stack Empty Slots',
	Setting_showGroupLabels = 'Show Group Labels',
	Setting_itemActiveQuestBadges = 'Active Quest Badges',
	Setting_hearthInFooter = 'Hearthstone in Footer',
	Setting_bank = 'Use Bagshui for the Bank',
	Setting_ResetStructure = 'Reset Structure',
	Setting_itemUsableColors = 'Unusable Item Tinting',
	Setting_itemUsableColors_TooltipText = 'Apply red/green overlay for unusable/learned items.',
	Setting_itemUsableBadges = 'Unusable Item Badges',
	Setting_itemUsableBadges_TooltipText = 'Show icons in the top left for unusable/learned items.',
	Setting_itemQualityBadges = 'Item Quality Badges',
	Setting_itemQualityBadges_TooltipText = 'Show icons in the bottom left for item rarity levels.',
	Setting_colorblindMode = 'Colorblind Mode',
	Setting_colorblindMode_TooltipText = 'Always show item quality and unusable badges regardless of Design settings.',
	Setting_EnabledBy_ColorblindMode = 'Enabled because Colorblind Mode is on.',
	Menu_Settings_Tinting = 'Item Tinting',
	Menu_Settings_Badges = 'Item Badges',
	Menu_Settings_Accessibility = 'Accessibility',

	-- Item menu
	AddToWishlist = 'Add to Wishlist',

	-- Edit Mode tooltips
	SelectNewLocation = 'Select a new location.',
	NoneAssigned = 'None assigned',
	MoveGroup = 'Move Group',
	GroupMenu = 'Group Menu',
	MoveItem = 'Move Item',
	ItemMenu = 'Item Menu',

	-- Built-in categories (Bagshui Config/Categories.lua)
	Uncategorized = 'Uncategorized',
	GrayItems = 'Gray Items',
	EmptySlots = 'Empty Slots',
	Consumables = 'Consumables',
	Buffs = 'Buffs',
	Food = 'Food',
	Drink = 'Drink',
	FoodSlashDrink = 'Food/Drink',
	FoodBuffs = 'Food Buffs',
	Elixirs = 'Elixirs',
	Potions = 'Potions',
	HealthPotions = 'Health Potions',
	ManaPotions = 'Mana Potions',
	Health = 'Health',
	Mana = 'Mana',
	Scrolls = 'Scrolls',
	Runes = 'Runes',
	Juju = 'Juju',
	WeaponBuffs = 'Weapon Buffs',
	Gear = 'Gear',
	MyGear = 'My Gear',
	Other = 'Other',
	SoulboundGear = 'Soulbound Gear',
	EquippedGear = 'Equipped Gear',
	BindOnEquip = 'Bind on Equip',
	Armor = 'Armor',
	Weapons = 'Weapons',
	Recipes = 'Recipes',
	ProfessionCrafts = 'Profession Crafts',
	ProfessionReagents = 'Profession Reagents',
	Category_ProfessionBags = 'Profession Bags (Trained)',
	Category_ProfessionBagsAll = 'Profession Bags (All)',
	Category_ProfessionCrafts = 'Profession Crafts (Learned Recipes)',
	Category_ProfessionReagents = 'Profession Reagents (Learned Recipes)',
	TradeTools = 'Trade Tools',
	QuestItems = 'Quest Items',
	ActiveQuestItems = 'Active Quest Items',
	Teleports = 'Teleports',
	Disguises = 'Disguises',
	FirstAid = 'First Aid',
	TradeGoods = 'Trade Goods',
	Explosives = 'Explosives',
	Keys = 'Keys',
	Mounts = 'Mounts',
	Companions = 'Companions',
	ClassReagents = 'Class Reagents',
	ClassItems = 'Class Items',
	ClassBooks = 'Class Books',
	TurtleWoWGlyphs = 'Turtle WoW Glyphs',

	-- Default structure group names (Bagshui Config/Profiles.lua)
	MountsSlashCompanions = 'Mounts/Companions',
	Junk = 'Junk',
	Empty = 'Empty',
	PotionsSlashRunes = 'Potions/Runes',
	Misc = 'Misc',

	-- Sort orders (Bagshui Config/SortOrders.lua)
	SortOrder_Default = 'Standard',
	SortOrder_Default_NameRev = 'Standard - Reversed Item Names',
	SortOrder_Default_MinLevel = 'Standard with Minimum Level',
	SortOrder_Default_MinLevelNameRev = 'Standard with Minimum Level - Reversed Item Names',
	SortOrder_Manual = 'Manual (Bag/Slot# Only)',

	-- Matched against item names by built-in category rules (Bagshui NameIdentifier_*)
	NameIdentifier_AntiVenom = 'Anti-Venom',
	NameIdentifier_Bandage = 'Bandage',
	NameIdentifier_Elixir = 'Elixir',
	NameIdentifier_Firestone = 'Firestone',
	NameIdentifier_FrostOil = 'Frost Oil',
	NameIdentifier_HallowedWand = 'Hallowed Wand',
	NameIdentifier_Juju = 'Juju',
	NameIdentifier_ManaOil = 'Mana Oil',
	NameIdentifier_Poison = 'Poison',
	NameIdentifier_Potion = 'Potion',
	NameIdentifier_Scroll = '/^scroll of/',
	NameIdentifier_ShadowOil = 'Shadow Oil',
	NameIdentifier_SharpeningStone = 'Sharpening Stone',
	NameIdentifier_Soulstone = 'Soulstone',
	NameIdentifier_Spellstone = 'Spellstone',
	NameIdentifier_TurtleWoWGlyph = 'Glyph',
	NameIdentifier_Weightstone = 'Weightstone',
	NameIdentifier_WizardOil = 'Wizard Oil',

	-- Matched against tooltips by built-in category rules (Bagshui TooltipIdentifier_*)
	TooltipIdentifier_Food = 'Must remain seated while eating',
	TooltipIdentifier_Drink = 'Must remain seated while drinking',
	TooltipIdentifier_Buff_WellFed = ENGLISH and 'well fed' or SpellName(19705, 'well fed'),
	TooltipIdentifier_Buff_AlsoIncreases = 'also increases your',
	TooltipIdentifier_PotionHealth = '/restores [%d.,]+ to [%d.,]+ health/',
	TooltipIdentifier_PotionMana = '/restores [%d.,]+ to [%d.,]+ mana/',
	TooltipIdentifier_QuestItem = ITEM_BIND_QUEST or 'Quest Item',
	TooltipIdentifier_Mount = 'Use: Summons and dismisses a rideable',
	TooltipIdentifier_MountAQ40 = 'Use: Emits a high frequency sound',
	TooltipIdentifier_Companion = 'Right Click to summon and dismiss your',

	-- Item use spell names, locale-safe because they come from the client (ItemSpell() rule)
	SpellIdentifier_Food = SpellName(433, 'Food'),
	SpellIdentifier_Drink = SpellName(430, 'Drink'),

	-- Messages
	Error_UnknownRuleFunction = 'unknown rule function or variable "%s"',
	Error_RuleAssignment = 'rules cannot assign variables',
	Error_RuleInCategory = 'rule error in category "%s": %s',
	Error_PeriodicTableNoArguments = 'PeriodicTable() needs at least one set name',
	Error_PeriodicTableUnknownSet = 'PeriodicTable set "%s" is not included in Bagnon_Bagshui',
	Error_ItemSpellNoArguments = 'ItemSpell() needs at least one spell name or ID',
	Error_Outfits = 'could not read outfits:',
	Error_LayoutFailed = 'layout failed, please report:',
	NotPorted = '%s is not available in this port.',

	-- Slash commands
	Slash_On = 'on',
	Slash_Off = 'off (Bagnon layout restored)',
	Slash_StructureReset = 'structure reset.',
	Slash_AllReset = 'structure, assignments and custom categories reset.',
	Slash_MaxColumns = 'maximum columns:',
	Slash_Help = {
		'/bagshui - turn the Bagshui look on or off',
		'/bagshui reset - reset the bag and bank structure (groups and rows)',
		'/bagshui resetall - also forget item assignments, hidden items and custom categories',
		'/bagshui edit - toggle Edit Mode in the bags',
		'/bagshui settings - open the settings window',
		'/bagshui catalog [search] - account-wide inventory',
		'/bagshui columns <n> - maximum item columns per row in the bags',
	},
}

for key, value in pairs(strings) do
	L[key] = value
end

-- Missing keys show the key itself instead of erroring (AceLocale-style)
setmetatable(L, { __index = function(_, key) return key end })

--- Merge a translation when the client runs that locale (Bagshui BsLocalization:AddLocale).
function ns:AddLocale(locale, translations)
	if locale ~= LOCALE or type(translations) ~= 'table' then return end
	for key, value in pairs(translations) do
		L[key] = value
	end
end
