--[[
	Bagnon_Bagshui: Outfit() rule data
	Port of Bagshui's Outfit() / Outfit_ItemRack() / Outfit_Outfitter() rule functions (Config/RuleFunctions.lua).

	Sources, all optional:
	- the game's Equipment Manager (C_EquipmentSet), when the client has it;
	- ItemRack: modern ItemRackUser.Sets[name].equip, or 1.12 Rack_User["<name> of <realm>"].Sets;
	- Outfitter: gOutfitter_Settings.Outfits.
	With none of them available, Outfit() is simply false.

	Differences from Bagshui:
	- Items are matched by item ID, not by item ID + enchant + suffix.
	- The sources are combined instead of Outfitter replacing ItemRack.
	- The set index is rebuilt when equipment sets or worn gear change; categories refresh only if it changed.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local index  -- itemID -> { [lowercase set name] = true }

local function Loaded(name)
	if C_AddOns and C_AddOns.IsAddOnLoaded then
		return C_AddOns.IsAddOnLoaded(name)
	end
	return IsAddOnLoaded and IsAddOnLoaded(name)
end

local function Add(itemID, setName)
	itemID = tonumber(itemID)
	if not itemID or itemID <= 0 or type(setName) ~= 'string' then return end
	index[itemID] = index[itemID] or {}
	index[itemID][strlower(strtrim(setName))] = true
end

-- "12345:0:0:0" / "12345" / 12345 -> 12345
local function ParseID(value)
	if type(value) == 'number' then return value end
	if type(value) == 'string' then return tonumber(value:match('^(%d+)')) end
end

local function ReadEquipmentManager()
	local E = C_EquipmentSet
	if not (E and E.GetEquipmentSetIDs and E.GetEquipmentSetInfo and E.GetItemIDs) then return end
	for _, setID in ipairs(E.GetEquipmentSetIDs() or {}) do
		local name = E.GetEquipmentSetInfo(setID)
		local items = E.GetItemIDs(setID)
		if name and type(items) == 'table' then
			for _, itemID in pairs(items) do
				Add(itemID, name)
			end
		end
	end
end

local function ReadItemRack()
	if not Loaded('ItemRack') then return end

	-- ItemRack 2.x/3.x (Classic): ItemRackUser.Sets[name].equip[slot] = "itemID:enchant:..."
	local user = _G.ItemRackUser
	if type(user) == 'table' and type(user.Sets) == 'table' then
		for name, set in pairs(user.Sets) do
			if type(set) == 'table' and type(set.equip) == 'table' and not tostring(name):match('^~') then  -- "~" sets are internal
				for _, id in pairs(set.equip) do
					Add(ParseID(id), name)
				end
			end
		end
	end

	-- ItemRack 1.x (Bagshui): Rack_User["<Name> of <Realm>"].Sets[name][slot].id = "itemID:enchant:suffix"
	local rack = _G.Rack_User
	local key = (UnitName('player') or '') .. ' of ' .. (GetRealmName and GetRealmName() or '')
	if type(rack) == 'table' and type(rack[key]) == 'table' and type(rack[key].Sets) == 'table' then
		for name, set in pairs(rack[key].Sets) do
			if type(set) == 'table' and not tostring(name):match('^Rack%-') then
				for _, entry in pairs(set) do
					if type(entry) == 'table' then  -- the set icon is stored as a string at the same level
						Add(ParseID(entry.id), name)
					end
				end
			end
		end
	end
end

local function ReadOutfitter()
	if not Loaded('Outfitter') then return end
	local settings = _G.gOutfitter_Settings  -- not a typo
	local outfits = type(settings) == 'table' and settings.Outfits
	if type(outfits) ~= 'table' then return end
	for _, category in pairs(outfits) do
		if type(category) == 'table' then
			for _, outfit in pairs(category) do
				if type(outfit) == 'table' and type(outfit.Items) == 'table' and outfit.Name then
					for _, entry in pairs(outfit.Items) do
						if type(entry) == 'table' then
							Add(entry.Code, outfit.Name)
						end
					end
				end
			end
		end
	end
end

local function Build()
	index = {}
	for _, read in ipairs({ ReadEquipmentManager, ReadItemRack, ReadOutfitter }) do
		local ok, err = pcall(read)  -- third-party data layouts change; never break categorization over it
		if not ok and not ns.outfitErrorShown then
			ns.outfitErrorShown = true
			ns:Print('could not read outfits:', tostring(err))
		end
	end
	return index
end

--- Outfit(...): item is in any outfit, or in one of the named outfits.
function ns:ItemInOutfit(itemID, names)
	local sets = (index or Build())[itemID]
	if not sets then return false end
	if not names or #names == 0 then return true end
	for _, name in ipairs(names) do
		if sets[strlower(strtrim(tostring(name or '')))] then
			return true
		end
	end
	return false
end


--[[ Invalidation ]]--

local function Signature(map)
	local parts = {}
	for itemID, sets in pairs(map or {}) do
		for name in pairs(sets) do
			tinsert(parts, itemID .. '=' .. name)
		end
	end
	sort(parts)
	return table.concat(parts, ';')
end

local pending
local function Rescan()
	pending = nil
	local before = Signature(index)
	Build()
	if Signature(index) ~= before then
		ns:Refresh(true)
	end
end

local events = CreateFrame('Frame')
for _, event in ipairs({ 'EQUIPMENT_SETS_CHANGED', 'PLAYER_EQUIPMENT_CHANGED', 'PLAYER_LOGIN' }) do
	pcall(events.RegisterEvent, events, event)
end
events:SetScript('OnEvent', function()
	if not pending then
		pending = true
		C_Timer.After(1, Rescan)  -- ItemRack/Outfitter save their sets after the gear swap finishes
	end
end)
