--[[
	Bagnon_Bagshui: profiles / structure
	Default structure ported from Bagshui Config/Profiles.lua ("Bagshui" profile, structure.primary.layout).
	A structure is { layout = { row = { group = { name, categories = {ids}, sortOrder?, hide? } } } },
	rows listed top to bottom. Bags and bank each keep their own copy.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local function G(name, categories, sortOrder)
	return { name = name, categories = categories, sortOrder = sortOrder }
end

function ns:DefaultLayout()
	return {
		-- Row 1
		{
			G('Explosives', { 'Explosives' }),
			G('Bags', { 'Bags' }),
			G('Mounts/Companions', { 'Mounts', 'Companions' }),
			G('Junk', { 'QualGray' }),
			G('Uncategorized', { 'Uncategorized' }),
			G('Empty', { 'EmptySlot' }),
		},
		-- Row 2
		{
			G('Food', { 'Food' }, 'MinLevel'),
			G('Drink', { 'Drink' }, 'MinLevel'),
			G('Consumables', { 'Consumables' }),
			G('Health', { 'PotionsHealth', 'Bandages' }, 'MinLevelNameRev'),
			G('Mana', { 'PotionsMana' }, 'MinLevelNameRev'),
			G('Potions/Runes', { 'Potions', 'Runes' }, 'MinLevelNameRev'),
			G('Buffs', { 'Elixirs', 'FoodBuffs', 'Juju', 'Scrolls', 'WeaponBuffs' }, 'MinLevelNameRev'),
		},
		-- Row 4 (Bagshui numbering)
		{
			G('Recipes', { 'Recipes' }),
			G('Profession Crafts', { 'ProfessionCrafts' }),
			G('Profession Reagents', { 'ProfessionBags', 'ProfessionReagents' }),
			G('Trade Goods', { 'AllProfessionBags', 'TradeGoods' }),
		},
		-- Row 6
		{
			G('My Gear', { 'SoulboundGear', 'EquippedGear' }),
			G('Bind on Equip', { 'BOE' }),
			G('Gear', { 'Armor', 'Weapons' }),
		},
		-- Row 7
		{
			G('Quest Items', { 'Quest', 'ActiveQuest' }),
			G('Keys', { 'KeyAndKeyLike' }),
			G('Class Reagents', { 'ClassReagents' }),
			G('Class Items', { 'ClassItems', 'ClassBooks' }),
			G('Misc', { 'Teleports', 'TradeTools' }),
		},
	}
end

function ns:ResetStructure(frameId)
	self.db.structure[frameId] = { layout = self:DefaultLayout() }
	self.categoryCache = {}
end

function ns:GetStructure(frameId)
	local structure = self.db.structure[frameId]
	if not structure then
		self:ResetStructure(frameId)
		structure = self.db.structure[frameId]
	end
	return structure
end

-- Inventory:ValidateLayout(): drop broken entries and empty rows, make sure Empty and Uncategorized are shown somewhere
function ns:ValidateStructure(structure)
	local layout = type(structure.layout) == 'table' and structure.layout or {}
	structure.layout = layout

	local assigned = {}
	for r = #layout, 1, -1 do
		local row = layout[r]
		if type(row) ~= 'table' then
			tremove(layout, r)
		else
			for c = #row, 1, -1 do
				local group = row[c]
				if type(group) ~= 'table' then
					tremove(row, c)
				else
					group.categories = type(group.categories) == 'table' and group.categories or {}
					for i = #group.categories, 1, -1 do
						local id = group.categories[i]
						if not self:GetCategory(id) or assigned[id] then
							tremove(group.categories, i)  -- unknown, or assigned twice
						else
							assigned[id] = true
						end
					end
				end
			end
			if #row == 0 then
				tremove(layout, r)
			end
		end
	end

	if #layout == 0 then
		layout[1] = {}
	end
	for _, id in ipairs({ 'Uncategorized', 'EmptySlot' }) do
		if not assigned[id] then
			tinsert(layout[1], G(id == 'EmptySlot' and 'Empty' or 'Uncategorized', { id }))
		end
	end
end

function ns:EnsureStructures()
	for _, id in ipairs(self.FRAMES) do
		self:ValidateStructure(self:GetStructure(id))
	end
end


--- Every structure that can reference categories and sort orders: { { label, structure } }
function ns:AllStructures()
	local list = {}
	for _, id in ipairs(self.FRAMES) do
		tinsert(list, { label = id == 'bank' and self.L.Bank or self.L.Bags, structure = self:GetStructure(id), frameId = id })
	end
	return list
end


--[[ Settings access ]]--
-- Layout, skin and settings window read through FrameSettings(frameId) and write through SetSetting(),
-- so per-window profiles can supply the values.

function ns:FrameSettings(frameId)
	return self.db.settings
end

function ns:SetSetting(key, value, frameId)
	self.db.settings[key] = value
end
