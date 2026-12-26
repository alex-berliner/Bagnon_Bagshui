--[[
	Bagnon_Bagshui: Settings window
	Port of Bagshui's Settings menu (Config/Settings.lua, Components/Inventory.Menus.Settings.lua) as a window.
	Sections follow Bagshui's order: Window, Structure, Design (Sizing, View, Colors), Item Stock, General.

	Settings shown per window (Bags / Bank tab) use ns:FrameSettings(frameId); account settings are shared.
	Other files add entries with ns:AddSetting(sectionId, def); any boolean in ns.DEFAULT_SETTINGS that no
	entry covers is listed under "Other" so new switches always have a control.

	def = {
		type = 'check' | 'slider' | 'dropdown' | 'color' | 'button',
		key?, label, title?, tip?, get?(frameId), set?(frameId, value), apply? ('items' | 'frame' | 'enabled' | function),
		min?, max?, step?, format?, choices?() -> { { value, text } }, menu?(root, frameId), enabled?(frameId), opacity?,
	}
--]]

local ADDON, ns = ...
if ns.disabled then return end

local UI, L = ns.UI, ns.L
local COLUMN_WIDTH = 270
local WINDOW_WIDTH, WINDOW_HEIGHT = 610, 600

local Settings = { sections = {}, order = {}, widgets = {}, frameId = 'inventory', known = {} }
ns.Settings = Settings


--[[ Registry ]]--

function ns:AddSettingsSection(id, title, column)
	if not Settings.sections[id] then
		Settings.sections[id] = { id = id, title = title, column = column or 1, items = {} }
		tinsert(Settings.order, id)
	end
	return Settings.sections[id]
end

function ns:AddSetting(sectionId, def)
	local section = Settings.sections[sectionId] or self:AddSettingsSection(sectionId, sectionId, 2)
	if def.first then
		tinsert(section.items, 1, def)
	else
		tinsert(section.items, def)
	end
	if def.key then Settings.known[def.key] = true end
	if Settings.window then
		Settings.dirty = true
	end
	return def
end


--[[ Values ]]--

local function Get(def)
	if def.get then return def.get(Settings.frameId) end
	return ns:FrameSettings(Settings.frameId)[def.key]
end

local function Apply(def)
	local apply = def.apply or 'frame'
	if type(apply) == 'function' then
		apply(Settings.frameId)
	elseif apply == 'enabled' then
		ns:ApplyEnabled()
	elseif apply == 'items' then
		ns:Refresh(true)
	elseif apply == 'frame' then
		ns:Refresh(true)
		UI:OutOfCombat(function()
			ns:ForActiveFrames(function(frame)
				if frame:IsShown() then frame:Layout() end
			end)
		end)
	end
end

local function Set(def, value)
	if def.set then
		def.set(Settings.frameId, value)
	else
		ns:SetSetting(def.key, value, Settings.frameId)
	end
	Apply(def)
	Settings:Refresh()
end

function ns:SettingsApply(how)
	Apply({ apply = how })
end


--[[ Built-in entries (Bagshui Config/Settings.lua, mapped to this addon) ]]--

local function Percent(v) return floor(v * 100 + 0.5) .. '%' end

local function Minutes(m)
	if m >= 1440 and m % 1440 == 0 then
		return format(m == 1440 and '%d day' or '%d days', m / 1440)
	elseif m >= 60 and m % 60 == 0 then
		return format(m == 60 and '%d hour' or '%d hours', m / 60)
	end
	return format('%d min', m)
end

local function FrameProfile(frameId)
	local frame = ns:GetFrame(frameId)
	return frame and frame.profile or (ns.Bagnon.player and ns.Bagnon.player.profile and ns.Bagnon.player.profile[frameId])
end

local function ColumnsKey(frameId)
	return frameId == 'bank' and 'windowMaxColumnsBank' or 'windowMaxColumns'
end

ns:AddSettingsSection('window', 'Window', 1)
ns:AddSettingsSection('structure', L.Structure, 1)
ns:AddSettingsSection('stock', 'Item Stock', 1)
ns:AddSettingsSection('general', 'General', 1)
ns:AddSettingsSection('sizing', 'Design: Sizing', 2)
ns:AddSettingsSection('view', 'Design: View', 2)
ns:AddSettingsSection('colors', 'Design: Colors', 2)
ns:AddSettingsSection('other', 'Other', 2)

ns:AddSetting('window', {
	type = 'check', label = 'Lock Position', tip = 'Don\'t allow the window to be moved (Alt+drag still moves it). Shared with Bagnon\'s lock setting.',
	get = function() return ns.Bagnon.sets and ns.Bagnon.sets.locked end,
	set = function(_, v) if ns.Bagnon.sets then ns.Bagnon.sets.locked = v end end, apply = 'none',
})
ns:AddSetting('window', {
	type = 'slider', label = 'Scale', title = 'Window Scale', tip = 'Relative size of the entire window (Bagnon\'s window scale).',
	min = 0.5, max = 2, step = 0.05, format = Percent,
	get = function(frameId) local p = FrameProfile(frameId); return p and p.scale or 1 end,
	set = function(frameId, v) local p = FrameProfile(frameId); if p then p.scale = v end end,
	apply = function(frameId)
		UI:OutOfCombat(function()
			local frame = ns:GetFrame(frameId)
			if frame then frame:Update() end
		end)
	end,
})
ns:AddSetting('window', {
	type = 'check', key = 'bank', label = 'Use Bagshui for the Bank', title = 'Replace Bank',
	tip = 'Give Bagnon\'s bank window the Bagshui layout too.', apply = 'enabled',
})

ns:AddSetting('structure', {
	type = 'check', key = 'stackEmptySlots', label = 'Stack Empty Slots',
	tip = 'Combine empty slots into single stacks (profession bags stack separately).', apply = 'items',
})
ns:AddSetting('structure', {
	type = 'check', key = 'compactRows', label = 'Compact Rows',
	tip = 'Move a row up into the row below it when there is room, so the window is shorter. Edit Mode always shows the real rows.', apply = 'items',
})
ns:AddSetting('structure', {
	type = 'check', key = 'hideGroupLabelsOverride', label = 'Hide Group Labels',
	tip = 'Suppress group labels, even if the Design Labels setting is enabled.',
})
ns:AddSetting('structure', {
	type = 'dropdown', key = 'defaultSortOrder', label = 'Default Sort Order',
	tip = 'How groups are sorted when they don\'t have a specific sort order assigned.', apply = 'items',
	manage = function() if ns.OpenSortOrders then ns:OpenSortOrders() end end,
	choices = function()
		local list = {}
		for _, order in ipairs(ns:AllSortOrders()) do
			tinsert(list, { value = order.id, text = order.name })
		end
		return list
	end,
})
ns:AddSetting('structure', {
	type = 'button', label = 'Reset Structure', tip = 'Restore the default groups and rows in this window\'s Structure profile.',
	set = function(frameId)
		ns:Confirm(format('Reset the %s structure to the default groups?', frameId == 'bank' and L.Bank or L.Bags), function()
			ns:ResetStructure(frameId)
			ns:EnsureStructures()
			Apply({})
		end)
	end, apply = 'none',
})

ns:AddSetting('sizing', {
	type = 'slider', label = 'Maximum Columns', tip = 'Window width limit in number of items per row.', min = 8, max = 30, step = 1,
	get = function(frameId) return ns:FrameSettings(frameId)[ColumnsKey(frameId)] end,
	set = function(frameId, v) ns:SetSetting(ColumnsKey(frameId), v, frameId) end,
})
Settings.known.windowMaxColumns, Settings.known.windowMaxColumnsBank = true, true
ns:AddSetting('sizing', { type = 'slider', key = 'itemSize', label = 'Item Size', tip = 'Height and width of items.', min = 20, max = 60, step = 1 })
ns:AddSetting('sizing', { type = 'slider', key = 'itemMargin', label = 'Item Margin', tip = 'Space between items.', min = 0, max = 15, step = 1 })
ns:AddSetting('sizing', { type = 'slider', key = 'groupPadding', label = 'Group Padding', tip = 'Space between group border and items within.', min = 0, max = 15, step = 1 })
ns:AddSetting('sizing', { type = 'slider', key = 'groupMargin', label = 'Group Margin', tip = 'Space between groups.', min = 0, max = 15, step = 1 })

ns:AddSetting('view', { type = 'check', key = 'showGroupLabels', label = 'Group Labels', tip = 'Show labels above groups.' })
ns:AddSetting('view', { type = 'check', key = 'showBagBar', label = 'Bag Bar', tip = 'Show the bag bar in the bottom left.' })
ns:AddSetting('view', { type = 'check', key = 'showMoney', label = 'Money', tip = 'Display money in the bottom right.' })
ns:AddSetting('view', {
	type = 'check', key = 'showCurrency', label = 'Currencies',
	tip = 'Display tracked currencies (Honor and so on) next to the money. Choose which in the character window: Currency tab, pick a currency, Show on Backpack.',
})
ns:AddSetting('view', {
	type = 'check', key = 'hearthInFooter', label = 'Hearthstone Button',
	tip = 'Show the hearthstone in the bottom toolbar instead of in a group. Applies to Bags only.', apply = 'items',
})
ns:AddSetting('view', {
	type = 'check', key = 'itemActiveQuestBadges', label = 'Active Quest Badges', apply = 'items',
	tip = 'Show a ? in the top left when the item is an objective of an active quest.',
})

for _, key in ipairs({ 'itemUsableColors', 'itemUsableBadges', 'itemQualityBadges', 'colorblindMode' }) do
	ns:AddSetting('view', { type = 'check', key = key, label = L['Setting_' .. key], tip = L['Setting_' .. key .. '_TooltipText'], apply = 'items' })
end

ns:AddSetting('colors', { type = 'color', key = 'windowBackground', label = 'Window Background', opacity = true })
ns:AddSetting('colors', { type = 'color', key = 'windowBorder', label = 'Window Border', opacity = true })
ns:AddSetting('colors', { type = 'color', key = 'groupBackgroundDefault', label = 'Group Background', tip = 'Used when a group has no color of its own.', opacity = true })
ns:AddSetting('colors', { type = 'color', key = 'groupBorderDefault', label = 'Group Border', tip = 'Used when a group has no color of its own.', opacity = true })
ns:AddSetting('colors', { type = 'color', key = 'groupLabelDefault', label = 'Group Labels', tip = 'Used when a group has no color of its own.', opacity = true })
ns:AddSetting('colors', { type = 'color', key = 'toolbarButtonColor', label = 'Toolbar Icons' })
ns:AddSetting('colors', {
	type = 'button', label = 'Reset Colors', tip = 'Restore Bagshui\'s default colors for this window.',
	set = function(frameId)
		for _, key in ipairs({ 'windowBackground', 'windowBorder', 'groupBackgroundDefault', 'groupBorderDefault', 'groupLabelDefault', 'toolbarButtonColor' }) do
			ns:SetSetting(key, CopyTable(ns.DEFAULT_SETTINGS[key]), frameId)
		end
	end,
})

local EXPIRATION = { 15, 30, 45, 60, 120, 360, 720, 1440, 2880, 4320, 10080 }
ns:AddSetting('stock', {
	type = 'dropdown', key = 'itemStockChangeExpiration', label = 'Change Expiration', apply = 'items',
	tip = 'After this time has elapsed, an item is no longer considered new, increased or decreased.',
	choices = function()
		local list = {}
		for _, m in ipairs(EXPIRATION) do tinsert(list, { value = m, text = Minutes(m) }) end
		return list
	end,
})
ns:AddSetting('stock', {
	type = 'button', label = 'Mark Items Unchanged', apply = 'none',
	tip = 'Set all items in this window as no longer new, increased or decreased.',
	set = function(frameId)
		local frame = ns:GetFrame(frameId)
		if frame then ns:ResetStockState(frame) end
	end,
})
Settings.known.itemStockBadgeFadeDuration = true  -- stock badges don't fade in this port


--[[ Window ]]--

local function Label(key)
	local text = key:gsub('(%l)(%u)', '%1 %2')
	return (text:gsub('^%l', strupper))
end

local function ChoiceText(def)
	local value = Get(def)
	for _, choice in ipairs(def.choices and def.choices(Settings.frameId) or {}) do
		if choice.value == value then return choice.text end
	end
	return value ~= nil and tostring(value) or ''
end

function Settings:CreateWidget(parent, def)
	local widget, height
	local title = def.title or def.label
	if def.type == 'check' then
		widget = UI:Check(parent, def.label, function() return Get(def) end, function(v) Set(def, v) end, title, def.tip)
		height = 22
	elseif def.type == 'slider' then
		widget = UI:Slider(parent, def.label, def.min, def.max, def.step, function() return Get(def) or def.min end,
			function(v) Set(def, v) end, def.format, title, def.tip)
		height = 34
	elseif def.type == 'dropdown' then
		widget = UI:Dropdown(parent, def.label, COLUMN_WIDTH - 20, function() return def.text and def.text(Settings.frameId) or ChoiceText(def) end,
			function(root)
				if def.menu then
					return def.menu(root, Settings.frameId, function(v) Set(def, v) end)
				end
				for _, choice in ipairs(def.choices(Settings.frameId)) do
					root:CreateRadio(choice.text, function() return Get(def) == choice.value end, function() Set(def, choice.value) end)
				end
				if def.manage then
					root:CreateDivider()
					root:CreateButton(L.Manage .. '…', def.manage)
				end
			end, title, def.tip)
		height = 38
	elseif def.type == 'color' then
		widget = UI:Color(parent, def.label, function() return Get(def) or { 1, 1, 1, 1 } end, function(v)
			if def.set then def.set(Settings.frameId, v) else ns:SetSetting(def.key, v, Settings.frameId) end
			Apply(def)
		end, def.opacity, title, def.tip)
		height = 18
	elseif def.type == 'button' then
		widget = UI:Button(parent, def.label, 150, function()
			if def.set then def.set(Settings.frameId) end
			Apply(def)
			Settings:Refresh()
		end, title, def.tip)
		widget.bshFixedWidth = true
		height = 20
	end
	widget.def = def
	return widget, height
end

function Settings:Build()
	local window = UI:Window('Settings', 'Bagshui Settings', WINDOW_WIDTH, WINDOW_HEIGHT)
	self.window = window
	local content = window.content

	-- Bags / Bank tabs (settings with inventory scope)
	self.tabs = {}
	local last
	for _, id in ipairs(ns.FRAMES) do
		local tab = UI:Button(content, id == 'bank' and L.Bank or L.Bags, 90, function()
			self.frameId = id
			self:Refresh()
		end)
		tab.icon = tab:CreateTexture(nil, 'OVERLAY')
		tab.icon:SetSize(12, 12)
		tab.icon:SetTexture(UI.Icon(id == 'bank' and 'Bank' or 'Bags'))
		tab.icon:SetPoint('LEFT', 8, 0)
		tab.label:ClearAllPoints()
		tab.label:SetPoint('LEFT', tab.icon, 'RIGHT', 6, 0)
		tab:SetPoint('TOPLEFT', last or content, last and 'TOPRIGHT' or 'TOPLEFT', last and 6 or 0, 0)
		tab.frameId = id
		self.tabs[id] = tab
		last = tab
	end
	self.hint = UI:Text(content, '', 'GameFontDisableSmall', 'RIGHT')
	self.hint:SetPoint('LEFT', last, 'RIGHT', 10, 0)
	self.hint:SetPoint('RIGHT', content, 'TOPRIGHT', 0, -10)

	self.scroll = UI:ScrollArea(content, WINDOW_WIDTH - UI.PADDING * 2, WINDOW_HEIGHT - UI.PADDING * 2 - UI.TITLE_HEIGHT - 30)
	self.scroll:SetPoint('TOPLEFT', 0, -28)
	self:Populate()
	window:HookScript('OnShow', function() Settings:Refresh() end)
end

function Settings:Populate()
	local child = self.scroll.child
	for _, widget in ipairs(self.widgets) do
		widget:Hide()
	end
	for _, header in ipairs(self.headers or {}) do
		header:Hide()
	end
	self.widgets, self.headers = {}, {}

	-- "Other": boolean settings that nothing else shows (e.g. ones added later)
	local other = self.sections.other
	local keys = {}
	for key, value in pairs(ns.DEFAULT_SETTINGS) do
		if type(value) == 'boolean' and not self.known[key] then tinsert(keys, key) end
	end
	sort(keys)
	for _, key in ipairs(keys) do
		ns:AddSetting('other', { type = 'check', key = key, label = Label(key) })
	end

	local stacks = {
		UI:Stack(child, 0, 4, COLUMN_WIDTH),
		UI:Stack(child, COLUMN_WIDTH + 30, 4, COLUMN_WIDTH),
	}
	for _, id in ipairs(self.order) do
		local section = self.sections[id]
		if #section.items > 0 then
			local stack = stacks[section.column] or stacks[2]
			local header = UI:Header(child, section.title)
			tinsert(self.headers, header)
			stack:Add(header, 14, 0, 6)
			for _, def in ipairs(section.items) do
				local widget, height = self:CreateWidget(child, def)
				stack:Add(widget, height, def.type == 'check' and 0 or 4, def.type == 'check' and 2 or 6)
				tinsert(self.widgets, widget)
			end
			stack:Space(10)
		end
	end
	child:SetHeight(max(stacks[1].y, stacks[2].y) + 8)
	self.dirty = nil
	self.scroll:Update()
end

function Settings:Refresh()
	if not self.window then return end
	if self.dirty then self:Populate() end
	for id, tab in pairs(self.tabs) do
		local selected = id == self.frameId
		tab:SetBackdropBorderColor(selected and 0.9 or 0.5, selected and 0.72 or 0.5, selected and 0.15 or 0.5, selected and 0.9 or 0.5)
		tab.icon:SetVertexColor(ns.COLOR.YELLOW[1], ns.COLOR.YELLOW[2], ns.COLOR.YELLOW[3], selected and 1 or 0.6)
	end
	self.window.title:SetText('Bagshui Settings: ' .. (self.frameId == 'bank' and L.Bank or L.Bags))
	self.hint:SetText(self.frameId == 'bank' and not ns.db.settings.bank and 'The bank uses Bagnon\'s layout' or '')
	for _, widget in ipairs(self.widgets) do
		if widget.Refresh then widget:Refresh() end
		local def = widget.def
		local enabled = not def.enabled or def.enabled(self.frameId)
		if widget.SetEnabled then widget:SetEnabled(enabled and true or false) end
	end
	self.scroll:Update()
end

function ns:OpenSettings(frameId)
	if not Settings.window then Settings:Build() end
	Settings.frameId = frameId or Settings.frameId
	Settings.window:Show()
	Settings.window:Raise()
	Settings:Refresh()
end

function ns:ToggleSettings(frameId)
	if Settings.window and Settings.window:IsShown() and (not frameId or frameId == Settings.frameId) then
		Settings.window:Hide()
	else
		self:OpenSettings(frameId)
	end
end

function ns:Confirm(text, onAccept, acceptText)
	return UI:Confirm(text, onAccept, acceptText)
end
