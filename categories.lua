--[[
	Bagnon_Bagshui: categories
	Port of Bagshui Config/Categories.lua (built-in categories) and Components/Categories.lua (categorize).

	A category is { id, name, nameSort?, sequence, rule?, list?, classes? }. Items are tested against
	every category that is assigned to a group in the window's structure, lowest sequence first;
	the first match wins and anything left over goes to Uncategorized.

	Differences from Bagshui:
	- PeriodicTable() sets are replaced by explicit item ID lists (bandages, anti-venom).
	- Direct item assignments (edit mode) win over every rule instead of joining the category's list.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local DEFAULT_SEQUENCE = 30          -- BS_DEFAULT_CATEGORY_SEQUENCE (custom categories)
local DEFAULT_BUILTIN_SEQUENCE = 90  -- BS_DEFAULT_BUILTIN_CATEGORY_SEQUENCE
ns.DEFAULT_SEQUENCE = DEFAULT_SEQUENCE

local FOOD = 'Must remain seated while eating'
local DRINK = 'Must remain seated while drinking'

ns.BUILTIN_CATEGORIES = {
	{ id = 'Uncategorized', name = 'Uncategorized', sequence = 102, rule = '*' },
	{ id = 'QualGray', name = 'Gray Items', nameSort = '_Gray Items', sequence = 99, rule = 'Quality(0)' },
	{ id = 'EmptySlot', name = 'Empty Slots', sequence = 100, rule = 'EmptySlot()' },

	{ id = 'FoodBuffs', name = 'Food Buffs', nameSort = 'Consumables - Buffs - Food Buffs', sequence = 67,
	  rule = 'Tooltip("' .. FOOD .. '") and Tooltip("well fed", "also increases your")' },
	{ id = 'Food', name = 'Food', nameSort = 'Consumables - Food/Drink - Food', sequence = 68, rule = 'Tooltip("' .. FOOD .. '")' },
	{ id = 'Drink', name = 'Drink', nameSort = 'Consumables - Food/Drink - Drink', sequence = 69, rule = 'Tooltip("' .. DRINK .. '")' },
	{ id = 'Consumables', name = 'Consumables', sequence = 90, generic = true, rule = 'Type("Consumable")' },

	{ id = 'Elixirs', name = 'Elixirs', nameSort = 'Consumables - Buffs - Elixirs', sequence = 68, rule = 'Name("Elixir")',
	  list = { 20079, 20080, 20081, 8410, 8411, 8412, 8423, 8424, 13510, 13511, 13512, 13513, 13506, 9088, 3388, 3826, 20004, 20007 } },
	{ id = 'PotionsHealth', name = 'Health Potions', nameSort = 'Consumables - Potions - Health', sequence = 69,
	  rule = 'Tooltip("/restores [%d.,]+ to [%d.,]+ health/")' },
	{ id = 'PotionsMana', name = 'Mana Potions', nameSort = 'Consumables - Potions - Mana', sequence = 69,
	  rule = 'Tooltip("/restores [%d.,]+ to [%d.,]+ mana/")' },
	{ id = 'Potions', name = 'Potions', nameSort = 'Consumables - Potions', rule = 'Name("Potion")' },
	{ id = 'Scrolls', name = 'Scrolls', nameSort = 'Consumables - Buffs - Juju', sequence = 69, rule = 'Name("/^scroll of/")' },

	{ id = 'Runes', name = 'Runes', nameSort = 'Consumables - Potions - Runes', sequence = 68,
	  list = { 5514, 5513, 8007, 8008,  -- mana gems
	           5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013,  -- healthstones
	           11562, 20520, 12662, 22682, 15723, 11951, 11952 } },

	{ id = 'Juju', name = 'Juju', nameSort = 'Consumables - Buffs - Juju', sequence = 68, rule = 'Type("Quest") and Name("Juju")', list = { 12820 } },
	{ id = 'WeaponBuffs', name = 'Weapon Buffs', nameSort = 'Consumables - Buffs - Weapon Buffs',
	  rule = 'Name("Frost Oil", "Mana Oil", "Shadow Oil", "Sharpening Stone", "Weightstone", "Wizard Oil")' },

	{ id = 'SoulboundGear', name = 'Soulbound Gear', nameSort = 'Gear - My Gear - Soulbound Gear', sequence = 88, rule = 'Soulbound() and Type("Armor", "Weapon")' },
	{ id = 'EquippedGear', name = 'Equipped Gear', nameSort = 'Gear - My Gear - Equipped Gear', sequence = 87, rule = 'Equipped()' },
	{ id = 'BOE', name = 'Bind on Equip', nameSort = 'Gear - Bind on Equip', sequence = 89, rule = 'BindsOnEquip()' },
	{ id = 'Armor', name = 'Armor', nameSort = 'Gear - Other - Armor', sequence = 90, generic = true, rule = 'Type("Armor")' },
	{ id = 'Weapons', name = 'Weapons', nameSort = 'Gear - Other - Weapons', sequence = 90, generic = true, rule = 'Type("Weapon")' },

	{ id = 'Recipes', name = 'Recipes', sequence = 66, rule = 'Type("Recipe")' },
	{ id = 'ProfessionReagents', name = 'Profession Reagents (Learned Recipes)', nameSort = 'Profession Reagents', sequence = 68, rule = 'ProfessionReagent()' },
	{ id = 'ProfessionBags', name = 'Profession Bags (Trained)', sequence = 68, rule = 'BagType(ProfessionBag)' },
	{ id = 'ProfessionCrafts', name = 'Profession Crafts (Learned Recipes)', nameSort = 'Profession Crafts', sequence = 66, rule = 'ProfessionCraft()' },
	{ id = 'AllProfessionBags', name = 'Profession Bags (All)', sequence = 90, rule = 'BagType(AllProfessionBags)' },
	{ id = 'TradeTools', name = 'Trade Tools', sequence = 67, list = { 7005, 5956, 6219, 2901, 6218, 6339, 11130, 11145, 16207, 9149, 4471 } },

	{ id = 'Quest', name = 'Quest Items', sequence = 75, rule = 'Type("Quest") or Tooltip("Quest Item")' },
	{ id = 'ActiveQuest', name = 'Active Quest Items', nameSort = 'Quest Items', sequence = 61, rule = 'ActiveQuest()' },
	{ id = 'Teleports', name = 'Teleports', sequence = 87, list = { 6948, 18986, 18984, 51313, 61000 } },
	{ id = 'Disguises', name = 'Disguises', sequence = 64, rule = 'Name("Hallowed Wand")',
	  list = { 20557, 21212, 18258, 8529, 21213, 6657, 17712, 50744 } },
	{ id = 'Bandages', name = 'First Aid',
	  rule = '(Type("Consumable") and Name("Bandage", "Anti-Venom")) or Subtype("Bandage")',
	  list = { 1251, 2581, 3530, 3531, 6450, 6451, 8544, 8545, 14529, 14530, 19066, 19067, 19068, 19307,
	           20065, 20066, 20067, 20232, 20234, 20235, 20237, 20243, 20244, 6452, 6453, 19440 } },
	{ id = 'TradeGoods', name = 'Trade Goods', sequence = 90, generic = true, rule = 'Type("Trade Goods") or BagType(AllProfessionBags)' },
	{ id = 'Explosives', name = 'Explosives', sequence = 89, rule = 'Subtype("Explosives")' },
	{ id = 'Bags', name = 'Bags', sequence = 88, rule = 'Type("Container", "Quiver")' },
	{ id = 'KeyAndKeyLike', name = 'Keys', rule = 'Type("Key")',
	  list = { 18266, 18268, 12344, 9240, 17191, 16309, 17333, 22754, 15138, 21986, 22014 } },
	{ id = 'Mounts', name = 'Mounts', rule = 'Tooltip("Use: Summons and dismisses a rideable", "Use: Emits a high frequency sound")' },
	{ id = 'Companions', name = 'Companions', rule = 'Tooltip("Right Click to summon and dismiss your")' },

	{ id = 'ClassReagents', name = 'Class Reagents', sequence = 68, classes = {
		DRUID = { list = { 17036, 17037, 17038, 17034, 17035, 17021, 17026 } },
		HUNTER = { list = { 21223, 16204 } },
		MAGE = { list = { 17020, 17032, 17031, 17056, 5517, 8147, 5518, 8148 } },
		PALADIN = { list = { 17033, 21177 } },
		PRIEST = { list = { 17029, 17028, 17056 } },
		ROGUE = { list = { 5530, 5140, 7676 } },
		SHAMAN = { list = { 17030, 17058, 17057 } },
		WARLOCK = { list = { 16583, 5565 } },
	} },
	{ id = 'ClassItems', name = 'Class Items', sequence = 69, classes = {
		HUNTER = { rule = 'Type("Projectile") or BagType("Ammo Pouch", "Quiver")' },
		ROGUE = { list = { 5060 }, rule = 'RequiresClass("Rogue") and Name("Poison") and Type("Consumable")' },
		SHAMAN = { list = { 5178, 5175, 5176, 5177 } },
		WARLOCK = { list = { 6265 },
		            rule = 'ContainerType("Soul Bag") or (Name("Soulstone") and Type("Consumable")) or (Name("Firestone", "Spellstone") and EquipLocation("INVTYPE_HOLDABLE"))' },
	} },
	{ id = 'ClassBooks', name = 'Class Books', sequence = 65, rule = 'Type("Recipe") and Subtype("Book") and RequiresClass(character.localizedClass)' },
	{ id = 'TWGlyphs', name = 'Turtle WoW Glyphs', sequence = 69, rule = 'Type("Key") and Name("Glyph")' },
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
