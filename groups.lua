--[[
	Bagnon_Bagshui: group widgets
	Port of Bagshui Components/Inventory.Ui.Group.lua: group frames (tooltip-edged boxes with a label),
	their colors (SetGroupColors) and the Edit Mode "+" group move targets.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local YELLOW = { 0.9, 0.72, 0.15 }
local CURVED = {
	bgFile = 'Interface\\Buttons\\WHITE8X8', tile = true, tileSize = 8,
	edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border', edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
local SOLID = {
	bgFile = 'Interface\\Buttons\\WHITE8X8', tile = true, tileSize = 8,
	edgeFile = 'Interface\\Buttons\\WHITE8X8', edgeSize = 1,
	insets = { left = 0, right = 0, top = 0, bottom = 0 },
}
ns.BACKDROP_CURVED = CURVED


--[[ Colors (InventoryUi:SetGroupColors) ]]--

function ns:SetGroupColors(widget, mouseDown)
	local frame = widget.frame
	local state = self:State(frame)
	local s = self.db.settings

	local backdrop, backdropAlpha = self.COLOR.WHITE, 0.1
	local border, borderAlpha = self.COLOR.GRAY, 0.5
	local text, textAlpha = self.COLOR.WHITE, 0.5
	local onCursor, highlight = false, false
	local cursor = state.cursor

	if widget.isGroup then
		local group = widget.group
		backdrop = group and group.background or s.groupBackgroundDefault
		backdropAlpha = backdrop[4] or 1
		border = group and group.border or s.groupBorderDefault
		borderAlpha = border[4] or 1
		text = group and group.label or s.groupLabelDefault
		if not state.editMode then
			textAlpha = text[4] or 1
		end
		onCursor = cursor and cursor.type == 'group' and cursor.group == group
		highlight = state.highlightGroup == group
	end

	if (cursor and (not widget.isGroup or onCursor or (cursor.type == 'group' and widget.mouseIsOver))) or highlight then
		borderAlpha = (onCursor or highlight) and 0.8 or 0.6
		border = YELLOW
		textAlpha = 0.8
		text = YELLOW
	end

	if mouseDown then
		backdropAlpha = max(backdropAlpha, 0.3)
		borderAlpha = 1
		textAlpha = 1
	elseif widget.mouseIsOver then
		backdropAlpha = max(backdropAlpha, 0.2)
		borderAlpha = max(borderAlpha, 0.9)
		textAlpha = 0.9
	end

	if onCursor or highlight then
		backdrop = YELLOW
		backdropAlpha = 0.25
	end

	widget:SetBackdropColor(backdrop[1], backdrop[2], backdrop[3], backdropAlpha)
	widget:SetBackdropBorderColor(border[1], border[2], border[3], borderAlpha)
	if widget.text then
		widget.text:SetTextColor(text[1], text[2], text[3], textAlpha)
	end
end


--[[ Group frames ]]--

local function Group_OnEnter(widget)
	widget.mouseIsOver = true
	ns:SetGroupColors(widget)
	if ns.GroupTooltip then ns:GroupTooltip(widget) end
end

local function Group_OnLeave(widget)
	widget.mouseIsOver = false
	ns:SetGroupColors(widget)
	GameTooltip:Hide()
end

local function Group_OnClick(widget, mouse)
	if ns.GroupClicked then ns:GroupClicked(widget, mouse) end
end

local function Group_OnReceiveDrag(widget)
	if ns.GroupReceivedDrag then ns:GroupReceivedDrag(widget) end
end

function ns:AcquireGroupFrame(items, index)
	items.bshGroups = items.bshGroups or {}
	local widget = items.bshGroups[index]
	if not widget then
		widget = CreateFrame('Button', nil, items, 'BackdropTemplate')
		widget:SetBackdrop(CURVED)
		widget:SetHitRectInsets(2, 2, 2, 2)
		widget:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
		widget:RegisterForDrag('LeftButton')
		widget:SetScript('OnEnter', Group_OnEnter)
		widget:SetScript('OnLeave', Group_OnLeave)
		widget:SetScript('OnClick', Group_OnClick)
		widget:SetScript('OnReceiveDrag', Group_OnReceiveDrag)
		widget:SetScript('OnDragStart', function(w) Group_OnClick(w, 'LeftButton') end)
		widget:SetScript('OnMouseDown', function(w) ns:SetGroupColors(w, true) end)
		widget:SetScript('OnMouseUp', function(w) ns:SetGroupColors(w, false) end)

		local label = CreateFrame('Frame', nil, widget)
		local text = label:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
		text:SetPoint('LEFT', 1, 0)
		text:SetPoint('RIGHT', -1, 0)
		text:SetJustifyH('LEFT')
		text:SetJustifyV('TOP')
		text:SetWordWrap(false)
		text:SetShadowColor(0, 0, 0, 0.25)
		widget.label, widget.text = label, text
		widget.isGroup = true
		widget.frame = items.frame
		items.bshGroups[index] = widget
	end
	return widget
end

function ns:LabelHeight(items)
	local widget = self:AcquireGroupFrame(items, 1)
	widget.text:SetText('Mg')
	return max(10, ceil(widget.text:GetStringHeight() or 0)) + 1  -- BsSkin.groupLabelMinPadding
end


--[[ Group move targets ("+" handles between groups and rows in Edit Mode) ]]--

local function Target_OnEnter(widget)
	widget.mouseIsOver = true
	ns:SetGroupColors(widget)
	if not ns:State(widget.frame).cursor then
		GameTooltip_SetDefaultAnchor(GameTooltip, widget)
		GameTooltip:SetText(ns.L.NewGroup)
		GameTooltip:Show()
	end
end

local function Target_OnLeave(widget)
	widget.mouseIsOver = false
	ns:SetGroupColors(widget)
	GameTooltip:Hide()
end

function ns:AcquireMoveTarget(items, index)
	items.bshTargets = items.bshTargets or {}
	local widget = items.bshTargets[index]
	if not widget then
		widget = CreateFrame('Button', nil, items, 'BackdropTemplate')
		widget:SetBackdrop(SOLID)
		widget:SetHitRectInsets(-4, -4, -4, -4)
		widget:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
		local text = widget:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
		text:SetPoint('CENTER', 0, -1)
		text:SetFont(text:GetFont(), 13, 'THICKOUTLINE, MONOCHROME')
		text:SetShadowOffset(0, 0)
		text:SetText('+')
		widget.plus = text
		widget.frame = items.frame
		widget:SetScript('OnEnter', Target_OnEnter)
		widget:SetScript('OnLeave', Target_OnLeave)
		widget:SetScript('OnClick', function(w, mouse) if ns.TargetClicked then ns:TargetClicked(w, mouse) end end)
		widget:SetScript('OnReceiveDrag', function(w) if ns.TargetClicked then ns:TargetClicked(w, 'LeftButton') end end)
		widget:SetScript('OnMouseDown', function(w) ns:SetGroupColors(w, true) end)
		widget:SetScript('OnMouseUp', function(w) ns:SetGroupColors(w, false) end)
		items.bshTargets[index] = widget
	end
	return widget
end

function ns:HideGroupWidgets(items, fromGroup, fromTarget)
	for i = fromGroup or 1, #(items.bshGroups or {}) do
		items.bshGroups[i]:Hide()
	end
	for i = fromTarget or 1, #(items.bshTargets or {}) do
		items.bshTargets[i]:Hide()
	end
end
