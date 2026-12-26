--[[
	Bagnon_Bagshui: window chrome
	Port of Bagshui's inventory window (Components/Inventory.Ui.lua, Inventory.Layout.lua UpdateToolbar,
	Config/Skins.lua): near-black window with a thin light border, menu icon at the top left, an icon
	toolbar ending in a red close button, and a footer with the bag bar, hearthstone and money.

	Bagnon's own widgets are reused where they exist: search box (SearchBar), sorting, offline character
	menu (OfflineSelector), bag bar (BagGroup) and money (MoneyFrame).
--]]

local ADDON, ns = ...
if ns.disabled then return end

local L = ns.L
local WINDOW_PADDING = 6     -- BsSkin.inventoryWindowPadding
local HEADER_HEIGHT = 22     -- BsSkin.inventoryHeaderFooterHeight
local HEADER_ADJUST = 2      -- BsSkin.inventoryHeaderFooterYAdjustment
local MIN_WIDTH = 400        -- BsSkin.inventoryWindowMinWidth
local TOOLBAR_SPACING = 8    -- BsSkin.toolbarSpacing
local GROUP_SPACING = 14     -- BsSkin.toolbarGroupSpacing
local CLOSE_OFFSET = 11      -- BsSkin.toolbarCloseButtonOffset
local BAG_BAR_SCALE = 0.75   -- BsSkin.bagBarScale

local function Icon(name)
	return ns.IMAGES .. 'Icons\\' .. name
end


--[[ Icon buttons (Ui:CreateIconButton) ]]--

local function SetIconColors(button)
	local s = button.bshFrameId and ns:FrameSettings(button.bshFrameId) or ns.db.settings
	local color = s.toolbarButtonColor or ns.COLOR.YELLOW
	local normal = button:GetNormalTexture()
	if button.checked then
		normal:SetVertexColor(1, 1, 1, 1)
	else
		normal:SetVertexColor(color[1], color[2], color[3], 1)
	end
	local disabled = button:GetDisabledTexture()
	if disabled then
		disabled:SetVertexColor(0.5, 0.5, 0.5, 0.5)
	end
end

local function CreateIconButton(parent, texture, onClick, size)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(size or 16, size or 16)
	button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	button:SetNormalTexture(texture)
	button:SetDisabledTexture(texture)
	button:GetDisabledTexture():SetDesaturated(true)
	button:SetHighlightTexture(texture, 'ADD')
	local hover = ns.COLOR.ICON_HOVER
	button:GetHighlightTexture():SetVertexColor(hover[1], hover[2], hover[3], 0.25)
	button:SetPushedTextOffset(0, 0)
	button:SetScript('OnClick', onClick)
	SetIconColors(button)
	return button
end

local function SetChecked(button, checked)
	button.checked = checked and true or false
	SetIconColors(button)
end


--[[ Chrome construction ]]--

local function OtherInventory(frame)
	return frame.id == 'bank' and 'inventory' or 'bank'
end

function ns:GetChrome(frame)
	local chrome = frame.bshChrome
	if chrome then return chrome end

	chrome = CreateFrame('Frame', nil, frame)
	chrome:SetAllPoints(frame)
	chrome:SetFrameLevel(max(frame:GetFrameLevel(), 1))
	frame.bshChrome = chrome

	-- window background and border (Ui:SetFrameBackdrop, CURVED)
	local bg = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
	bg:SetAllPoints(frame)
	bg:SetFrameLevel(0)
	bg:SetBackdrop(ns.BACKDROP_CURVED)
	chrome.bg = bg

	-- Drag the window by its empty space. bg sits below the Bagnon frame (level 0), and the frame
	-- itself is mouse-enabled (BagnonFrameTemplate), so the frame is what receives these events.
	-- Bagnon normally drags via its Title, which the skin hides.
	frame:RegisterForDrag('LeftButton')
	frame:HookScript('OnDragStart', function()
		if ns:IsActive(frame) and frame:CanDrag() then frame:StartMoving() end
	end)
	frame:HookScript('OnDragStop', function()
		frame:StopMovingOrSizing()
		frame:SavePosition()
	end)
	frame:HookScript('OnMouseUp', function(_, mouse)
		if mouse == 'RightButton' and ns:IsActive(frame) and ns.ClearEditCursor then ns:ClearEditCursor(frame) end
	end)

	local header = CreateFrame('Frame', nil, chrome)
	header:SetPoint('TOPLEFT', frame, 'TOPLEFT', WINDOW_PADDING, -WINDOW_PADDING - HEADER_ADJUST)
	header:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -WINDOW_PADDING, -WINDOW_PADDING - HEADER_ADJUST)
	header:SetHeight(HEADER_HEIGHT)
	chrome.header = header

	-- top left menu icon
	chrome.menu = CreateIconButton(header, Icon(frame.id == 'bank' and 'Bank' or 'Bags'), function(button)
		ns:OpenMainMenu(frame, button)
	end)
	chrome.menu:SetPoint('LEFT', header, 'LEFT', 5, 0)

	-- edit mode indicator: click to leave edit mode
	chrome.edit = CreateIconButton(header, Icon('Edit'), function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		ns:SetEditMode(frame, false)
	end)
	chrome.edit:SetPoint('LEFT', chrome.menu, 'RIGHT', TOOLBAR_SPACING, 0)
	chrome.edit:Hide()

	chrome.title = header:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	chrome.title:SetPoint('LEFT', chrome.edit, 'RIGHT', TOOLBAR_SPACING, 0)
	chrome.title:SetJustifyH('LEFT')
	chrome.title:SetWordWrap(false)

	-- close button (BsSkin.closeButtonSkinFunc)
	local close = CreateFrame('Button', nil, header)
	close:SetSize(18, 18)
	close:SetPoint('RIGHT', header, 'RIGHT', -6, 0)
	close:SetNormalTexture('Interface\\Buttons\\UI-Panel-MinimizeButton-Up')
	close:GetNormalTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetPushedTexture('Interface\\Buttons\\UI-Panel-MinimizeButton-Down')
	close:GetPushedTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetHighlightTexture('Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight', 'ADD')
	close:GetHighlightTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetScript('OnClick', function() ns.Bagnon.Frames:Hide(frame.id) end)
	chrome.close = close

	-- toolbar, right to left (Inventory:InitUi + PopulateToolbarAndMainMenuItems)
	local tb = {}
	chrome.toolbar = tb
	tb.catalog = CreateIconButton(header, Icon('Catalog'), function() ns:ToggleCatalog(frame) end)
	if frame.id == 'bank' then
		tb.keyring = CreateIconButton(header, Icon('Keyring'), function() ns:ToggleKeyring(frame) end)
		tb.other = CreateIconButton(header, Icon('Bags'), function() ns.Bagnon.Frames:Toggle('inventory') end)
	else
		tb.keyring = CreateIconButton(header, Icon('Keyring'), function() ns:ToggleKeyring(frame) end)
		tb.other = CreateIconButton(header, Icon('Bank'), function() ns.Bagnon.Frames:Toggle('bank') end)
	end
	if frame.id == 'bank' then
		-- Bagnon's bank DepositButton (hidden with the rest of its menu buttons): same click handler and options menu
		tb.deposit = CreateIconButton(header, Icon('Down'), function(button, mouse)
			GameTooltip:Hide()
			ns:Deposit(frame, button, mouse)
		end)
		tb.deposit:SetScript('OnEnter', function(button)
			GameTooltip:SetOwner(button, 'ANCHOR_BOTTOM')
			GameTooltip:SetText(L.DepositMaterials)
			GameTooltip:AddLine(L.DepositOptionsHint, 1, 1, 1)
			GameTooltip:Show()
		end)
		tb.deposit:SetScript('OnLeave', GameTooltip_Hide)
	end
	tb.character = CreateIconButton(header, Icon('CharacterRobed'), function(_, mouse) ns:CharacterMenu(frame, mouse) end)
	tb.highlight = CreateIconButton(header, Icon('HighlightChanges'), function() ns:ToggleHighlightChanges(frame) end)
	tb.showHide = CreateIconButton(header, Icon('Show'), function() ns:ToggleShowHidden(frame) end)
	tb.restack = CreateIconButton(header, Icon('Restack'), function() ns:Restack(frame) end)
	tb.resort = CreateIconButton(header, Icon('Resort'), function(_, mouse) ns:Organize(frame, mouse) end)
	tb.search = CreateIconButton(header, Icon('Search'), function() ns:OpenSearch(frame) end)

	local order = {
		{ tb.catalog, -CLOSE_OFFSET }, { tb.keyring, -TOOLBAR_SPACING }, { tb.other, -TOOLBAR_SPACING },
		{ tb.character, -GROUP_SPACING }, { tb.highlight, -GROUP_SPACING }, { tb.showHide, -TOOLBAR_SPACING },
		{ tb.restack, -GROUP_SPACING }, { tb.resort, -TOOLBAR_SPACING }, { tb.search, -GROUP_SPACING },
	}
	if frame.id == 'bank' then
		order[2], order[3] = order[3], order[2]  -- bank window: Catalog, Bags, Keyring
		tinsert(order, 4, { tb.deposit, -GROUP_SPACING })  -- own group, left of Keyring
	end
	local anchor = close
	for _, entry in ipairs(order) do
		entry[1]:SetPoint('RIGHT', anchor, 'LEFT', entry[2], 0)
		anchor = entry[1]
	end
	for _, button in pairs(tb) do
		button.bshFrameId = frame.id
	end
	chrome.menu.bshFrameId, chrome.edit.bshFrameId = frame.id, frame.id

	-- footer: bag bar on the left; hearthstone and money on the right
	local footer = CreateFrame('Frame', nil, chrome)
	footer:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', WINDOW_PADDING, WINDOW_PADDING + HEADER_ADJUST)
	footer:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -WINDOW_PADDING, WINDOW_PADDING + HEADER_ADJUST)
	footer:SetHeight(HEADER_HEIGHT)
	chrome.footer = footer

	local hearth = CreateFrame('Frame', nil, footer)
	hearth:SetSize(16, 16)
	chrome.hearth = hearth

	return chrome
end


--[[ Bagnon frame layout replacement ]]--

local function HideBagnonWidgets(frame)
	-- Bagnon 12.1.20 keeps the created buttons in frame.menu and MenuButtons holds constructor functions;
	-- before that MenuButtons held the buttons themselves.
	for _, list in ipairs({ frame.menu or {}, frame.MenuButtons or {} }) do
		for _, button in pairs(list) do
			if type(button) == 'table' and button.Hide then button:Hide() end
		end
	end
	local options = rawget(frame, 'OptionsToggle')
	if options then options:Hide() end
	if frame.skin then frame.skin:Hide() end
	if frame.CloseButton then frame.CloseButton:Hide() end
	if frame.Title then
		frame.Title:SetAlpha(0)
		frame.Title:EnableMouse(false)
		frame.Title:ClearAllPoints()
		frame.Title:SetPoint('TOPLEFT', frame, 'TOPLEFT', 0, 0)
		frame.Title:SetSize(1, 1)
	end
	frame:PlaceWidget('BrokerCarrousel', false)
end

function ns:RestoreFrame(frame)
	local chrome = frame.bshChrome
	if chrome then
		chrome:Hide()
		chrome.bg:Hide()
	end
	if frame.CloseButton then frame.CloseButton:Show() end
	if frame.Title then
		frame.Title:SetAlpha(1)
		frame.Title:EnableMouse(true)
	end
	local selector = rawget(frame, 'OfflineSelector')
	if selector then
		selector:SetAlpha(1)
		selector:EnableMouse(true)
		selector:ClearAllPoints()
	end
	-- Bagnon anchors these without clearing them first, so our own anchors would stretch them
	local items = rawget(frame, 'ItemGroup')
	if items then items:ClearAllPoints() end
	local bags = rawget(frame, 'BagGroup')
	if bags then bags:SetScale(1) end
	local money = rawget(frame, 'MoneyFrame')
	if money then money:SetScale(1) end
	frame.bshLayoutActive = nil
	local tabs = rawget(frame, 'TabGroup')
	if tabs and tabs.Update then
		for _, button in ipairs(tabs.buttons or {}) do button:ClearAllPoints() end
		tabs:Update()
	end
end


--[[ Sidebar ]]--
-- Bagnon's filter tabs and Bagnon_ItemGroups' group tabs hang in a column from just below the
-- window's top edge. Wrap them into more columns, growing away from the window, so they never reach
-- below its bottom edge.

local SIDEBAR_TOP = 33  -- Bagnon Frame:PlaceSidebar and Bagnon_ItemGroups ns:PlaceColumn
local SIDEBAR_GAP = 6   -- Bagnon TabGroup:LayoutTraits

-- buttons: the shown tabs in order. pitch: distance from one tab to the next, in the tabs' own units.
-- edge: the tabs' anchor point in holder; dir: 1 grows the extra columns right, -1 left.
local function WrapTabs(frame, holder, buttons, pitch, edge, dir)
	if #buttons < 2 or not pitch or pitch <= 0 then return end
	local scale = buttons[1]:GetScale()
	local size = buttons[1]:GetHeight()
	local room = (frame:GetHeight() - SIDEBAR_TOP - WINDOW_PADDING) / scale
	local rows = max(1, floor((room - size) / pitch) + 1)
	local cols = ceil(#buttons / rows)
	rows = ceil(#buttons / cols)  -- spread the tabs evenly over the columns

	for i, button in ipairs(buttons) do
		local col, row = floor((i - 1) / rows), (i - 1) % rows
		button:ClearAllPoints()
		button:SetPoint(edge, holder, edge, dir * col * pitch, -row * pitch)
	end
	holder:SetSize(((cols - 1) * pitch + size) * scale, ((rows - 1) * pitch + size) * scale)
end

local function ShownButtons(list)
	local shown = {}
	for _, button in ipairs(list or {}) do
		if button:IsShown() then tinsert(shown, button) end
	end
	return shown
end

function ns:WrapSidebar(frame)
	-- Bagnon's sidebar: right of the bank, left of the bags
	local tabs = rawget(frame, 'TabGroup')
	if tabs and tabs:IsShown() then
		local shown = ShownButtons(tabs.buttons)
		if shown[1] then
			local left = frame.id == 'inventory'
			WrapTabs(frame, tabs, shown, shown[1]:GetHeight() + SIDEBAR_GAP, left and 'TOPRIGHT' or 'TOPLEFT', left and -1 or 1)
		end
	end

	-- Bagnon_ItemGroups' group column. It has just been laid out as one column by PlaceSidebar, so the
	-- second tab's offset is its pitch.
	local column = frame.bigColumn
	if column and column:IsShown() then
		local shown = ShownButtons(column.buttons)
		if shown[2] then
			local _, _, _, _, y = shown[2]:GetPoint(1)
			local left = column.side == 'left'
			WrapTabs(frame, column, shown, y and -y, left and 'TOPRIGHT' or 'TOPLEFT', left and -1 or 1)
		end
	end
end

function ns:LayoutFrame(frame)
	frame.wait = (frame.wait or 0) + 1
	if frame.wait ~= 1 then return end

	frame.margin = frame.skin and frame.skin.margin or 0
	frame.inset = frame.skin and frame.skin.inset or 0
	frame.bshLayoutActive = true
	self:HookFrame(frame)

	local state = self:State(frame)
	local chrome = self:GetChrome(frame)
	local s = self:FrameSettings(frame.id)
	chrome:Show()
	chrome.bg:Show()
	chrome.bg:SetBackdropColor(unpack(s.windowBackground))
	local border = frame:IsCached() and ns.COLOR.RED or s.windowBorder
	chrome.bg:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)

	frame:PlaceSidebar()
	HideBagnonWidgets(frame)

	-- items
	local items = frame:GetWidget('ItemGroup', frame.Bags)
	items:SetScript('OnSizeChanged', function() frame:Layout() end)
	items:ClearAllPoints()
	local edgeX = state.editMode and 0 or (s.groupMargin + ns.SKIN.groupMarginFudge)
	local top = WINDOW_PADDING + HEADER_ADJUST + HEADER_HEIGHT + HEADER_ADJUST
	items:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -(WINDOW_PADDING + edgeX), -top)

	-- footer: bag bar (Bagnon BagGroup), scaled like Bagshui's bag bar
	local footerHeight = 37 * (s.itemSize / 37) * BAG_BAR_SCALE
	chrome.footer:SetHeight(footerHeight)
	local bagWidth = 0
	frame:PlaceWidget('BagGroup', s.showBagBar ~= false and function(bags)
		local scale = footerHeight / 32
		bags:SetScale(scale)
		bags:SetPoint('BOTTOMLEFT', chrome.footer, 'BOTTOMLEFT', 0, 0)
		bagWidth = bags:GetWidth() * scale
		return bagWidth, footerHeight
	end)

	-- money (Bagnon MoneyFrame) and hearthstone
	local moneyWidth = 0
	local moneyAnchor = chrome.footer
	if frame:HasMoney() and s.showMoney ~= false then
		frame:PlaceWidget('MoneyFrame', function(money)
			money:SetPoint('RIGHT', chrome.footer, 'RIGHT', 0, 0)
			moneyWidth = money:GetWidth()
			moneyAnchor = money
		end)
	else
		frame:PlaceWidget('MoneyFrame', false)
	end

	-- tracked currencies (Bagnon CurrencyTracker), left of the money. Its content is whatever the player
	-- marked "Show on Backpack" in the Currency tab; with nothing marked it is an empty 2px frame.
	local currencyWidth, currencyHeight = 0, 0
	frame:PlaceWidget('CurrencyTracker', 'NumberFontNormal', s.showCurrency and function(tracker)
		tracker:SetScript('OnSizeChanged', function() frame:Layout() end)
		tracker:SetPoint('RIGHT', moneyAnchor, moneyAnchor == chrome.footer and 'RIGHT' or 'LEFT', 0, 0)
		if tracker:GetWidth() > 2 then
			currencyWidth, currencyHeight = tracker:GetSize()
			moneyAnchor = tracker
		end
	end)
	-- many currencies wrap to more lines: the footer grows with them
	chrome.footer:SetHeight(max(footerHeight, currencyHeight))

	chrome.hearth:ClearAllPoints()
	if moneyAnchor == chrome.footer then
		chrome.hearth:SetPoint('RIGHT', chrome.footer, 'RIGHT', 0, 0)
	else
		chrome.hearth:SetPoint('RIGHT', moneyAnchor, 'LEFT', -8, 0)
	end

	-- size (Inventory:UpdateWindow final dimensions)
	local contentWidth = items:GetWidth()
	local contentHeight = items:GetHeight()
	local bottomEdge = state.editMode and 0 or (s.groupMargin + ns.SKIN.groupMarginFudge) * 2
	local width = max(MIN_WIDTH, contentWidth + 2 * (WINDOW_PADDING + edgeX), bagWidth + currencyWidth + moneyWidth + 60)
	local height = top + contentHeight + bottomEdge + HEADER_ADJUST + chrome.footer:GetHeight() + WINDOW_PADDING + HEADER_ADJUST

	-- While the window is open, bag changes don't resize it: it keeps its size and only grows when the
	-- contents no longer fit. The lock is dropped on close, by layout-changing actions (ns:Refresh), by
	-- filter changes (sidebar tabs, hidden bags) and when switching to another character's inventory.
	local owner = frame:GetOwner()
	local ownerKey = owner and format('%s-%s', tostring(owner.name), tostring(owner.realm)) or ''
	local lock = frame.bshSizeLock
	if lock and lock.owner == ownerKey then
		width, height = max(width, lock.width), max(height, lock.height)
	end
	frame.bshSizeLock = frame:IsShown() and { width = width, height = height, owner = ownerKey } or nil
	frame:SetSize(width, height)
	self:WrapSidebar(frame)

	self:UpdateChrome(frame)

	if frame.wait == 1 then
		frame.wait = 0
	else
		frame.wait = 0
		frame:Layout()
	end
end


--[[ Toolbar state (Inventory:UpdateToolbar) ]]--

function ns:UpdateChrome(frame)
	local chrome = frame.bshChrome
	if not chrome or not self:IsActive(frame) then return end
	local state = self:State(frame)
	local tb = chrome.toolbar
	local cached = frame:IsCached()

	-- edit mode indicator and "Structure: <Char> - <Realm>" title
	chrome.edit:SetShown(state.editMode and true or false)
	chrome.title:SetShown(state.editMode and true or false)
	if state.editMode then
		local owner = frame:GetOwner()
		local name = owner and owner.name or UnitName('player')
		local realm = owner and owner.realm or GetRealmName()
		chrome.title:SetText(format('%s: %s - %s', L.Structure, name or '?', realm or '?'))
	end

	-- search: Bagnon's search box takes the place of the left part of the toolbar
	local searching = self.Bagnon.canSearch and true or false
	tb.search:SetShown(not searching)
	local bar = frame.SearchBar
	if bar then
		bar:ClearAllPoints()
		bar:SetPoint('LEFT', state.editMode and chrome.title or chrome.menu, 'RIGHT', TOOLBAR_SPACING, 0)
		bar:SetPoint('RIGHT', tb.resort, 'LEFT', -GROUP_SPACING, 0)
		bar:SetHeight(20)
	end
	if state.editMode and searching then
		chrome.title:SetText('')
	end

	-- enabled states
	local partial = false
	for _, n in pairs(state.partialStacks or {}) do
		if n > 1 then partial = true break end
	end
	tb.restack:SetEnabled(partial and not cached)
	tb.resort:SetEnabled(not cached)
	tb.showHide:SetEnabled((state.hasHiddenGroups or state.hasHiddenItems or state.showHidden) and true or false)
	tb.highlight:SetEnabled((self:HasChanges(frame) or state.highlightChanges) and true or false)
	tb.keyring:SetEnabled((HasKey and HasKey() and KEYRING_CONTAINER) and true or false)
	tb.catalog:SetEnabled(self.ToggleCatalog and true or false)
	if tb.deposit then
		local deposit = self:CanDeposit(frame)
		tb.deposit:SetShown(deposit)
		tb.deposit:SetEnabled(not cached)
		-- close the gap when hidden
		tb.character:ClearAllPoints()
		tb.character:SetPoint('RIGHT', deposit and tb.deposit or tb.keyring, 'LEFT', -GROUP_SPACING, 0)
	end
	SetChecked(tb.catalog, self.IsCatalogShown and self:IsCatalogShown())
	SetChecked(tb.showHide, state.showHidden)
	SetChecked(tb.highlight, state.highlightChanges)
	SetChecked(tb.keyring, self.db.showKeyring)
	for _, button in pairs(tb) do
		SetIconColors(button)
	end
	SetIconColors(chrome.menu)
	SetIconColors(chrome.edit)

	-- character menu: Bagnon's offline selector, kept invisible under our icon
	if frame:HasOfflineSelector() then
		local selector = frame:GetWidget('OfflineSelector')
		selector:ClearAllPoints()
		selector:SetPoint('CENTER', tb.character, 'CENTER')
		selector:SetAlpha(0)
		selector:EnableMouse(false)
		tb.character:SetEnabled(true)
	else
		tb.character:SetEnabled(false)
	end
end


--[[ Frame hooks ]]--

function ns:HookFrame(frame)
	if frame.bshHooked then return end
	frame.bshHooked = true

	-- Bagshui Inventory:UiFrame_OnShow / UiFrame_OnHide
	frame:HookScript('OnShow', function(f)
		local state = ns:State(f)
		state.editMode, state.highlightChanges, state.showHidden = false, false, false
		state.cursor = nil
	end)
	frame:HookScript('OnHide', function(f)
		f.bshSizeLock = nil
		f.bshFrozen = nil
		if ns.ClearEditCursor then ns:ClearEditCursor(f) end
		local state = ns:State(f)
		state.editMode, state.highlightChanges = false, false
	end)
end

function ns:InstallSkinHooks()
	local Frame = self.Bagnon.Frame
	if not (Frame and Frame.Layout and Frame.PlaceWidget and Frame.PlaceSidebar) then
		return self:Print('Bagnon internals changed; the window skin is disabled.')
	end

	local Layout = Frame.Layout
	Frame.Layout = function(frame, ...)
		if ns:IsActive(frame) then
			return ns:LayoutFrame(frame)
		elseif frame.bshLayoutActive then
			ns:RestoreFrame(frame)
		end
		return Layout(frame, ...)
	end

	self:RegisterSignal('SEARCH_TOGGLED', function()
		ns:ForActiveFrames(function(frame) ns:UpdateChrome(frame) end)
	end)

	-- Bagnon re-stacks the tabs whenever rules, owner or filters change
	local Tabs = self.Bagnon.TabGroup
	if Tabs and Tabs.Update then
		hooksecurefunc(Tabs, 'Update', function(tabs)
			local frame = tabs.frame
			if frame and frame.bshLayoutActive and ns:IsActive(frame) then
				ns:WrapSidebar(frame)
			end
		end)
	end

	-- Filter changes (sidebar tabs, hiding a bag) are user actions, so the window resizes right away.
	for _, id in ipairs(self.FRAMES) do
		self:RegisterSignal(id .. '.FILTERS_CHANGED', function()
			local frame = ns:GetFrame(id)
			if frame and ns:IsActive(frame) then
				ns:RefreshFrame(frame)
			end
		end)
	end
end

function ns:InstallHooks()
	if self.hooksInstalled then return end
	self.hooksInstalled = true
	self:InstallLayoutHooks()
	self:InstallSkinHooks()

	if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded('Bagnon_ItemGroups') then
		self:Print(L.ItemGroupsLoaded)
		self:OfferDisableItemGroups()
	end
end

-- Item Groups' Normal-tab hiding and tab column overlap Bagshui's categories: offer to turn it off.
-- Keep asks again next login; Don't Ask Again stops the popup (the chat line stays).
function ns:OfferDisableItemGroups()
	if not self.db.enabled or self.db.keepItemGroups or not StaticPopup_Show then return end
	StaticPopupDialogs.BAGNON_BAGSHUI_ITEMGROUPS = {
		text = L.ItemGroupsPopup,
		button1 = L.DisableAndReload,
		button2 = L.Keep,
		button3 = L.DontAskAgain,
		OnAccept = function()
			C_AddOns.DisableAddOn('Bagnon_ItemGroups')  -- no character: all characters
			C_AddOns.SaveAddOns()
			ReloadUI()
		end,
		OnAlt = function()
			ns.db.keepItemGroups = true
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}
	-- after the loading screen, so the popup isn't missed
	C_Timer.After(3, function()
		if C_AddOns.IsAddOnLoaded('Bagnon_ItemGroups') then
			StaticPopup_Show('BAGNON_BAGSHUI_ITEMGROUPS')
		end
	end)
end


--[[ Enable / disable (slash command) ]]--

function ns:ApplyEnabled()
	if InCombatLockdown() then
		self.pendingToggle = true
		return self:Print('the change will apply after combat.')
	end
	for _, id in ipairs(self.FRAMES) do
		local frame = self:GetFrame(id)
		if frame then
			frame.bshSizeLock = nil
			frame.bshFrozen = nil
			if not self:IsActive(frame) and frame.bshLayoutActive then
				self:RestoreFrame(frame)
			end
			frame:UpdateVisuals()
			local items = rawget(frame, 'ItemGroup')
			if items then
				items.bshLastLayout = nil
				frame.bshSizeLock = nil  -- UpdateVisuals just locked the size of the other layout's grid
				items:Layout()
			end
		end
	end
end
