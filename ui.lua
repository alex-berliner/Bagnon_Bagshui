--[[
	Bagnon_Bagshui: UI widgets
	Small port of Bagshui's Ui.Window / Ui.ScrollableList / Ui.EditBox / Ui.Dialog / Ui.Button helpers,
	used by the Settings, Categories, Sort Orders, Profiles, Share and Catalog windows.

	Look: near-black panel with a thin gray tooltip-edge border (BsSkin frameBackgroundColor,
	editBoxBackgroundColor/editBoxBorderColor), gold section headers and Bagshui's yellow icons.
	Nothing here touches secure frames or item buttons, so all of it is usable in combat.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local UI = {}
ns.UI = UI

local WHITE = 'Interface\\Buttons\\WHITE8X8'
local EDGE = 'Interface\\Tooltips\\UI-Tooltip-Border'
UI.PADDING = 10        -- BsSkin.windowPadding
UI.TITLE_HEIGHT = 20   -- BsSkin.windowTitleBarHeight
UI.SPACING = 8         -- BsSkin.toolbarSpacing
UI.GROUP_SPACING = 14  -- BsSkin.toolbarGroupSpacing

UI.COLORS = {
	window = { 0.09, 0.085, 0.09, 0.97 },
	border = { 0.55, 0.55, 0.55, 0.9 },
	box = { 0, 0, 0, 0.25 },            -- BsSkin.editBoxBackgroundColor
	boxBorder = { 0.5, 0.5, 0.5, 0.5 }, -- BsSkin.editBoxBorderColor
	selected = { 0.9, 0.72, 0.15, 0.25 },
	hover = { 1, 1, 1, 0.08 },
}

local WINDOW_BACKDROP = {
	bgFile = WHITE, tile = true, tileSize = 8,
	edgeFile = EDGE, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
local BOX_BACKDROP = {
	bgFile = WHITE, tile = true, tileSize = 8,
	edgeFile = EDGE, edgeSize = 12,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
UI.WINDOW_BACKDROP, UI.BOX_BACKDROP = WINDOW_BACKDROP, BOX_BACKDROP

function UI.Icon(name)
	if name:find('\\') then
		return ns.IMAGES .. name
	end
	return ns.IMAGES .. 'Icons\\' .. name
end

function UI:SetBox(frame, backdrop)
	frame:SetBackdrop(backdrop or BOX_BACKDROP)
	local c, b = self.COLORS.box, self.COLORS.boxBorder
	frame:SetBackdropColor(c[1], c[2], c[3], c[4])
	frame:SetBackdropBorderColor(b[1], b[2], b[3], b[4])
end


--[[ Combat ]]--

local queued = {}
local combat = CreateFrame('Frame')
combat:RegisterEvent('PLAYER_REGEN_ENABLED')
combat:SetScript('OnEvent', function()
	local list = queued
	queued = {}
	for _, func in ipairs(list) do
		func()
	end
end)

--- Run `func` now, or once combat ends (for anything that resizes or rescales Bagnon's frames).
function UI:OutOfCombat(func)
	if InCombatLockdown() then
		tinsert(queued, func)
		ns:Print('the change will apply after combat.')
	else
		func()
	end
end


--[[ Tooltips ]]--

function UI:ShowTooltip(owner, title, text, anchor)
	if not title and not text then return end
	GameTooltip:SetOwner(owner, anchor or 'ANCHOR_RIGHT')
	if title then
		GameTooltip:AddLine(title, 1, 1, 1)
	end
	if type(text) == 'function' then
		text(GameTooltip)
	elseif text and text ~= '' then
		GameTooltip:AddLine(text, nil, nil, nil, true)
	end
	GameTooltip:Show()
end

--- Attach a static or computed tooltip to a frame.
function UI:Tooltip(frame, title, text, anchor)
	frame.bshTipTitle, frame.bshTipText, frame.bshTipAnchor = title, text, anchor
	if not frame.bshTipHooked then
		frame.bshTipHooked = true
		frame:HookScript('OnEnter', function(f)
			local t = f.bshTipTitle
			if type(t) == 'function' then t = t(f) end
			UI:ShowTooltip(f, t, f.bshTipText, f.bshTipAnchor)
		end)
		frame:HookScript('OnLeave', function() GameTooltip:Hide() end)
	end
end


--[[ Text ]]--

function UI:Text(parent, text, font, justify)
	local fs = parent:CreateFontString(nil, 'OVERLAY', font or 'GameFontHighlightSmall')
	fs:SetJustifyH(justify or 'LEFT')
	fs:SetText(text or '')
	return fs
end

-- Gold section header (Bagshui menu titles)
function UI:Header(parent, text)
	local fs = self:Text(parent, text, 'GameFontNormal')
	fs:SetTextColor(1, 0.82, 0)
	return fs
end


--[[ Buttons ]]--

local function IconColors(button)
	local c = (ns.db and ns.db.profiles and ns:FrameSettings('inventory').toolbarButtonColor) or ns.COLOR.YELLOW
	local tex = button:GetNormalTexture()
	if button.bshColor then c = button.bshColor end
	if button.checked then
		tex:SetVertexColor(1, 1, 1, 1)
	else
		tex:SetVertexColor(c[1], c[2], c[3], 1)
	end
	local disabled = button:GetDisabledTexture()
	if disabled then disabled:SetVertexColor(0.5, 0.5, 0.5, 0.5) end
end

-- Ui:CreateIconButton
function UI:IconButton(parent, icon, onClick, title, text, size)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(size or 16, size or 16)
	button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	self:SetIcon(button, icon)
	button:SetPushedTextOffset(0, 0)
	button:SetScript('OnClick', function(b, mouse)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		if onClick then onClick(b, mouse) end
	end)
	if title or text then
		self:Tooltip(button, title, text)
	end
	return button
end

function UI:SetIcon(button, icon, color)
	local texture = UI.Icon(icon)
	button:SetNormalTexture(texture)
	button:SetDisabledTexture(texture)
	local disabled = button:GetDisabledTexture()
	if disabled and disabled.SetDesaturated then disabled:SetDesaturated(true) end
	button:SetHighlightTexture(texture, 'ADD')
	local hover = ns.COLOR.ICON_HOVER
	button:GetHighlightTexture():SetVertexColor(hover[1], hover[2], hover[3], 0.25)
	button.bshColor = color
	IconColors(button)
end

function UI:SetIconChecked(button, checked)
	button.checked = checked and true or false
	IconColors(button)
end

-- Flat text button
function UI:Button(parent, text, width, onClick, title, tip)
	local button = CreateFrame('Button', nil, parent, 'BackdropTemplate')
	button:SetSize(width or 80, 20)
	self:SetBox(button)
	button:RegisterForClicks('LeftButtonUp')
	local label = self:Text(button, text, 'GameFontHighlightSmall', 'CENTER')
	label:SetPoint('CENTER', 0, 0)
	button.label = label
	button:SetFontString(label)
	button:SetScript('OnEnter', function(b)
		if b:IsEnabled() then b:SetBackdropBorderColor(0.9, 0.72, 0.15, 0.9) end
	end)
	button:SetScript('OnLeave', function(b)
		local c = UI.COLORS.boxBorder
		b:SetBackdropBorderColor(c[1], c[2], c[3], c[4])
	end)
	button:SetScript('OnClick', function(b)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		if onClick then onClick(b) end
	end)
	button:SetScript('OnEnable', function(b) b.label:SetTextColor(1, 1, 1) end)
	button:SetScript('OnDisable', function(b) b.label:SetTextColor(0.5, 0.5, 0.5) end)
	if title or tip then
		self:Tooltip(button, title, tip)
	end
	return button
end

local function CloseButton(parent, onClick)
	local close = CreateFrame('Button', nil, parent)
	close:SetSize(18, 18)
	close:SetNormalTexture('Interface\\Buttons\\UI-Panel-MinimizeButton-Up')
	close:GetNormalTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetPushedTexture('Interface\\Buttons\\UI-Panel-MinimizeButton-Down')
	close:GetPushedTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetHighlightTexture('Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight', 'ADD')
	close:GetHighlightTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetScript('OnClick', onClick)
	return close
end


--[[ Windows (Ui.Window) ]]--

UI.windows = {}

local function SavePosition(window)
	if not (ns.db and window.bshKey) then return end
	ns.db.windows = ns.db.windows or {}
	local point, _, relPoint, x, y = window:GetPoint(1)
	ns.db.windows[window.bshKey] = { point, relPoint, x, y }
end

function UI:Window(key, title, width, height)
	local window = CreateFrame('Frame', 'BagnonBagshui' .. key .. 'Window', UIParent, 'BackdropTemplate')
	window.bshKey = key
	window:SetSize(width, height)
	window:SetBackdrop(WINDOW_BACKDROP)
	local c, b = self.COLORS.window, self.COLORS.border
	window:SetBackdropColor(c[1], c[2], c[3], c[4])
	window:SetBackdropBorderColor(b[1], b[2], b[3], b[4])
	window:SetFrameStrata('HIGH')
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag('LeftButton')
	window:SetScript('OnDragStart', window.StartMoving)
	window:SetScript('OnDragStop', function(w)
		w:StopMovingOrSizing()
		SavePosition(w)
	end)
	window:Hide()

	local saved = ns.db and ns.db.windows and ns.db.windows[key]
	if saved then
		window:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
	else
		window:SetPoint('CENTER', UIParent, 'CENTER', 0, 40)
	end

	local logo = window:CreateTexture(nil, 'ARTWORK')
	logo:SetSize(14, 14)
	logo:SetTexture(UI.Icon('Bags'))
	local y = ns.COLOR.YELLOW
	logo:SetVertexColor(y[1], y[2], y[3])
	logo:SetPoint('TOPLEFT', UI.PADDING, -UI.PADDING + 1)
	window.logo = logo

	window.title = self:Text(window, title, 'GameFontHighlight')
	window.title:SetPoint('LEFT', logo, 'RIGHT', 6, 0)
	window.title:SetPoint('RIGHT', window, 'TOPRIGHT', -36, -UI.PADDING - 6)
	window.title:SetWordWrap(false)

	window.close = CloseButton(window, function() window:Hide() end)
	window.close:SetPoint('TOPRIGHT', -UI.PADDING + 4, -UI.PADDING + 4)

	-- content area below the title bar
	local content = CreateFrame('Frame', nil, window)
	content:SetPoint('TOPLEFT', UI.PADDING, -(UI.PADDING + UI.TITLE_HEIGHT))
	content:SetPoint('BOTTOMRIGHT', -UI.PADDING, UI.PADDING)
	window.content = content

	window:SetScript('OnShow', function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end)
	window:HookScript('OnHide', function() PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840) end)

	tinsert(UISpecialFrames, window:GetName())
	self.windows[key] = window
	return window
end

function UI:Toggle(window)
	window:SetShown(not window:IsShown())
end


--[[ Check boxes ]]--

function UI:Check(parent, label, get, set, title, tip)
	local check = CreateFrame('CheckButton', nil, parent, 'UICheckButtonTemplate')
	check:SetSize(22, 22)
	check.bshFixedWidth = true
	if type(check.Text) == 'table' then check.Text:SetText('') end
	local text = self:Text(check, label, 'GameFontHighlightSmall')
	text:SetPoint('LEFT', check, 'RIGHT', 2, 1)
	check.label = text
	check:SetHitRectInsets(0, -min(160, (text:GetStringWidth() or 60) + 4), 0, 0)
	check.Refresh = function(c)
		c:SetChecked(get() and true or false)
	end
	check:SetScript('OnClick', function(c)
		PlaySound(c:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		set(c:GetChecked() and true or false)
		c:Refresh()
	end)
	check:SetScript('OnEnable', function(c) c.label:SetTextColor(1, 1, 1) end)
	check:SetScript('OnDisable', function(c) c.label:SetTextColor(0.5, 0.5, 0.5) end)
	if title or tip then
		self:Tooltip(check, title or label, tip)
	end
	check:Refresh()
	return check
end


--[[ Edit boxes (Ui.EditBox) ]]--

function UI:EditBox(parent, width, onChange, numeric)
	local edit = CreateFrame('EditBox', nil, parent, 'BackdropTemplate')
	edit:SetSize(width or 120, 20)
	self:SetBox(edit)
	edit:SetAutoFocus(false)
	edit:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
	edit:SetTextInsets(6, 6, 2, 2)
	edit:SetMaxLetters(255)
	if numeric then edit:SetNumeric(true) end
	edit:SetScript('OnEscapePressed', edit.ClearFocus)
	edit:SetScript('OnEnterPressed', edit.ClearFocus)
	edit:SetScript('OnEditFocusGained', function(e)
		e:SetBackdropBorderColor(0.9, 0.72, 0.15, 0.9)
		e:HighlightText()
	end)
	edit:SetScript('OnEditFocusLost', function(e)
		local c = UI.COLORS.boxBorder
		e:SetBackdropBorderColor(c[1], c[2], c[3], c[4])
		e:HighlightText(0, 0)
	end)
	if onChange then
		edit:SetScript('OnTextChanged', function(e, user)
			if user then onChange(e:GetText() or '') end
		end)
	end
	return edit
end

-- Ui.ScrollableTextWindow / ScrollableEditBox: multi-line edit box in a scroll frame
function UI:MultiLineEdit(parent, width, height, onChange)
	local box = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	box:SetSize(width, height)
	self:SetBox(box)

	local scroll = CreateFrame('ScrollFrame', nil, box)
	scroll:SetPoint('TOPLEFT', 6, -6)
	scroll:SetPoint('BOTTOMRIGHT', -14, 6)
	scroll:EnableMouseWheel(true)

	local edit = CreateFrame('EditBox', nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(0)
	edit:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
	edit:SetWidth(width - 22)
	edit:SetHeight(height - 12)
	edit:SetTextInsets(0, 0, 0, 0)
	edit:SetScript('OnEscapePressed', edit.ClearFocus)
	edit:SetScript('OnCursorChanged', function(e, x, y, w, h)
		if ScrollingEdit_OnCursorChanged then ScrollingEdit_OnCursorChanged(e, x, y, w, h) end
	end)
	edit:SetScript('OnUpdate', function(e, elapsed)
		if ScrollingEdit_OnUpdate then ScrollingEdit_OnUpdate(e, elapsed, scroll) end
	end)
	edit:SetScript('OnTextChanged', function(e, user)
		if ScrollingEdit_OnTextChanged then ScrollingEdit_OnTextChanged(e, scroll) end
		if user and onChange then onChange(e:GetText() or '') end
	end)
	edit:SetScript('OnEditFocusGained', function() box:SetBackdropBorderColor(0.9, 0.72, 0.15, 0.9) end)
	edit:SetScript('OnEditFocusLost', function()
		local c = UI.COLORS.boxBorder
		box:SetBackdropBorderColor(c[1], c[2], c[3], c[4])
	end)
	scroll:SetScrollChild(edit)
	scroll:SetScript('OnMouseWheel', function(s, delta)
		local range = s:GetVerticalScrollRange() or 0
		s:SetVerticalScroll(max(0, min(range, (s:GetVerticalScroll() or 0) - delta * 28)))
	end)

	-- clicking anywhere in the box focuses the text
	box:EnableMouse(true)
	box:SetScript('OnMouseDown', function() edit:SetFocus() end)

	box.scroll, box.edit = scroll, edit
	box.SetText = function(b, text) b.edit:SetText(text or ''); b.scroll:SetVerticalScroll(0) end
	box.GetText = function(b) return b.edit:GetText() or '' end
	return box
end


--[[ Sliders ]]--

local function Round(value, step)
	step = step or 1
	return floor(value / step + 0.5) * step
end

function UI:Slider(parent, label, minValue, maxValue, step, get, set, format, title, tip)
	local holder = CreateFrame('Frame', nil, parent)
	holder:SetSize(220, 34)

	holder.label = self:Text(holder, label, 'GameFontHighlightSmall')
	holder.label:SetPoint('TOPLEFT', 2, 0)
	holder.value = self:Text(holder, '', 'GameFontNormalSmall', 'RIGHT')
	holder.value:SetPoint('TOPRIGHT', -2, 0)

	local slider = CreateFrame('Slider', nil, holder, 'BackdropTemplate')
	slider:SetOrientation('HORIZONTAL')
	slider:SetPoint('BOTTOMLEFT', 18, 2)
	slider:SetPoint('BOTTOMRIGHT', -18, 2)
	slider:SetHeight(12)
	self:SetBox(slider, { bgFile = WHITE, edgeFile = EDGE, edgeSize = 8, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
	slider:SetThumbTexture(WHITE)
	local thumb = slider:GetThumbTexture()
	thumb:SetSize(8, 12)
	local yc = ns.COLOR.YELLOW
	thumb:SetVertexColor(yc[1], yc[2], yc[3], 0.9)
	slider:SetMinMaxValues(minValue, maxValue)
	slider:SetValueStep(step or 1)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
	slider:EnableMouseWheel(true)

	local function Show(value)
		holder.value:SetText(format and format(value) or tostring(value))
	end

	slider:SetScript('OnValueChanged', function(s, value, user)
		value = Round(value, step)
		Show(value)
		if user and value ~= get() then set(value) end
	end)
	slider:SetScript('OnMouseWheel', function(s, delta)
		local value = max(minValue, min(maxValue, Round(get() + delta * (step or 1), step)))
		s:SetValue(value)
		if value ~= get() then set(value) end
		Show(value)
	end)

	local function Nudge(delta)
		local value = max(minValue, min(maxValue, Round(get() + delta * (step or 1), step)))
		slider:SetValue(value)
		Show(value)
		if value ~= get() then set(value) end
	end
	holder.minus = self:IconButton(holder, 'Down', function() Nudge(-1) end, nil, nil, 12)
	holder.minus:SetPoint('RIGHT', slider, 'LEFT', -3, 0)
	holder.plus = self:IconButton(holder, 'Up', function() Nudge(1) end, nil, nil, 12)
	holder.plus:SetPoint('LEFT', slider, 'RIGHT', 3, 0)

	holder.slider = slider
	holder.Refresh = function()
		local value = get()
		slider:SetValue(value)
		Show(value)
	end
	if title or tip then
		self:Tooltip(holder, title or label, tip)
		holder:EnableMouse(true)
	end
	holder:Refresh()
	return holder
end


--[[ Dropdowns (MenuUtil) ]]--

-- A labeled button showing the current choice; clicking opens a MenuUtil menu built by `build(root)`.
function UI:Dropdown(parent, label, width, getText, build, title, tip)
	local holder = CreateFrame('Frame', nil, parent)
	holder:SetSize(width or 220, label and 38 or 20)
	if label then
		holder.label = self:Text(holder, label, 'GameFontHighlightSmall')
		holder.label:SetPoint('TOPLEFT', 2, 0)
	end

	local button = CreateFrame('Button', nil, holder, 'BackdropTemplate')
	button:SetPoint('BOTTOMLEFT', 0, 0)
	button:SetPoint('BOTTOMRIGHT', 0, 0)
	button:SetHeight(20)
	self:SetBox(button)
	button.text = self:Text(button, '', 'GameFontHighlightSmall')
	button.text:SetPoint('LEFT', 6, 0)
	button.text:SetPoint('RIGHT', -18, 0)
	button.text:SetWordWrap(false)
	local arrow = button:CreateTexture(nil, 'OVERLAY')
	arrow:SetSize(10, 10)
	arrow:SetPoint('RIGHT', -5, 0)
	arrow:SetTexture(UI.Icon('Down'))
	local yc = ns.COLOR.YELLOW
	arrow:SetVertexColor(yc[1], yc[2], yc[3])
	button:SetScript('OnEnter', function(b) b:SetBackdropBorderColor(0.9, 0.72, 0.15, 0.9) end)
	button:SetScript('OnLeave', function(b)
		local c = UI.COLORS.boxBorder
		b:SetBackdropBorderColor(c[1], c[2], c[3], c[4])
	end)
	button:SetScript('OnClick', function(b)
		MenuUtil.CreateContextMenu(b, function(_, root)
			root:SetTag('BAGNON_BAGSHUI_DROPDOWN')
			build(root, holder)
		end)
	end)
	button:SetScript('OnEnable', function(b) b.text:SetTextColor(1, 1, 1) end)
	button:SetScript('OnDisable', function(b) b.text:SetTextColor(0.5, 0.5, 0.5) end)

	holder.button = button
	holder.Refresh = function()
		button.text:SetText(getText() or '')
	end
	holder.SetEnabled = function(h, enabled) h.button:SetEnabled(enabled) end
	if title or tip then
		self:Tooltip(button, title or label, tip)
	end
	holder:Refresh()
	return holder
end


--[[ Color swatches ]]--

function UI:Color(parent, label, get, set, hasOpacity, title, tip)
	local button = CreateFrame('Button', nil, parent, 'BackdropTemplate')
	button:SetSize(18, 18)
	button.bshFixedWidth = true
	self:SetBox(button, { bgFile = WHITE, edgeFile = EDGE, edgeSize = 8, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
	local swatch = button:CreateTexture(nil, 'OVERLAY')
	swatch:SetPoint('TOPLEFT', 3, -3)
	swatch:SetPoint('BOTTOMRIGHT', -3, 3)
	swatch:SetTexture(WHITE)
	button.swatch = swatch
	button.label = self:Text(button, label, 'GameFontHighlightSmall')
	button.label:SetPoint('LEFT', button, 'RIGHT', 6, 0)
	button:SetHitRectInsets(0, -min(140, (button.label:GetStringWidth() or 60) + 6), 0, 0)

	button.Refresh = function(b)
		local c = get()
		b.swatch:SetVertexColor(c[1], c[2], c[3], hasOpacity and (c[4] or 1) or 1)
	end
	button:SetScript('OnClick', function(b)
		if not ColorPickerFrame and C_AddOns and C_AddOns.LoadAddOn then
			C_AddOns.LoadAddOn('Blizzard_ColorPickerFrame')
		end
		if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then return end
		local c = get()
		local function Apply()
			local r, g, bl = ColorPickerFrame:GetColorRGB()
			local a = hasOpacity and ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha() or (c[4] or 1)
			set({ r, g, bl, a })
			b:Refresh()
		end
		ColorPickerFrame:SetupColorPickerAndShow({
			r = c[1], g = c[2], b = c[3], opacity = c[4] or 1, hasOpacity = hasOpacity,
			swatchFunc = Apply, opacityFunc = Apply,
			cancelFunc = function(previous)
				if previous then
					set({ previous.r, previous.g, previous.b, previous.a or c[4] or 1 })
					b:Refresh()
				end
			end,
		})
	end)
	if title or tip then
		self:Tooltip(button, title or label, tip)
	end
	button:Refresh()
	return button
end


--[[ Scroll area (vertical) ]]--

local function ScrollBar(parent, onScroll)
	local bar = CreateFrame('Slider', nil, parent, 'BackdropTemplate')
	bar:SetOrientation('VERTICAL')
	bar:SetWidth(8)
	bar:SetBackdrop({ bgFile = WHITE })
	bar:SetBackdropColor(0.1, 0.1, 0.1, 0.25)  -- BsSkin.scrollBarBackgroundColor
	bar:SetThumbTexture(WHITE)
	local thumb = bar:GetThumbTexture()
	thumb:SetSize(8, 24)
	thumb:SetVertexColor(0.6, 0.6, 0.6, 0.6)
	bar:SetMinMaxValues(0, 0)
	bar:SetValueStep(1)
	if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end
	bar:SetScript('OnValueChanged', function(_, value, user)
		if user then onScroll(floor(value + 0.5)) end
	end)
	return bar
end

function UI:ScrollArea(parent, width, height)
	local scroll = CreateFrame('ScrollFrame', nil, parent)
	scroll:SetSize(width, height)
	local child = CreateFrame('Frame', nil, scroll)
	child:SetSize(width - 12, 10)
	scroll:SetScrollChild(child)
	scroll.child = child

	local bar = ScrollBar(scroll, function(value) scroll:SetVerticalScroll(value) end)
	bar:SetPoint('TOPRIGHT', scroll, 'TOPRIGHT', 0, 0)
	bar:SetPoint('BOTTOMRIGHT', scroll, 'BOTTOMRIGHT', 0, 0)
	scroll.bar = bar

	scroll.Update = function(s)
		local range = max(0, (s.child:GetHeight() or 0) - (s:GetHeight() or 0))
		s.bar:SetMinMaxValues(0, range)
		s.bar:SetShown(range > 0)
		if (s:GetVerticalScroll() or 0) > range then s:SetVerticalScroll(range) end
		s.bar:SetValue(s:GetVerticalScroll() or 0)
	end
	scroll:EnableMouseWheel(true)
	scroll:SetScript('OnMouseWheel', function(s, delta)
		local range = max(0, (s.child:GetHeight() or 0) - (s:GetHeight() or 0))
		local value = max(0, min(range, (s:GetVerticalScroll() or 0) - delta * 40))
		s:SetVerticalScroll(value)
		s.bar:SetValue(value)
	end)
	return scroll
end


--[[ Scrollable list (Ui.ScrollableList) ]]--
-- Entries: { id, cols = { text, ... }, icon?, header?, color?, tooltip = function(tip)?, data? }

local function Row_OnEnter(row)
	row.hover:Show()
	local list, entry = row.list, row.entry
	if entry and list.opts.onEnter then
		list.opts.onEnter(row, entry)
	elseif entry and entry.tooltip then
		GameTooltip:SetOwner(row, 'ANCHOR_RIGHT')
		entry.tooltip(GameTooltip, entry)
		GameTooltip:Show()
	end
end

local function Row_OnLeave(row)
	row.hover:Hide()
	GameTooltip:Hide()
	if row.list.opts.onLeave then row.list.opts.onLeave(row, row.entry) end
end

local function Row_OnClick(row, mouse)
	local list, entry = row.list, row.entry
	if not entry or entry.header then return end
	if list.opts.onClick and list.opts.onClick(row, entry, mouse) then return end
	list:Select(entry.id)
	if mouse == 'RightButton' and list.opts.onRightClick then
		list.opts.onRightClick(row, entry)
	end
end

local function Row_OnDoubleClick(row)
	local list, entry = row.list, row.entry
	if entry and not entry.header and list.opts.onDoubleClick then
		list.opts.onDoubleClick(entry)
	end
end

function UI:List(parent, width, height, opts)
	opts = opts or {}
	local list = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	list:SetSize(width, height)
	self:SetBox(list)
	list.opts = opts
	list.entries = {}
	list.offset = 0
	list.rows = {}
	list.columns = opts.columns or { { width = 1 } }

	local rowHeight = opts.rowHeight or 18
	local top = 4
	local innerWidth = width - 8 - 10

	-- column headers (clickable to sort, ObjectManager managerColumns)
	if opts.headers then
		local x = 4
		list.headers = {}
		for i, column in ipairs(list.columns) do
			local w = floor(innerWidth * column.width)
			local header = CreateFrame('Button', nil, list)
			header:SetSize(w, 16)
			header:SetPoint('TOPLEFT', x, -top)
			header.text = self:Text(header, column.title or '', 'GameFontNormalSmall', column.justify)
			header.text:SetPoint('LEFT', 3, 0)
			header.text:SetPoint('RIGHT', -3, 0)
			header:SetScript('OnClick', function()
				if column.sortable == false then return end
				if list.sortColumn == i then
					list.sortDesc = not list.sortDesc
				else
					list.sortColumn, list.sortDesc = i, column.defaultDesc or false
				end
				if opts.onSort then opts.onSort(i, list.sortDesc) end
				list:SortEntries()
				list:Refresh()
			end)
			list.headers[i] = header
			x = x + w
		end
		top = top + 18
		local line = list:CreateTexture(nil, 'ARTWORK')
		line:SetTexture(WHITE)
		line:SetVertexColor(0.5, 0.5, 0.5, 0.4)
		line:SetHeight(1)
		line:SetPoint('TOPLEFT', 4, -top + 1)
		line:SetPoint('TOPRIGHT', -4, -top + 1)
	end

	local numRows = max(1, floor((height - top - 4) / rowHeight))
	list.numRows = numRows

	for i = 1, numRows do
		local row = CreateFrame('Button', nil, list)
		row:SetSize(innerWidth, rowHeight)
		row:SetPoint('TOPLEFT', 4, -top - (i - 1) * rowHeight)
		row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
		row.list = list

		row.hover = row:CreateTexture(nil, 'BACKGROUND')
		row.hover:SetAllPoints()
		row.hover:SetTexture(WHITE)
		local h = UI.COLORS.hover
		row.hover:SetVertexColor(h[1], h[2], h[3], h[4])
		row.hover:Hide()
		row.selected = row:CreateTexture(nil, 'BACKGROUND', nil, 1)
		row.selected:SetAllPoints()
		row.selected:SetTexture(WHITE)
		local s = UI.COLORS.selected
		row.selected:SetVertexColor(s[1], s[2], s[3], s[4])
		row.selected:Hide()

		if opts.icons then
			row.icon = row:CreateTexture(nil, 'ARTWORK')
			row.icon:SetSize(rowHeight - 2, rowHeight - 2)
			row.icon:SetPoint('LEFT', 2, 0)
		end

		row.cols = {}
		local x = opts.icons and rowHeight + 2 or 0
		for c, column in ipairs(list.columns) do
			local w = floor(innerWidth * column.width) - ((c == 1 and opts.icons) and (rowHeight + 2) or 0)
			local fs = self:Text(row, '', c == 1 and 'GameFontHighlightSmall' or 'GameFontHighlightSmall', column.justify)
			fs:SetPoint('LEFT', x + 3, 0)
			fs:SetWidth(max(10, w - 6))
			fs:SetWordWrap(false)
			row.cols[c] = fs
			x = x + w
		end

		row:SetScript('OnEnter', Row_OnEnter)
		row:SetScript('OnLeave', Row_OnLeave)
		row:SetScript('OnClick', Row_OnClick)
		row:SetScript('OnDoubleClick', Row_OnDoubleClick)
		if opts.rowInit then opts.rowInit(row) end
		list.rows[i] = row
	end

	list.bar = ScrollBar(list, function(value)
		list.offset = value
		list:Refresh()
	end)
	list.bar:SetPoint('TOPRIGHT', -3, -top)
	list.bar:SetPoint('BOTTOMRIGHT', -3, 4)

	list:EnableMouseWheel(true)
	list:SetScript('OnMouseWheel', function(l, delta)
		l:Scroll(l.offset - delta * 3)
	end)

	function list:Scroll(offset)
		local maxOffset = max(0, #self.entries - self.numRows)
		self.offset = max(0, min(maxOffset, offset))
		self:Refresh()
	end

	function list:SortEntries()
		local column = self.sortColumn and self.columns[self.sortColumn]
		if not column then return end
		local key, desc = column.sortKey or self.sortColumn, self.sortDesc
		local function Value(e)
			local v = e.sort and e.sort[key]
			if v == nil then v = e.cols and e.cols[self.sortColumn] end
			if type(v) == 'string' then v = strlower(v) end
			return v
		end
		sort(self.entries, function(a, b)
			local va, vb = Value(a), Value(b)
			if va == vb then
				return strlower(tostring(a.cols and a.cols[1] or '')) < strlower(tostring(b.cols and b.cols[1] or ''))
			end
			if type(va) ~= type(vb) then va, vb = tostring(va), tostring(vb) end
			if desc then return va > vb end
			return va < vb
		end)
	end

	function list:SetEntries(entries, keepSort)
		self.entries = entries or {}
		if keepSort ~= false then self:SortEntries() end
		if self.selectedId ~= nil and not self:Find(self.selectedId) then
			self.selectedId = nil
		end
		self:Scroll(self.offset)
	end

	function list:Find(id)
		for i, entry in ipairs(self.entries) do
			if entry.id == id and not entry.header then return entry, i end
		end
	end

	function list:Select(id, silent)
		self.selectedId = id
		self:Refresh()
		if not silent and self.opts.onSelect then
			self.opts.onSelect(id and self:Find(id))
		end
	end

	function list:Selected()
		return self.selectedId ~= nil and self:Find(self.selectedId) or nil
	end

	function list:ScrollTo(id)
		local _, index = self:Find(id)
		if index and (index <= self.offset or index > self.offset + self.numRows) then
			self:Scroll(index - floor(self.numRows / 2))
		end
	end

	function list:Refresh()
		local maxOffset = max(0, #self.entries - self.numRows)
		self.bar:SetMinMaxValues(0, maxOffset)
		self.bar:SetValue(self.offset)
		self.bar:SetShown(maxOffset > 0)
		for i, row in ipairs(self.rows) do
			local entry = self.entries[self.offset + i]
			row.entry = entry
			if entry then
				for c, fs in ipairs(row.cols) do
					local text = entry.cols and entry.cols[c]
					fs:SetText(text ~= nil and tostring(text) or '')
					if entry.header then
						fs:SetTextColor(1, 0.82, 0)
					elseif entry.color then
						fs:SetTextColor(entry.color[1], entry.color[2], entry.color[3])
					else
						fs:SetTextColor(1, 1, 1)
					end
				end
				if row.icon then
					row.icon:SetTexture(entry.icon)
					row.icon:SetShown(entry.icon and true or false)
				end
				row.selected:SetShown(not entry.header and entry.id ~= nil and entry.id == self.selectedId)
				if self.opts.rowUpdate then self.opts.rowUpdate(row, entry) end
				row:Show()
			else
				row:Hide()
			end
		end
	end

	return list
end


--[[ Object manager (Bagshui ObjectManager: list + toolbar) ]]--
-- cfg: key, title, width, height, columns, entries() -> list entries, buttons = { { icon, title, tip, onClick(entry), enabled(entry) } }

function UI:Manager(cfg)
	local window = self:Window(cfg.key, cfg.title, cfg.width or 460, cfg.height or 520)
	local content = window.content
	window.cfg = cfg

	-- toolbar
	local toolbar = CreateFrame('Frame', nil, content)
	toolbar:SetPoint('TOPLEFT', 0, 0)
	toolbar:SetPoint('TOPRIGHT', 0, 0)
	toolbar:SetHeight(20)
	window.toolbar = toolbar
	window.buttons = {}
	local anchor
	for i, info in ipairs(cfg.buttons or {}) do
		local button = self:IconButton(toolbar, info.icon, function(b, mouse)
			info.onClick(window.list:Selected(), b, mouse)
		end, info.title, info.tip)
		if anchor then
			button:SetPoint('LEFT', anchor, 'RIGHT', info.gap and UI.GROUP_SPACING or UI.SPACING, 0)
		else
			button:SetPoint('LEFT', toolbar, 'LEFT', 2, 0)
		end
		button.info = info
		anchor = button
		window.buttons[i] = button
	end

	local footerHeight = cfg.footerHeight or 0
	local listHeight = (cfg.height or 520) - UI.PADDING * 2 - UI.TITLE_HEIGHT - 26 - footerHeight
	window.list = self:List(content, (cfg.width or 460) - UI.PADDING * 2, listHeight, {
		columns = cfg.columns, headers = true, icons = cfg.icons, rowHeight = cfg.rowHeight,
		onSelect = function() window:UpdateButtons() if cfg.onSelect then cfg.onSelect(window.list:Selected()) end end,
		onDoubleClick = cfg.onDoubleClick,
		onClick = cfg.onClick,
	})
	window.list:SetPoint('TOPLEFT', toolbar, 'BOTTOMLEFT', 0, -6)
	window.list.sortColumn = cfg.sortColumn or 1

	if footerHeight > 0 then
		local footer = CreateFrame('Frame', nil, content)
		footer:SetPoint('TOPLEFT', window.list, 'BOTTOMLEFT', 0, -4)
		footer:SetPoint('BOTTOMRIGHT', 0, 0)
		window.footer = footer
	end

	function window:UpdateButtons()
		local selected = self.list:Selected()
		for _, button in ipairs(self.buttons) do
			local enabled = true
			if button.info.enabled then
				enabled = button.info.enabled(selected) and true or false
			end
			button:SetEnabled(enabled)
		end
	end

	function window:Update(selectId)
		self.list:SetEntries(cfg.entries())
		if selectId ~= nil then
			self.list:Select(selectId, true)
			self.list:ScrollTo(selectId)
		end
		self:UpdateButtons()
		if cfg.onUpdate then cfg.onUpdate(self) end
	end

	window:HookScript('OnShow', function(w) w:Update() end)
	return window
end


--[[ Dialogs (Ui.Dialog) ]]--

function UI:Confirm(text, onAccept, acceptText)
	local Sushi = LibStub('Sushi-3.2', true)
	if not (Sushi and Sushi.Popup) then
		return ns:Print('cannot open a dialog (Sushi-3.2 missing).')
	end
	Sushi.Popup {
		id = 'BAGNON_BAGSHUI_CONFIRM', text = text, showAlert = true,
		button1 = acceptText or OKAY, button2 = CANCEL,
		whileDead = 1, hideOnEscape = 1, exclusive = false,
		OnAccept = function() onAccept() end,
	}
end

-- Multi-line text window for Share export/import (Share:Export / Share:Import dialogs)
function UI:TextWindow(key, title, prompt, text, readOnly, onAccept, acceptText)
	local window = self.windows[key]
	if not window then
		window = self:Window(key, title, 460, 360)
		window:SetFrameStrata('DIALOG')
		window.prompt = self:Text(window.content, '', 'GameFontHighlightSmall')
		window.prompt:SetPoint('TOPLEFT', 0, 0)
		window.prompt:SetPoint('TOPRIGHT', 0, 0)
		window.box = self:MultiLineEdit(window.content, 440, 250)
		window.box:SetPoint('TOPLEFT', 0, -18)
		window.accept = self:Button(window.content, OKAY, 100, function()
			if window.onAccept then
				local ok = window.onAccept(window.box:GetText())
				if ok ~= false then window:Hide() end
			else
				window:Hide()
			end
		end)
		window.accept:SetPoint('BOTTOMRIGHT', 0, 0)
		window.cancel = self:Button(window.content, CANCEL, 100, function() window:Hide() end)
		window.cancel:SetPoint('RIGHT', window.accept, 'LEFT', -UI.SPACING, 0)
		window.box.edit:SetScript('OnTextChanged', function(e, user)
			if ScrollingEdit_OnTextChanged then ScrollingEdit_OnTextChanged(e, window.box.scroll) end
			if window.readOnly and user then
				e:SetText(window.text or '')
				e:HighlightText()
			end
		end)
	end
	window.title:SetText(title)
	window.prompt:SetText(prompt or '')
	window.text, window.readOnly, window.onAccept = text or '', readOnly, onAccept
	window.box:SetText(text or '')
	window.accept.label:SetText(acceptText or (readOnly and CLOSE or OKAY))
	window.cancel:SetShown(not readOnly)
	window:Show()
	window:Raise()
	window.box.edit:SetFocus()
	if readOnly then window.box.edit:HighlightText() end
	return window
end


--[[ Layout helper: stack widgets in a column ]]--

function UI:Stack(parent, x, y, width)
	local stack = { parent = parent, x = x or 0, y = y or 0, width = width or 220 }
	function stack:Add(widget, height, indent, gap)
		widget:ClearAllPoints()
		widget:SetPoint('TOPLEFT', self.parent, 'TOPLEFT', self.x + (indent or 0), -self.y)
		if widget.SetWidth and not widget.bshFixedWidth then
			widget:SetWidth(self.width - (indent or 0))
		end
		self.y = self.y + (height or widget:GetHeight() or 20) + (gap or 6)
		return widget
	end
	function stack:Space(h)
		self.y = self.y + (h or 8)
	end
	return stack
end
