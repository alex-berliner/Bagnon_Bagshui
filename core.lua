--[[
	Bagnon_Bagshui: core
	Namespace, saved variables, events, combat queue and the coalesced layout scheduler.

	Bagshui (https://github.com/veechs/Bagshui) is MIT licensed. Data and art in this addon
	are ported from it; see Images/LICENSE-Bagshui.txt.
--]]

local ADDON, ns = ...
_G.BagnonBagshui = ns

ns.ADDON = ADDON
ns.Bagnon = _G.Bagnon
ns.FRAMES = { 'inventory', 'bank' }
ns.IMAGES = 'Interface\\AddOns\\' .. ADDON .. '\\Images\\'
ns.PINK = '|cffdb4e97'
ns.GOLD = NORMAL_FONT_COLOR_CODE or '|cffffd200'

-- Bagshui's BS_COLOR values (Bagshui.lua)
ns.COLOR = {
	YELLOW = { 0.9, 0.72, 0.15 },  -- toolbar icons
	ICON_HOVER = { 0.95, 0.9, 0.9 },
	GRAY = { 0.5, 0.5, 0.5 },
	WHITE = { 1, 1, 1 },
	RED = { 0.8, 0, 0 },
}

-- English strings taken from Bagshui Locale/enUS.lua
local L = {
	Bags = 'Bags', Bank = 'Bank', Keyring = 'Keyring', Catalog = 'Catalog',
	EditMode = 'Edit Mode', Settings = 'Settings', Actions = 'Actions', Manage = 'Manage', Toggle = 'Toggle',
	Search = 'Search', Organize = 'Organize', Restack = 'Restack', ShowHidden = 'Show Hidden',
	HighlightChanges = 'Highlight Changes', Character = 'Character',
	DepositMaterials = 'Deposit All Materials', DepositOptionsHint = 'Right-click: options',
	Categories = 'Categories', SortOrders = 'Sort Orders', Profiles = 'Profiles',
	Structure = 'Structure', Group = 'Group', Item = 'Item', Category = 'Category',
	Rename = 'Rename', Move = 'Move', Delete = 'Delete', New = 'New', Hide = 'Hide',
	SortOrder = 'Sort Order', UseDefault = 'Use Default', HideGroup = 'Hide Group',
	HideItem = 'Hide Item', AssignToCategory = 'Assign to Category', ResetStockState = 'Reset Stock State',
	RemoveAssignment = 'Remove Direct Assignment', UnnamedGroup = '(Unnamed Group)',
	NewGroup = 'New Group', NewCategory = 'New Category',
	ItemGroupsLoaded = 'Bagnon_ItemGroups is loaded. Bagshui already groups your items, so we recommend disabling Item Groups: it hides items on its Normal tab and adds a second column of tabs.',
	ItemGroupsPopup = 'Bagnon_ItemGroups is loaded.\n\nBagshui already groups your items. Item Groups hides items on its Normal tab and adds a second column of tabs, so we recommend disabling it.\n\nDisable it for all characters and reload?',
	DisableAndReload = 'Disable and Reload', Keep = 'Keep', DontAskAgain = "Don't Ask Again",
}
ns.L = L

local PREFIX = ns.PINK .. 'Bagshui|r: '
function ns:Print(...)
	print(PREFIX .. strjoin(' ', tostringall(...)))
end

if not ns.Bagnon then
	print(PREFIX .. 'Bagnon was not found; Bagnon_Bagshui is disabled.')
	ns.disabled = true
	return
end


--[[ Saved variables ]]--

-- Bagshui Config/Settings.lua defaults (Design/Structure scope), plus our own switches
ns.DEFAULT_SETTINGS = {
	windowMaxColumns = 13,  -- inventory; bank uses windowMaxColumnsBank
	windowMaxColumnsBank = 16,
	itemSize = 35,
	itemMargin = 2,
	groupMargin = 8,
	groupPadding = 0,
	stackEmptySlots = true,
	compactRows = true,  -- merge a row into the one below when that doesn't make it taller
	showGroupLabels = true,
	defaultSortOrder = 'Default',
	itemStockChangeExpiration = 45,  -- minutes
	itemStockBadgeFadeDuration = 15,  -- minutes
	itemActiveQuestBadges = true,
	itemUsableColors = true,   -- red/green icon tint for unusable/known items
	itemUsableBadges = false,  -- top-left unusable/known badge
	itemQualityBadges = false, -- bottom-left quality badge
	colorblindMode = false,    -- forces the quality and unusable badges on
	windowBackground = { 0.090, 0.085, 0.090, 0.95 },
	windowBorder = { 0.900, 0.850, 0.900, 0.98 },
	groupBackgroundDefault = { 0.090, 0.085, 0.090, 0.95 },
	groupBorderDefault = { 0.900, 0.850, 0.900, 0.5 },
	groupLabelDefault = { 1, 1, 1, 0.8 },
	toolbarButtonColor = { 0.9, 0.72, 0.15 },
	hearthInFooter = true,
	bank = true,  -- skin the bank window too
	hideGroupLabelsOverride = false,
	showBagBar = true,
	showMoney = true,
	showCurrency = false,  -- tracked currencies next to the money
}

function ns:InitDB()
	local db = type(Bagnon_BagshuiDB) == 'table' and Bagnon_BagshuiDB or {}
	Bagnon_BagshuiDB = db

	db.version = 1
	if db.enabled == nil then db.enabled = true end
	db.settings = type(db.settings) == 'table' and db.settings or {}
	for k, v in pairs(self.DEFAULT_SETTINGS) do
		if db.settings[k] == nil then
			db.settings[k] = type(v) == 'table' and CopyTable(v) or v
		end
	end
	db.structure = type(db.structure) == 'table' and db.structure or {}
	db.customCategories = type(db.customCategories) == 'table' and db.customCategories or {}
	db.assignments = type(db.assignments) == 'table' and db.assignments or {}  -- itemID -> categoryId
	db.hiddenItems = type(db.hiddenItems) == 'table' and db.hiddenItems or {}  -- itemID -> true
	db.wishlist = type(db.wishlist) == 'table' and db.wishlist or {}  -- itemID -> true (Wishlist() rule)
	db.showKeyring = db.showKeyring and true or false
	self.db = db

	local char = type(Bagnon_BagshuiCharDB) == 'table' and Bagnon_BagshuiCharDB or {}
	Bagnon_BagshuiCharDB = char
	char.counts = type(char.counts) == 'table' and char.counts or {}  -- frameId -> itemID -> count
	char.stock = type(char.stock) == 'table' and char.stock or {}  -- frameId -> itemID -> {state, date}
	char.equipped = type(char.equipped) == 'table' and char.equipped or {}  -- itemID -> true (Equipped() rule)
	char.professionCrafts = type(char.professionCrafts) == 'table' and char.professionCrafts or {}  -- itemID -> {profession -> true}
	char.professionReagents = type(char.professionReagents) == 'table' and char.professionReagents or {}
	self.char = char

	if self.EnsureStructures then
		self:EnsureStructures()
	end
end

function ns:Setting(key)
	return self.db.settings[key]
end


--[[ Frames ]]--

function ns:GetFrame(id)
	local frames = self.Bagnon.Frames
	local frame = frames and frames.Get and frames:Get(id)
	if frame and frame[0] then
		return frame
	end
end

function ns:IsActive(frame)
	return self.db and self.db.enabled and frame and (frame.id == 'inventory' or (frame.id == 'bank' and self.db.settings.bank)) and true or false
end

function ns:ForActiveFrames(func)
	for _, id in ipairs(self.FRAMES) do
		local frame = self:GetFrame(id)
		if frame and self:IsActive(frame) then
			func(frame)
		end
	end
end

-- frame state that resets each time the window opens (Bagshui Inventory:UiFrame_OnShow)
function ns:State(frame)
	frame.bshState = frame.bshState or {}
	return frame.bshState
end


--[[ Layout scheduling ]]--
-- Layouts are coalesced: at most one pass per frame per item group, and none in combat.

local pending, timerSet = {}, false
ns.combatQueue = {}

local function RunPending()
	timerSet = false
	for items in pairs(pending) do
		pending[items] = nil
		ns:RequestLayout(items)
	end
end

function ns:RequestLayout(items)
	if not items then return end
	if InCombatLockdown() then
		self.combatQueue[items] = true
		if self.CombatRefresh then self:CombatRefresh(items) end
		return
	end

	local now = GetTime()
	if items.bshLastLayout ~= now then
		items.bshLastLayout = now
		local ok, err = pcall(self.LayoutItems, self, items)
		if not ok then
			self:LayoutFailed(items, err)
		end
	else
		pending[items] = true
		if not timerSet then
			timerSet = true
			C_Timer.After(0, RunPending)
		end
	end
end

function ns:LayoutFailed(items, err)
	if not self.layoutErrorShown then
		self.layoutErrorShown = true
		self:Print('layout failed, please report:', tostring(err))
	end
	geterrorhandler()(err)
end

-- Ask every visible active window to re-layout its items and chrome.
-- keepSize: the refresh comes from game data (item info, combat end, skills, professions, outfits),
-- not a user action, so an open window keeps its size. Only user actions may resize an open window.
function ns:Refresh(full, keepSize)
	if full then
		self.categoryCache = {}
	end
	self:ForActiveFrames(function(frame)
		self:RefreshFrame(frame, keepSize)
	end)
end

function ns:RefreshFrame(frame, keepSize)
	if not keepSize then
		frame.bshSizeLock = nil
		frame.bshFrozen = nil -- a user action re-sorts the open window (layout.lua, FrozenLayout)
	end
	if frame:IsShown() then
		local items = rawget(frame, 'ItemGroup')
		if items then
			items.bshLastLayout = nil
			self:RequestLayout(items)
		end
	end
end


--[[ Signals from Bagnon (WildAddon callbacks, without touching Bagnon's own registrations) ]]--

function ns:RegisterSignal(event, func)
	local WildAddon = LibStub('WildAddon-1.1', true)
	if WildAddon and WildAddon.Register and self.Bagnon.Tag then
		self.signalOwners = self.signalOwners or {}
		local owner = {}
		tinsert(self.signalOwners, owner)
		WildAddon.Register(owner, self.Bagnon.Tag .. event, function(_, ...) func(...) end)
	end
end


--[[ Events ]]--

local events = CreateFrame('Frame')
ns.events = events
events:RegisterEvent('ADDON_LOADED')
events:RegisterEvent('PLAYER_LOGIN')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:RegisterEvent('GET_ITEM_INFO_RECEIVED')
events:RegisterEvent('PLAYER_EQUIPMENT_CHANGED')

local infoTimer
events:SetScript('OnEvent', function(_, event, arg1)
	if event == 'ADDON_LOADED' then
		if arg1 == ADDON then
			ns:InitDB()
		end

	elseif event == 'PLAYER_LOGIN' then
		-- Hook at login so we wrap outside Bagnon_ItemGroups (which hooks at its ADDON_LOADED)
		-- and before Bagnon creates its frames on PLAYER_ENTERING_WORLD.
		if ns.InstallHooks then ns:InstallHooks() end
		if ns.RecordEquipped then ns:RecordEquipped() end

	elseif event == 'PLAYER_REGEN_ENABLED' then
		for items in pairs(ns.combatQueue) do
			ns.combatQueue[items] = nil
			items.bshLastLayout = nil
			ns:RequestLayout(items)
		end
		if ns.pendingToggle then
			ns.pendingToggle = nil
			ns:ApplyEnabled()
		end

	elseif event == 'GET_ITEM_INFO_RECEIVED' then
		-- Categories depend on item data; re-layout once the burst of replies settles.
		if ns.waitingForItems and ns.waitingForItems[arg1] then
			ns.waitingForItems[arg1] = nil
			if not infoTimer then
				infoTimer = true
				C_Timer.After(0.2, function()
					infoTimer = nil
					ns:Refresh(false, true)
				end)
			end
		end

	elseif event == 'PLAYER_EQUIPMENT_CHANGED' then
		if ns.RecordEquipped then ns:RecordEquipped() end
	end
end)
