--[[
	Bagnon_Bagshui: profiles / structure
	Default structure ported from Bagshui Config/Profiles.lua ("Bagshui" profile, structure.primary.layout).
	A structure is { layout = { row = { group = { name, categories = {ids}, sortOrder?, hide? } } } },
	rows listed top to bottom. Bags and bank each keep their own copy.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local L = ns.L

local function G(name, categories, sortOrder)
	return { name = name, categories = categories, sortOrder = sortOrder }
end

function ns:DefaultLayout()
	return {
		-- Row 1
		{
			G(L.Explosives, { 'Explosives' }),
			G(L.Bags, { 'Bags' }),
			G(L.MountsSlashCompanions, { 'Mounts', 'Companions' }),
			G(L.Junk, { 'QualGray' }),
			G(L.Uncategorized, { 'Uncategorized' }),
			G(L.Empty, { 'EmptySlot' }),
		},
		-- Row 2
		{
			G(L.Food, { 'Food' }, 'MinLevel'),
			G(L.Drink, { 'Drink' }, 'MinLevel'),
			G(L.Consumables, { 'Consumables' }),
			G(L.Health, { 'PotionsHealth', 'Bandages' }, 'MinLevelNameRev'),
			G(L.Mana, { 'PotionsMana' }, 'MinLevelNameRev'),
			G(L.PotionsSlashRunes, { 'Potions', 'Runes' }, 'MinLevelNameRev'),
			G(L.Buffs, { 'Elixirs', 'FoodBuffs', 'Juju', 'Scrolls', 'WeaponBuffs' }, 'MinLevelNameRev'),
		},
		-- Row 4 (Bagshui numbering)
		{
			G(L.Recipes, { 'Recipes' }),
			G(L.ProfessionCrafts, { 'ProfessionCrafts' }),
			G(L.ProfessionReagents, { 'ProfessionBags', 'ProfessionReagents' }),
			G(L.TradeGoods, { 'AllProfessionBags', 'TradeGoods' }),
		},
		-- Row 6
		{
			G(L.MyGear, { 'SoulboundGear', 'EquippedGear' }),
			G(L.BindOnEquip, { 'BOE' }),
			G(L.Gear, { 'Armor', 'Weapons' }),
		},
		-- Row 7
		{
			G(L.QuestItems, { 'Quest', 'ActiveQuest' }),
			G(L.Keys, { 'KeyAndKeyLike' }),
			G(L.ClassReagents, { 'ClassReagents' }),
			G(L.ClassItems, { 'ClassItems', 'ClassBooks' }),
			G(L.Misc, { 'Teleports', 'TradeTools' }),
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
			tinsert(layout[1], G(id == 'EmptySlot' and L.Empty or L.Uncategorized, { id }))
		end
	end
end

function ns:EnsureStructures()
	for _, id in ipairs(self.FRAMES) do
		self:ValidateStructure(self:GetStructure(id))
	end
end
