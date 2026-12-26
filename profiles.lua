--[[
	Bagnon_Bagshui: profiles / structure
	Port of Bagshui Components/Profiles.lua. Default structure from Config/Profiles.lua ("Bagshui" profile).

	A profile is { name, structure = { layout, stackEmptySlots, defaultSortOrder, hideGroupLabelsOverride },
	design = { sizing, colors and view settings } }. A layout is rows (top to bottom) of groups
	{ name, categories = {ids}, sortOrder?, hide? }.

	Each character picks a Structure and a Design profile for the bags and for the bank
	(Bagnon_BagshuiCharDB.profiles[frameId]). The built-in "Bagshui" profile is a read-only template:
	new characters get a copy of the default profile (Settings > General), like Bagshui's
	Profiles:GetUsableProfileId().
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

-- Settings stored in profiles (BS_SETTING_PROFILE_SCOPE); everything else stays account-wide in db.settings
ns.PROFILE_TYPES = { 'Structure', 'Design' }
ns.PROFILE_KEYS = {
	Structure = { 'stackEmptySlots', 'compactRows', 'defaultSortOrder', 'hideGroupLabelsOverride' },
	Design = {
		'windowMaxColumns', 'windowMaxColumnsBank', 'itemSize', 'itemMargin', 'groupMargin', 'groupPadding',
		'showGroupLabels', 'itemActiveQuestBadges', 'hearthInFooter', 'showBagBar', 'showMoney', 'showCurrency',
		'windowBackground', 'windowBorder', 'groupBackgroundDefault', 'groupBorderDefault', 'groupLabelDefault', 'toolbarButtonColor',
	},
}
local SCOPE = {}
for ptype, keys in pairs(ns.PROFILE_KEYS) do
	for _, key in ipairs(keys) do SCOPE[key] = ptype end
end
ns.SETTING_SCOPE = SCOPE

local BUILTIN_PROFILE = 'Bagshui'

local function Part(ptype)
	return ptype == 'Structure' and 'structure' or 'design'
end
ns.ProfilePart = Part

local function Copy(value)
	return type(value) == 'table' and CopyTable(value) or value
end


--[[ Profiles (ObjectList) ]]--

function ns:CharacterId()
	local name, realm = UnitName('player'), GetRealmName()
	return format('%s - %s', name or '?', realm or '?')
end

--- The read-only template profile, built from the defaults.
function ns:BuiltinProfile()
	local profile = { id = BUILTIN_PROFILE, name = 'Bagshui', builtin = true, structure = { layout = self:DefaultLayout() }, design = {} }
	for ptype, keys in pairs(self.PROFILE_KEYS) do
		for _, key in ipairs(keys) do
			profile[Part(ptype)][key] = Copy(self.DEFAULT_SETTINGS[key])
		end
	end
	return profile
end

function ns:GetProfile(id)
	if id == BUILTIN_PROFILE then
		return self:BuiltinProfile()
	end
	return id and self.db.profiles and self.db.profiles[id]
end

function ns:ProfileName(id)
	local profile = self:GetProfile(id)
	return profile and profile.name or tostring(id)
end

function ns:IsBuiltinProfile(id)
	return id == BUILTIN_PROFILE
end

--- Profile IDs sorted by name; `withBuiltin` puts the template first.
function ns:ProfileIds(withBuiltin)
	local ids = {}
	for id in pairs(self.db.profiles or {}) do tinsert(ids, id) end
	sort(ids, function(a, b) return strlower(self:ProfileName(a)) < strlower(self:ProfileName(b)) end)
	if withBuiltin then tinsert(ids, 1, BUILTIN_PROFILE) end
	return ids
end

local function UniqueName(self, name, exceptId)
	local base, n = name, 1
	local function Taken(candidate)
		for id, profile in pairs(self.db.profiles) do
			if id ~= exceptId and profile.name == candidate then return true end
		end
		return candidate == 'Bagshui'
	end
	while Taken(name) do
		name = format('%s [%d]', base, n)
		n = n + 1
	end
	return name
end

local function NewId(self)
	local n = 1
	while self.db.profiles['P' .. n] do n = n + 1 end
	return 'P' .. n
end

--- Create a profile from a { name, structure, design } table (copied). Returns its id.
function ns:AddProfile(data, silent)
	local id = NewId(self)
	local profile = { id = id, name = UniqueName(self, (data.name and data.name ~= '') and data.name or 'Profile'), structure = Copy(data.structure) or {}, design = Copy(data.design) or {} }
	profile.structure.layout = profile.structure.layout or self:DefaultLayout()
	self.db.profiles[id] = profile
	self:ValidateStructure(profile.structure)
	if not silent then self:ProfilesChanged() end
	return id
end

-- ObjectList:Clone
function ns:CloneProfile(sourceId, name)
	local source = self:GetProfile(sourceId)
	if not source then return end
	return self:AddProfile({ name = name or format('%s (Copy)', source.name), structure = source.structure, design = source.design })
end

function ns:RenameProfile(id, name)
	local profile = self.db.profiles[id]
	name = strtrim(name or '')
	if profile and name ~= '' then
		profile.name = UniqueName(self, name, id)
		self:ProfilesChanged()
	end
end

-- ObjectList:Copy with a filter property (Profile Manager "Replace")
function ns:CopyProfilePart(sourceId, targetId, ptype, silent)
	local source, target = self:GetProfile(sourceId), self.db.profiles[targetId]
	if not (source and target) then return end
	target[Part(ptype)] = Copy(source[Part(ptype)]) or {}
	if ptype == 'Structure' then
		target.structure.layout = target.structure.layout or self:DefaultLayout()
		self:ValidateStructure(target.structure)
	end
	self.categoryCache = {}
	if not silent then self:ProfilesChanged(true) end
end

function ns:DeleteProfile(id)
	if not (self.db.profiles and self.db.profiles[id]) then return false end
	self.db.profiles[id] = nil
	for _, ptype in ipairs(self.PROFILE_TYPES) do
		if self.db.defaultProfile[ptype] == id then
			self.db.defaultProfile[ptype] = BUILTIN_PROFILE
			self.db.createNewProfile[ptype] = true
		end
	end
	-- this character falls back to its own profile (or gets a fresh copy of the default)
	local fallback
	for pid, profile in pairs(self.db.profiles) do
		if profile.name == self:CharacterId() then fallback = pid end
	end
	for _, frameId in ipairs(self.FRAMES) do
		for _, ptype in ipairs(self.PROFILE_TYPES) do
			if self.char.profiles[frameId][ptype] == id then
				self.char.profiles[frameId][ptype] = fallback
			end
		end
	end
	for _, uses in pairs(self.db.characterProfiles) do
		for _, selection in pairs(uses) do
			for ptype, used in pairs(selection) do
				if used == id then selection[ptype] = nil end
			end
		end
	end
	self.categoryCache = {}
	self:ProfilesChanged(true)
	return true
end

--- Profiles:GetUsableProfileId(): the profile this character should use for a window and profile type.
function ns:ResolveProfile(frameId, ptype)
	if not (self.db.profiles and self.char.profiles) then
		self:EnsureProfiles()
	end
	local selection = self.char.profiles[frameId]
	if not selection then
		selection = {}
		self.char.profiles[frameId] = selection
	end
	local id = selection[ptype]
	if id and self.db.profiles[id] then
		return id
	end

	local charId = self:CharacterId()
	local charProfile
	for pid, profile in pairs(self.db.profiles) do
		if profile.name == charId then charProfile = pid end
	end
	if id and charProfile then
		selection[ptype] = charProfile
		return charProfile
	end

	local default, clone = self.db.defaultProfile[ptype], self.db.createNewProfile[ptype]
	if not self:GetProfile(default) then
		default, clone = BUILTIN_PROFILE, true
	end
	if self:IsBuiltinProfile(default) then clone = true end

	local newId
	if not clone then
		newId = default
	elseif charProfile then
		self:CopyProfilePart(default, charProfile, ptype, true)
		newId = charProfile
	else
		local source = self:GetProfile(default)
		newId = NewId(self)
		self.db.profiles[newId] = { id = newId, name = UniqueName(self, charId), structure = Copy(source.structure), design = Copy(source.design) }
		self:ValidateStructure(self.db.profiles[newId].structure)
	end
	selection[ptype] = newId
	self:RecordProfileUse()
	return newId
end

function ns:ActiveProfileId(frameId, ptype)
	return self:ResolveProfile(frameId or 'inventory', ptype)
end

function ns:ActiveProfile(frameId, ptype)
	local id = self:ActiveProfileId(frameId, ptype)  -- may create db.profiles
	return self.db.profiles[id]
end

--- Pick a profile for a window. `ptype` nil sets both Structure and Design.
function ns:UseProfile(frameId, ptype, id)
	if not self.db.profiles[id] then return end
	for _, t in ipairs(self.PROFILE_TYPES) do
		if not ptype or t == ptype then
			self.char.profiles[frameId][t] = id
		end
	end
	self:RecordProfileUse()
	self.categoryCache = {}
	self:ProfilesChanged(true)
end

-- Remember every character's choices account-wide so the manager can show who uses what
function ns:RecordProfileUse()
	self.db.characterProfiles[self:CharacterId()] = CopyTable(self.char.profiles)
end

--- Profiles:GetUses(): { "Default: Structure", "Name - Realm: Bags (Structure, Design)" }
function ns:ProfileUses(id)
	local uses = {}
	local defaults = {}
	for _, ptype in ipairs(self.PROFILE_TYPES) do
		if self.db.defaultProfile[ptype] == id then tinsert(defaults, ptype) end
	end
	if #defaults > 0 then
		tinsert(uses, 'Default: ' .. table.concat(defaults, ', '))
	end
	local names = {}
	for charId in pairs(self.db.characterProfiles) do tinsert(names, charId) end
	sort(names)
	for _, charId in ipairs(names) do
		local windows = {}
		for _, frameId in ipairs(self.FRAMES) do
			local selection = self.db.characterProfiles[charId][frameId] or {}
			local types = {}
			for _, ptype in ipairs(self.PROFILE_TYPES) do
				if selection[ptype] == id then tinsert(types, ptype) end
			end
			if #types > 0 then
				tinsert(windows, format('%s (%s)', frameId == 'bank' and self.L.Bank or self.L.Bags, table.concat(types, ', ')))
			end
		end
		if #windows > 0 then
			tinsert(uses, charId .. ': ' .. table.concat(windows, '; '))
		end
	end
	return uses
end

function ns:ProfilesChanged(layout)
	if layout and self.Refresh then
		self:Refresh(true)
		if self.SettingsApply then self:SettingsApply('frame') end
	end
	if self.OnProfilesChanged then self:OnProfilesChanged() end
end


--[[ Structures ]]--

function ns:ResetStructure(frameId)
	local profile = self:ActiveProfile(frameId, 'Structure')
	profile.structure.layout = self:DefaultLayout()
	self.categoryCache = {}
end

function ns:GetStructure(frameId)
	return self:ActiveProfile(frameId, 'Structure').structure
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

--- Saved variable tables for profiles; the first run turns the old shared structure into a profile.
function ns:EnsureProfiles()
	local db, char = self.db, self.char
	local migrate = type(db.profiles) ~= 'table'
	db.profiles = type(db.profiles) == 'table' and db.profiles or {}
	db.defaultProfile = type(db.defaultProfile) == 'table' and db.defaultProfile or {}
	db.createNewProfile = type(db.createNewProfile) == 'table' and db.createNewProfile or {}
	db.characterProfiles = type(db.characterProfiles) == 'table' and db.characterProfiles or {}
	char.profiles = type(char.profiles) == 'table' and char.profiles or {}
	for _, frameId in ipairs(self.FRAMES) do
		char.profiles[frameId] = type(char.profiles[frameId]) == 'table' and char.profiles[frameId] or {}
	end
	for _, ptype in ipairs(self.PROFILE_TYPES) do
		db.defaultProfile[ptype] = db.defaultProfile[ptype] or BUILTIN_PROFILE
		if db.createNewProfile[ptype] == nil then db.createNewProfile[ptype] = true end
	end

	local old = type(db.structure) == 'table' and db.structure
	if migrate and old and type(old.inventory) == 'table' then
		local function FromSettings(layout)
			local data = { name = self:CharacterId(), structure = { layout = Copy(layout) }, design = {} }
			for ptype, keys in pairs(self.PROFILE_KEYS) do
				for _, key in ipairs(keys) do data[Part(ptype)][key] = Copy(db.settings[key]) end
			end
			return data
		end
		-- silent: nothing may resolve profiles before the selections below are in place
		local bags = self:AddProfile(FromSettings(old.inventory.layout), true)
		local bank = bags
		if type(old.bank) == 'table' and not (self.SameValue and self.SameValue(old.bank.layout, old.inventory.layout)) then
			local data = FromSettings(old.bank.layout)
			data.name = self:CharacterId() .. ' (Bank)'
			bank = self:AddProfile(data, true)
		end
		char.profiles.inventory = { Structure = bags, Design = bags }
		char.profiles.bank = { Structure = bank, Design = bags }
		db.defaultProfile.Structure, db.defaultProfile.Design = bags, bags
		self:RecordProfileUse()
	end
end

function ns:EnsureStructures()
	if not (IsLoggedIn and IsLoggedIn()) and not self.loginDone then
		return  -- character name isn't reliable yet; PLAYER_LOGIN calls this again
	end
	self:EnsureProfiles()
	for _, id in ipairs(self.FRAMES) do
		for _, ptype in ipairs(self.PROFILE_TYPES) do
			self:ResolveProfile(id, ptype)
		end
	end
	for _, profile in pairs(self.db.profiles) do
		profile.structure = type(profile.structure) == 'table' and profile.structure or {}
		profile.design = type(profile.design) == 'table' and profile.design or {}
		self:ValidateStructure(profile.structure)
	end
	self:RecordProfileUse()
end

if CreateFrame then  -- absent only in the offline rules test harness
	local login = CreateFrame('Frame')
	login:RegisterEvent('PLAYER_LOGIN')
	login:SetScript('OnEvent', function()
		ns.loginDone = true
		if ns.db then ns:EnsureStructures() end
	end)
end


--- Every structure that can reference categories and sort orders: { { label, structure } }
function ns:AllStructures()
	local list = {}
	for _, id in ipairs(self:ProfileIds()) do
		tinsert(list, { label = self:ProfileName(id), structure = self.db.profiles[id].structure })
	end
	return list
end


--[[ Settings access ]]--
-- Layout, skin and the settings window read through FrameSettings(frameId) and write through SetSetting():
-- Structure and Design keys come from the window's active profiles, the rest from db.settings.

local proxies = {}

function ns:FrameSettings(frameId)
	frameId = frameId or 'inventory'
	local proxy = proxies[frameId]
	if not proxy then
		proxy = setmetatable({}, {
			__index = function(_, key)
				local ptype = SCOPE[key]
				if ptype and ns.db.profiles then
					local profile = ns:ActiveProfile(frameId, ptype)
					local value = profile and profile[Part(ptype)][key]
					if value ~= nil then return value end
				end
				return ns.db.settings[key]
			end,
			__newindex = function(_, key, value)
				ns:SetSetting(key, value, frameId)
			end,
		})
		proxies[frameId] = proxy
	end
	return proxy
end

function ns:SetSetting(key, value, frameId)
	local ptype = SCOPE[key]
	if ptype and self.db.profiles then
		local profile = self:ActiveProfile(frameId or 'inventory', ptype)
		if profile then
			profile[Part(ptype)][key] = value
			return
		end
	end
	self.db.settings[key] = value
end

-- Account-wide reads (highlight.lua etc.) follow the bags window's profile
function ns:Setting(key)
	return self:FrameSettings('inventory')[key]
end
