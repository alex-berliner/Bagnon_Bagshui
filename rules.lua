--[[
	Bagnon_Bagshui: rule engine
	Port of Bagshui Components/Rules.lua and Config/RuleFunctions.lua.
	Category rules are Lua expressions like `Type("Consumable") and Tooltip("well fed")`, compiled with
	loadstring and run inside a sandbox whose functions test the current item.

	Differences from Bagshui:
	- Type()/Subtype() also match by item class/subclass ID, so English rule text works on any locale
	  and on modern class names ("Tradeskill" vs "Trade Goods").
	- Soulbound()/BindsOnEquip() use C_Container isBound and the bind type instead of tooltip scanning.
	- Usable() reads red tooltip text from C_TooltipInfo (see usable.lua).
	- ProfessionCraft()/ProfessionReagent() use recipes recorded from the profession window (character.lua).
	- PeriodicTable() only knows the sets bundled in periodictable.lua; other set names are rule errors.
	- Outfit() also reads the game's Equipment Manager sets and matches by item ID (outfits.lua).
	- Wishlist() also reads this addon's own wishlist, so it works without AtlasLoot (wishlist.lua).
	- Extra function ItemSpell(name or spell ID, ...): the item's use spell, compared by the name the client
	  gives it, so built-in categories can find food and drink on any locale.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local Rules = {}
ns.Rules = Rules

local ALL_PROFESSION_BAGS = '~AllProfessionBags~'
local PROFESSION_BAGS = '~ProfessionBags~'

-- English type names -> item class IDs (Enum.ItemClass)
local TYPE_CLASS = {
	['consumable'] = 0, ['consumables'] = 0, ['container'] = 1, ['bag'] = 1, ['weapon'] = 2, ['gem'] = 3,
	['armor'] = 4, ['reagent'] = 5, ['projectile'] = 6, ['trade goods'] = 7, ['tradeskill'] = 7,
	['item enhancement'] = 8, ['recipe'] = 9, ['quiver'] = 11, ['quest'] = 12, ['key'] = 13,
	['miscellaneous'] = 15,
}

-- English subtype names -> {classID, subClassID}
local SUBTYPE_CLASS = {
	['consumable'] = {0, 0}, ['potion'] = {0, 1}, ['elixir'] = {0, 2}, ['flask'] = {0, 3}, ['scroll'] = {0, 4},
	['food & drink'] = {0, 5}, ['item enhancement'] = {0, 6}, ['bandage'] = {0, 7},
	['parts'] = {7, 1}, ['explosives'] = {7, 2}, ['devices'] = {7, 3},
	['book'] = {9, 0}, ['junk'] = {15, 0},
	['soul bag'] = {1, 1}, ['herb bag'] = {1, 2}, ['enchanting bag'] = {1, 3}, ['engineering bag'] = {1, 4},
	['ammo pouch'] = {11, 3},
	['companion pets'] = {15, 2}, ['companion'] = {15, 2}, ['mount'] = {15, 5},
}

local L = ns.L
local item  -- item being tested
local errors = {}
ns.ruleErrors = errors


--[[ Matching helpers (Rules:TestItemAttribute) ]]--

local function Trim(s)
	return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', ''))
end

local function Escape(s)
	return (s:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1'))
end

-- Wrapping an argument in slashes activates Lua pattern matching, like Bagshui
local function Prepare(arg)
	arg = Trim(arg)
	local pattern = arg:match('^/(.-)/$')
	if pattern then
		return strlower(pattern), true
	end
	return strlower(arg), false
end

local function TestString(value, args, contains)
	if value == nil or value == '' then return false end
	value = strlower(tostring(value))
	for _, arg in pairs(args) do
		if arg ~= nil then
			local prepared, isPattern = Prepare(arg)
			if contains or isPattern then
				if value:find(isPattern and prepared or Escape(prepared)) then
					return true
				end
			elseif value == prepared then
				return true
			end
		end
	end
	return false
end

local function TestNumber(value, args)
	value = tonumber(value)
	if not value then return false end
	for _, arg in ipairs(args) do
		if tonumber(arg) == value then return true end
	end
	return false
end

local function Between(value, lower, upper, infinite)
	value = tonumber(value)
	lower = tonumber(lower) or 0
	if not value then return false end
	if upper == nil and not infinite then upper = lower end
	return value >= lower and (upper == nil or value <= tonumber(upper))
end


--[[ Rule functions ]]--

local F = {}
Rules.functions = F

function F.ActiveQuest()
	return item.questItem and not (item.questID and not item.questActive) and true or false
end

function F.Bag(...)
	return TestNumber(item.bagNum, {...})
end

function F.BagType(...)
	local args = {...}
	for i, arg in ipairs(args) do
		if arg == ALL_PROFESSION_BAGS then
			if ns.PROFESSION_BAG_TYPES[item.bagType] then
				return true
			end
			args[i] = nil
		elseif arg == PROFESSION_BAGS then
			-- bags of the professions this character has trained
			if ns:TrainedProfessionBags()[item.bagType] then
				return true
			end
			args[i] = nil
		end
	end
	return TestString(item.bagType, args)
end

function F.BindsOnEquip()
	if item.emptySlot == 1 or item.isBound then return false end
	if item.bindType then
		return item.bindType == 2
	end
	return TestString(ns:ItemTooltip(item), {ITEM_BIND_ON_EQUIP}, true)
end

function F.CharacterLevelRange(below, above)
	local level = UnitLevel('player')
	local upper = above ~= nil and above or below
	return Between(item.minLevel, level - (tonumber(below) or 0), level + (tonumber(upper) or 0))
end

function F.Count(lower, upper)
	return Between(item.count, lower, upper, true)
end

function F.EmptySlot()
	return item.emptySlot == 1
end

function F.EquipLocation(...)
	if select('#', ...) == 0 then
		return (item.equipLocation or '') ~= ''
	end
	return TestString(item.equipLocation, {...}) or TestString(_G[item.equipLocation or ''] or '', {...})
end

function F.Equipped()
	return item.id and ns.char and ns.char.equipped[item.id] and true or false
end

-- Item use spell by name (as the client names it) or spell ID; not in Bagshui
function F.ItemSpell(...)
	if select('#', ...) == 0 then
		error(L.Error_ItemSpellNoArguments, 0)
	end
	if not item.id or item.id == 0 or not (C_Item and C_Item.GetItemSpell) then
		return false
	end
	if item.spellName == nil then
		local name, spellID = C_Item.GetItemSpell(item.id)
		item.spellName, item.spellID = name or false, spellID
	end
	if not item.spellName then
		return false
	end
	return TestNumber(item.spellID, {...}) or TestString(item.spellName, {...})
end

function F.Id(...)
	return TestNumber(item.id, {...})
end

function F.MinLevel(lower, upper)
	return Between(item.minLevel, lower, upper)
end

function F.Name(...)
	return TestString(item.name, {...}, true)
end

function F.NameExact(...)
	return TestString(item.name, {...})
end


-- Bagshui BsCharacter:TestItem() against the crafts/reagents recorded from profession windows (character.lua)
function F.ProfessionCraft(...)
	return ns:TestProfessionItem(item.id, ns.char and ns.char.professionCrafts, {...})
end

function F.ProfessionReagent(...)
	return ns:TestProfessionItem(item.id, ns.char and ns.char.professionReagents, {...})
end

-- PeriodicTable:ItemInSet() over the sets bundled in periodictable.lua
function F.PeriodicTable(...)
	if select('#', ...) == 0 then
		error(L.Error_PeriodicTableNoArguments, 0)
	end
	if not item.id or item.id == 0 then
		return false
	end
	for _, set in ipairs({...}) do
		local found = ns:ItemInPeriodicTableSet(item.id, set)
		if found == nil then
			error(format(L.Error_PeriodicTableUnknownSet, tostring(set)), 0)
		elseif found then
			return true
		end
	end
	return false
end

-- Equipment Manager, ItemRack or Outfitter sets (outfits.lua)
function F.Outfit(...)
	if not item.id or item.id == 0 then return false end
	return ns:ItemInOutfit(item.id, {...})
end

-- Our own wishlist or AtlasLoot's (wishlist.lua)
function F.Wishlist()
	return ns:IsWishlisted(item.id)
end

function F.Quality(...)
	local args = {...}
	if TestNumber(item.quality, args) then return true end
	local name = item.quality and _G['ITEM_QUALITY' .. item.quality .. '_DESC']
	return name and TestString(name, args) or false
end

function F.Junk()
	return item.quality == 0
end

function F.RequiresClass(...)
	local tooltip = ns:ItemTooltip(item)
	local template = strlower(ITEM_CLASSES_ALLOWED or 'Classes: %s')
	local prefix = template:match('^(.-)%%s')
	if not prefix or prefix == '' then return false end
	for line in tooltip:gmatch('[^\n]+') do
		local start = line:find(prefix, 1, true)
		if start then
			local list = line:sub(start + #prefix)
			for _, arg in ipairs({...}) do
				if list:find('%f[%a]' .. Escape(strlower(Trim(arg))) .. '%f[%A]') then
					return true
				end
			end
		end
	end
	return false
end

function F.Soulbound()
	if item.emptySlot == 1 then return false end
	if not item.cached then
		return item.isBound
	end
	return TestString(ns:ItemTooltip(item), {ITEM_SOULBOUND}, true)
end

function F.Stacks()
	return (item.maxStackCount or 1) >= 2
end

function F.Subtype(...)
	for _, arg in ipairs({...}) do
		local ids = SUBTYPE_CLASS[strlower(Trim(arg))]
		if ids and item.classID == ids[1] and item.subClassID == ids[2] then
			return true
		end
	end
	return TestString(item.subtype, {...})
end

function F.Tooltip(...)
	return TestString(ns:ItemTooltip(item), {...}, true)
end

-- Bagshui ItemInfo:IsUsable() (usable.lua)
function F.Usable()
	return (ns:ItemUsable(item))
end

function F.Type(...)
	for _, arg in ipairs({...}) do
		local class = TYPE_CLASS[strlower(Trim(arg))]
		if class and item.classID == class then
			return true
		end
	end
	return TestString(item.type, {...})
end

-- Aliases (Bagshui functionNames)
local ALIASES = {
	aq = 'ActiveQuest', ActiveQuestItem = 'ActiveQuest', BagNum = 'Bag', bt = 'BagType', ContainerType = 'BagType',
	BindsWhenEquipped = 'BindsOnEquip', boe = 'BindsOnEquip', clr = 'CharacterLevelRange', Num = 'Count',
	empty = 'EmptySlot', eq = 'EquipLocation', Equip = 'EquipLocation', EquipLoc = 'EquipLocation',
	Worn = 'Equipped', ireq = 'MinLevel', n = 'Name', ne = 'NameExact', pt = 'PeriodicTable', Taxonomy = 'PeriodicTable',
	tx = 'PeriodicTable', pc = 'ProfessionCraft', TradeskillCraft = 'ProfessionCraft', tsc = 'ProfessionCraft',
	pr = 'ProfessionReagent', TradeskillReagent = 'ProfessionReagent', tsr = 'ProfessionReagent', q = 'Quality',
	Rarity = 'Quality', Class = 'RequiresClass', AllowedClass = 'RequiresClass', rq = 'RequiresClass',
	sb = 'Soulbound', st = 'Stacks', sty = 'Subtype', stype = 'Subtype', tt = 'Tooltip', ty = 'Type',
	u = 'Usable', Useable = 'Usable', Trash = 'Junk', Wish = 'Wishlist', spell = 'ItemSpell', UseSpell = 'ItemSpell',
}


--[[ Environment ]]--

local lookup = {}
for name, func in pairs(F) do lookup[strlower(name)] = func end
for alias, name in pairs(ALIASES) do lookup[strlower(alias)] = F[name] end

local constants = {
	allprofessionbags = ALL_PROFESSION_BAGS, alltradeskillbags = ALL_PROFESSION_BAGS,
	professionbag = PROFESSION_BAGS, professionbags = PROFESSION_BAGS,
}

local character = {}
local env = setmetatable({}, {
	__index = function(_, key)
		local lower = type(key) == 'string' and strlower(key)
		if lower == 'item' or lower == 'i' then return item end
		if lower == 'character' or lower == 'c' then return character end
		local value = lower and (lookup[lower] or constants[lower])
		if value == nil then
			error(format(L.Error_UnknownRuleFunction, tostring(key)), 2)
		end
		return value
	end,
	__newindex = function() error(L.Error_RuleAssignment, 2) end,
})

local compiled = {}

function Rules:Compile(expression)
	if expression == '*' then
		return function() return true end
	end
	local fn = compiled[expression]
	if fn == nil then
		local chunk, err = loadstring('return (' .. expression .. ')')
		if not chunk then
			compiled[expression] = false
			return nil, err
		end
		setfenv(chunk, env)
		compiled[expression] = chunk
		fn = chunk
	end
	return fn or nil
end

function Rules:Match(expression, testItem)
	local fn, err = self:Compile(expression)
	if not fn then
		return false, err
	end

	item = testItem
	character.class = select(2, UnitClass('player'))
	character.localizedClass = UnitClass('player')
	character.level = UnitLevel('player')

	local ok, result = pcall(fn)
	item = nil
	if ok then
		return result and true or false
	end
	return false, result
end

function Rules:ReportError(categoryId, err)
	if not errors[categoryId] then
		errors[categoryId] = tostring(err)
		ns:Print(format(L.Error_RuleInCategory, tostring(categoryId), tostring(err)))
	end
end
