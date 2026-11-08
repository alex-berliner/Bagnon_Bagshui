--[[
	Bagnon_Bagshui: categories
	Port of Bagshui Config/Categories.lua (built-in categories) and Components/Categories.lua (categorize).

	A category is { id, name, nameSort?, sequence, rule?, list?, classes? }. Items are tested against
	every category that is assigned to a group in the window's structure, lowest sequence first;
	the first match wins and anything left over goes to Uncategorized.

	Names and the text that rules match come from the locale table (locale/enUS.lua).

	Differences from Bagshui:
	- Direct item assignments (edit mode) win over every rule instead of joining the category's list.
	- Food/Drink also match the item's use spell by its client-localized name (ItemSpell()), Mounts and
	  Companions also match by item subclass, so these work without translated tooltip text.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local DEFAULT_SEQUENCE = 30          -- BS_DEFAULT_CATEGORY_SEQUENCE (custom categories)
local DEFAULT_BUILTIN_SEQUENCE = 90  -- BS_DEFAULT_BUILTIN_CATEGORY_SEQUENCE
ns.DEFAULT_SEQUENCE = DEFAULT_SEQUENCE

local L = ns.L

-- Rule text with localized identifiers: R('Tooltip(%s)', L.X) quotes each argument (Bagshui builds rules from L the same way)
local function R(template, ...)
	local args = { ... }
	for i = 1, select('#', ...) do
		args[i] = format('%q', tostring(args[i]))
	end
	return format(template, unpack(args))
end

-- Bagshui nameSort paths ("Consumables - Buffs - Food Buffs")
local function Path(...)
	return table.concat({ ... }, ' - ')
end

-- Food and drink: Bagshui's tooltip text, or the item's use spell, whose name the client localizes
local FOOD = R('(Tooltip(%s) or ItemSpell(%s))', L.TooltipIdentifier_Food, L.SpellIdentifier_Food)
local DRINK = R('(Tooltip(%s) or ItemSpell(%s))', L.TooltipIdentifier_Drink, L.SpellIdentifier_Drink)

ns.BUILTIN_CATEGORIES = {
	{ id = 'Uncategorized', name = L.Uncategorized, sequence = 102, rule = '*' },
	{ id = 'QualGray', name = L.GrayItems, nameSort = '_' .. L.GrayItems, sequence = 99, rule = 'Quality(0)' },
	{ id = 'EmptySlot', name = L.EmptySlots, sequence = 100, rule = 'EmptySlot()' },

	{ id = 'FoodBuffs', name = L.FoodBuffs, nameSort = Path(L.Consumables, L.Buffs, L.FoodBuffs), sequence = 67,
	  rule = FOOD .. ' and ' .. R('Tooltip(%s, %s)', L.TooltipIdentifier_Buff_WellFed, L.TooltipIdentifier_Buff_AlsoIncreases) },
	{ id = 'Food', name = L.Food, nameSort = Path(L.Consumables, L.FoodSlashDrink, L.Food), sequence = 68, rule = FOOD },
	{ id = 'Drink', name = L.Drink, nameSort = Path(L.Consumables, L.FoodSlashDrink, L.Drink), sequence = 69, rule = DRINK },
	{ id = 'Consumables', name = L.Consumables, sequence = 90, generic = true, rule = 'Type("Consumable")' },

	{ id = 'Elixirs', name = L.Elixirs, nameSort = Path(L.Consumables, L.Buffs, L.Elixirs), sequence = 68, rule = R('Name(%s)', L.NameIdentifier_Elixir),
	  list = { 20079, 20080, 20081, 8410, 8411, 8412, 8423, 8424, 13510, 13511, 13512, 13513, 13506, 9088, 3388, 3826, 20004, 20007 } },
	{ id = 'PotionsHealth', name = L.HealthPotions, nameSort = Path(L.Consumables, L.Potions, L.Health), sequence = 69,
	  rule = R('Tooltip(%s)', L.TooltipIdentifier_PotionHealth) },
	{ id = 'PotionsMana', name = L.ManaPotions, nameSort = Path(L.Consumables, L.Potions, L.Mana), sequence = 69,
	  rule = R('Tooltip(%s)', L.TooltipIdentifier_PotionMana) },
	{ id = 'Potions', name = L.Potions, nameSort = Path(L.Consumables, L.Potions), rule = R('Name(%s)', L.NameIdentifier_Potion) },
	{ id = 'Scrolls', name = L.Scrolls, nameSort = Path(L.Consumables, L.Buffs, L.Juju), sequence = 69, rule = R('Name(%s)', L.NameIdentifier_Scroll) },

	{ id = 'Runes', name = L.Runes, nameSort = Path(L.Consumables, L.Potions, L.Runes), sequence = 68,
	  list = { 5514, 5513, 8007, 8008,  -- mana gems
	           5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013,  -- healthstones
	           11562, 20520, 12662, 22682, 15723, 11951, 11952 } },

	{ id = 'Juju', name = L.Juju, nameSort = Path(L.Consumables, L.Buffs, L.Juju), sequence = 68, rule = R('Type("Quest") and Name(%s)', L.NameIdentifier_Juju), list = { 12820 } },
	{ id = 'WeaponBuffs', name = L.WeaponBuffs, nameSort = Path(L.Consumables, L.Buffs, L.WeaponBuffs),
	  rule = R('Name(%s, %s, %s, %s, %s, %s)', L.NameIdentifier_FrostOil, L.NameIdentifier_ManaOil, L.NameIdentifier_ShadowOil,
	           L.NameIdentifier_SharpeningStone, L.NameIdentifier_Weightstone, L.NameIdentifier_WizardOil) },

	{ id = 'SoulboundGear', name = L.SoulboundGear, nameSort = Path(L.Gear, L.MyGear, L.SoulboundGear), sequence = 88, rule = 'Soulbound() and Type("Armor", "Weapon")' },
	{ id = 'EquippedGear', name = L.EquippedGear, nameSort = Path(L.Gear, L.MyGear, L.EquippedGear), sequence = 87, rule = 'Equipped()' },
	{ id = 'BOE', name = L.BindOnEquip, nameSort = Path(L.Gear, L.BindOnEquip), sequence = 89, rule = 'BindsOnEquip()' },
	{ id = 'Armor', name = L.Armor, nameSort = Path(L.Gear, L.Other, L.Armor), sequence = 90, generic = true, rule = 'Type("Armor")' },
	{ id = 'Weapons', name = L.Weapons, nameSort = Path(L.Gear, L.Other, L.Weapons), sequence = 90, generic = true, rule = 'Type("Weapon")' },

	{ id = 'Recipes', name = L.Recipes, sequence = 66, rule = 'Type("Recipe")' },
	{ id = 'ProfessionReagents', name = L.Category_ProfessionReagents, nameSort = L.ProfessionReagents, sequence = 68, rule = 'ProfessionReagent()' },
	{ id = 'ProfessionBags', name = L.Category_ProfessionBags, sequence = 68, rule = 'BagType(ProfessionBag)' },
	{ id = 'ProfessionCrafts', name = L.Category_ProfessionCrafts, nameSort = L.ProfessionCrafts, sequence = 66, rule = 'ProfessionCraft()' },
	{ id = 'AllProfessionBags', name = L.Category_ProfessionBagsAll, sequence = 90, rule = 'BagType(AllProfessionBags)' },
	{ id = 'TradeTools', name = L.TradeTools, sequence = 67, list = { 7005, 5956, 6219, 2901, 6218, 6339, 11130, 11145, 16207, 9149, 4471 } },

	{ id = 'Quest', name = L.QuestItems, sequence = 75, rule = R('Type("Quest") or Tooltip(%s)', L.TooltipIdentifier_QuestItem) },
	{ id = 'ActiveQuest', name = L.ActiveQuestItems, nameSort = L.QuestItems, sequence = 61, rule = 'ActiveQuest()' },
	{ id = 'Teleports', name = L.Teleports, sequence = 87, list = { 6948, 18986, 18984, 51313, 61000 } },
	{ id = 'Disguises', name = L.Disguises, sequence = 64, rule = R('Name(%s)', L.NameIdentifier_HallowedWand),
	  list = { 20557, 21212, 18258, 8529, 21213, 6657, 17712, 50744 } },
	{ id = 'Bandages', name = L.FirstAid,
	  rule = R('(Type("Consumable") and Name(%s, %s)) or Subtype("Bandage") or PeriodicTable("Consumable.Bandage", "Misc.Antivenom")',
	           L.NameIdentifier_Bandage, L.NameIdentifier_AntiVenom) },
	{ id = 'TradeGoods', name = L.TradeGoods, sequence = 90, generic = true, rule = 'Type("Trade Goods") or BagType(AllProfessionBags)' },
	{ id = 'Explosives', name = L.Explosives, sequence = 89, rule = 'Subtype("Explosives")' },
	{ id = 'Bags', name = L.Bags, sequence = 88, rule = 'Type("Container", "Quiver")' },
	{ id = 'KeyAndKeyLike', name = L.Keys, rule = 'Type("Key")',
	  list = { 18266, 18268, 12344, 9240, 17191, 16309, 17333, 22754, 15138, 21986, 22014 } },
	{ id = 'Mounts', name = L.Mounts, rule = R('Tooltip(%s, %s) or Subtype("Mount")', L.TooltipIdentifier_Mount, L.TooltipIdentifier_MountAQ40) },
	{ id = 'Companions', name = L.Companions, rule = R('Tooltip(%s) or Subtype("Companion Pets")', L.TooltipIdentifier_Companion) },

	{ id = 'ClassReagents', name = L.ClassReagents, sequence = 68, classes = {
		DRUID = { list = { 17036, 17037, 17038, 17034, 17035, 17021, 17026 } },
		HUNTER = { list = { 21223, 16204 } },
		MAGE = { list = { 17020, 17032, 17031, 17056, 5517, 8147, 5518, 8148 } },
		PALADIN = { list = { 17033, 21177 } },
		PRIEST = { list = { 17029, 17028, 17056 } },
		ROGUE = { list = { 5530, 5140, 7676 } },
		SHAMAN = { list = { 17030, 17058, 17057 } },
		WARLOCK = { list = { 16583, 5565 } },
	} },
	{ id = 'ClassItems', name = L.ClassItems, sequence = 69, classes = {
		HUNTER = { rule = 'Type("Projectile") or BagType("Ammo Pouch", "Quiver")' },
		ROGUE = { list = { 5060 }, rule = R('RequiresClass(character.localizedClass) and Name(%s) and Type("Consumable")', L.NameIdentifier_Poison) },
		SHAMAN = { list = { 5178, 5175, 5176, 5177 } },
		WARLOCK = { list = { 6265 },
		            rule = R('ContainerType("Soul Bag") or (Name(%s) and Type("Consumable")) or (Name(%s, %s) and EquipLocation("INVTYPE_HOLDABLE"))',
		                     L.NameIdentifier_Soulstone, L.NameIdentifier_Firestone, L.NameIdentifier_Spellstone) },
	} },
	{ id = 'ClassBooks', name = L.ClassBooks, sequence = 65, rule = 'Type("Recipe") and Subtype("Book") and RequiresClass(character.localizedClass)' },
	{ id = 'TWGlyphs', name = L.TurtleWoWGlyphs, sequence = 69, rule = R('Type("Key") and Name(%s)', L.NameIdentifier_TurtleWoWGlyph) },
}

local builtin = {}
for _, category in ipairs(ns.BUILTIN_CATEGORIES) do
	category.sequence = category.sequence or DEFAULT_BUILTIN_SEQUENCE
	category.builtin = true
	builtin[category.id] = category
end


--[[ Lookup ]]--
-- Built-in categories are read-only; edits to them are stored as overrides (db.categoryOverrides[id])
-- and merged on top, so Reset brings back Bagshui's definition.

local merged = {}

function ns:CategoryOverrides()
	self.db.categoryOverrides = type(self.db.categoryOverrides) == 'table' and self.db.categoryOverrides or {}
	return self.db.categoryOverrides
end

function ns:GetCategory(id)
	local base = builtin[id]
	if base then
		local override = self.db and self.db.categoryOverrides and self.db.categoryOverrides[id]
		if not override or not next(override) then
			return base
		end
		local category = merged[id]
		if not category then
			category = setmetatable({}, { __index = base })
			for k, v in pairs(override) do category[k] = v end
			merged[id] = category
		end
		return category
	end
	return self.db and self.db.customCategories[id]
end

function ns:IsBuiltinCategory(id)
	return builtin[id] and true or false
end

function ns:BuiltinCategory(id)
	return builtin[id]
end

function ns:IsCategoryModified(id)
	local override = builtin[id] and self.db.categoryOverrides and self.db.categoryOverrides[id]
	return override and next(override) ~= nil or false
end

function ns:CategoryName(id)
	local category = self:GetCategory(id)
	return category and category.name or tostring(id)
end

function ns:CategorySortName(id)
	local category = self:GetCategory(id)
	return category and (category.nameSort or category.name) or tostring(id)
end

-- All category IDs, sorted by display name
function ns:AllCategoryIds()
	local ids = {}
	for id, category in pairs(builtin) do
		if id ~= 'Uncategorized' then tinsert(ids, id) end
	end
	for id in pairs(self.db.customCategories) do
		tinsert(ids, id)
	end
	sort(ids, function(a, b) return strlower(self:CategoryName(a)) < strlower(self:CategoryName(b)) end)
	return ids
end

function ns:CreateCategory(name)
	local n = 1
	while self.db.customCategories['Custom' .. n] do n = n + 1 end
	local id = 'Custom' .. n
	self.db.customCategories[id] = { id = id, name = name, sequence = DEFAULT_SEQUENCE, list = {} }
	self.categoryCache = {}
	return id
end


--[[ Editing (Categories.Ui / ObjectList Save, Clone, Delete) ]]--

local EDITABLE = { 'name', 'nameSort', 'sequence', 'rule', 'list', 'classes' }

local function Copy(value)
	return type(value) == 'table' and CopyTable(value) or value
end

local function Same(a, b)
	if type(a) ~= type(b) then
		-- nil, '' and {} all mean "not set"
		local function Empty(v) return v == nil or v == '' or (type(v) == 'table' and next(v) == nil) end
		return Empty(a) and Empty(b)
	end
	if type(a) ~= 'table' then return a == b end
	for k, v in pairs(a) do
		if not Same(v, b[k]) then return false end
	end
	for k, v in pairs(b) do
		if a[k] == nil and not Same(nil, v) then return false end
	end
	return true
end
ns.SameValue = Same

--- Plain editable copy of a category's effective definition.
function ns:CategoryData(id)
	local category = self:GetCategory(id)
	if not category then return end
	local data = { id = id }
	for _, key in ipairs(EDITABLE) do
		data[key] = Copy(category[key])
	end
	data.builtin = builtin[id] and true or nil
	return data
end

function ns:CategoriesChanged(id)
	wipe(merged)
	self.categoryCache = {}
	if id and self.ruleErrors then self.ruleErrors[id] = nil end
	if self.Refresh then self:Refresh(true) end
	if self.OnCategoriesChanged then self:OnCategoriesChanged(id) end
end

function ns:NewCategoryId()
	local n = 1
	while self.db.customCategories['Custom' .. n] do n = n + 1 end
	return 'Custom' .. n
end

--- Save a category. `id` nil creates a custom category. Returns the id.
function ns:SaveCategory(id, data)
	if id and builtin[id] then
		local base, override = builtin[id], {}
		for _, key in ipairs(EDITABLE) do
			if not Same(data[key], base[key]) then
				override[key] = Copy(data[key])
				if override[key] == nil then override[key] = false end
			end
		end
		self:CategoryOverrides()[id] = next(override) and override or nil
	else
		id = id or self:NewCategoryId()
		local category = self.db.customCategories[id] or { id = id }
		for _, key in ipairs(EDITABLE) do
			category[key] = Copy(data[key])
		end
		category.id = id
		category.name = (category.name and category.name ~= '') and category.name or id
		category.sequence = tonumber(category.sequence) or DEFAULT_SEQUENCE
		if not category.classes then category.list = category.list or {} end
		self.db.customCategories[id] = category
	end
	self:CategoriesChanged(id)
	return id
end

function ns:ResetCategory(id)
	if builtin[id] and self.db.categoryOverrides then
		self.db.categoryOverrides[id] = nil
		self:CategoriesChanged(id)
	end
end

function ns:DuplicateCategory(id, name)
	local data = self:CategoryData(id)
	if not data then return end
	data.name = name or format('%s (Copy)', data.name or id)
	data.builtin = nil
	if data.sequence == nil then data.sequence = DEFAULT_SEQUENCE end
	return self:SaveCategory(nil, data)
end

function ns:DeleteCategory(id)
	if builtin[id] or not self.db.customCategories[id] then return false end
	self.db.customCategories[id] = nil
	for itemID, assigned in pairs(self.db.assignments) do
		if assigned == id then self.db.assignments[itemID] = nil end
	end
	for _, entry in ipairs(self:AllStructures()) do
		for _, row in ipairs(entry.structure.layout or {}) do
			for _, group in ipairs(row) do
				if group.categories then tDeleteItem(group.categories, id) end
			end
		end
	end
	self:CategoriesChanged(id)
	return true
end

--- Where a category is used: { "Bags: Food [2:1]", ... } (Profiles:GetObjectUsesInStructure)
function ns:CategoryUses(id)
	local uses = {}
	for _, entry in ipairs(self:AllStructures()) do
		for r, row in ipairs(entry.structure.layout or {}) do
			for c, group in ipairs(row) do
				if group.categories and tContains(group.categories, id) then
					local name = (group.name and group.name ~= '') and group.name or self.L.UnnamedGroup
					tinsert(uses, format('%s: %s [%d:%d]', entry.label, name, r, c))
				end
			end
		end
	end
	return uses
end

--- All category IDs for the manager, built-ins first then custom, including Uncategorized.
function ns:ManagedCategoryIds()
	local ids = {}
	for _, category in ipairs(self.BUILTIN_CATEGORIES) do tinsert(ids, category.id) end
	for id in pairs(self.db.customCategories) do tinsert(ids, id) end
	return ids
end


--[[ Categorize ]]--

local function ListHas(list, id)
	if type(list) == 'table' then
		for _, listed in ipairs(list) do
			if listed == id then return true end
		end
	end
end

function ns:MatchCategory(category, item)
	if category.rule == '*' then
		return true
	end
	local id = category.id
	if category.classes then
		category = category.classes[select(2, UnitClass('player'))]
		if not category then return false end
	end
	if item.id and item.id > 0 and ListHas(category.list, item.id) then
		return true
	end
	if not category.rule or category.rule == '' then
		return false
	end
	local matched, err = self.Rules:Match(category.rule, item)
	if err then
		self.Rules:ReportError(id, err)
		return false
	end
	return matched
end

-- Categories assigned to groups in the structure, sorted by sequence (Inventory:UpdateLayoutLookupTables)
function ns:ActiveCategories(structure)
	local list, seen = {}, {}
	for _, row in ipairs(structure.layout) do
		for _, group in ipairs(row) do
			for _, id in ipairs(group.categories or {}) do
				local category = self:GetCategory(id)
				if category and not seen[id] then
					seen[id] = true
					tinsert(list, category)
				end
			end
		end
	end
	sort(list, function(a, b)
		local sa, sb = a.sequence or DEFAULT_SEQUENCE, b.sequence or DEFAULT_SEQUENCE
		if sa ~= sb then return sa < sb end
		-- Bagshui leaves ties to pairs(); we run broad Type()-only categories last so e.g. Potions beat Consumables
		if (a.generic or false) ~= (b.generic or false) then return not a.generic end
		return a.id < b.id
	end)
	return list, seen
end

local function CacheKey(item)
	if item.emptySlot == 1 then
		return item.frameId .. ':empty:' .. item.bagType
	end
	return table.concat({
		item.frameId, item.itemLink or item.id, item.bagType, item.isBound and 'b' or '', item.questItem and 'q' or '',
		item.questActive and 'a' or '', ns.char.equipped[item.id] and 'e' or '', item.cached and 'c' or '',
	}, ':')
end

--- Returns the category ID for an item, given the window's active category list.
function ns:Categorize(item, active, activeSet)
	if item.emptySlot ~= 1 then
		local assigned = self.db.assignments[item.id]
		if assigned and activeSet[assigned] then
			return assigned
		end
	end

	self.categoryCache = self.categoryCache or {}
	local key = CacheKey(item)
	local cached = self.categoryCache[key]
	if cached and activeSet[cached] then
		return cached
	end

	local result = 'Uncategorized'
	for _, category in ipairs(active) do
		if self:MatchCategory(category, item) then
			result = category.id
			break
		end
	end

	if item.loaded ~= false and not item.incomplete then
		self.categoryCache[key] = result
	end
	return result
end
