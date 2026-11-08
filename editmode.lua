--[[
	Bagnon_Bagshui: Edit Mode
	Port of Bagshui Components/Inventory.EditMode.lua.

	In Edit Mode every group is shown (empty ones too), empty slots are not stacked, labels move inside
	the boxes and "+" targets appear between groups and rows.
	- Click a group to pick it up, then click another group or a "+" to move it there.
	- Click a "+" with nothing picked up to create a new group there.
	- Right-click a group for its menu (rename, move, delete, categories, sort order, hide).
	- Click an item to pick it up, then click a group to choose one of its categories for that item.
	  Dropping a real item from the bags onto a group does the same. Right-click an item for its menu.
	- Right-click empty window space to drop whatever is picked up.

	Item buttons are Bagnon's secure-ish container buttons, so clicks on them are intercepted with an
	overlay button (like Bagnon's own lock mode Dummy) instead of touching their scripts.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local L = ns.L


--[[ Mode ]]--

function ns:SetEditMode(frame, enable)
	local state = self:State(frame)
	state.editMode = enable and true or false
	self:ClearEditCursor(frame)
	if self.catcher then self.catcher:Hide() end
	self:Refresh(false)
	frame:Layout()
end


--[[ Edit cursor (Inventory:ShowEditModeCursor / ClearEditModeCursor) ]]--

local function CursorTooltip(title, text)
	GameTooltip:SetOwner(UIParent, 'ANCHOR_CURSOR')
	GameTooltip:AddLine(title, 1, 1, 1)
	GameTooltip:AddLine(text, 0.8, 0.8, 0.8, true)
	GameTooltip:Show()
end

function ns:ClearEditCursor(frame)
	local state = self:State(frame)
	if state.cursor then
		state.cursor = nil
		GameTooltip:Hide()
		for _, widget in ipairs(state.groupWidgets or {}) do
			self:SetGroupColors(widget)
		end
	end
end

function ns:PickUpGroup(frame, group)
	local state = self:State(frame)
	state.cursor = { type = 'group', group = group }
	PlaySound(SOUNDKIT.IG_ABILITY_ICON_DROP or 838)
	CursorTooltip(L.Group .. ': ' .. ((group.name ~= '' and group.name) or L.UnnamedGroup), 'Select a new location.')
	for _, widget in ipairs(state.groupWidgets or {}) do
		self:SetGroupColors(widget)
	end
end

function ns:PickUpItem(frame, item)
	if not item or item.emptySlot == 1 then return end
	local state = self:State(frame)
	state.cursor = { type = 'item', item = item }
	PlaySound(SOUNDKIT.IG_ABILITY_ICON_DROP or 838)
	CursorTooltip(L.Item .. ': ' .. (item.name or ''), 'Select a new location.')
end


--[[ Structure edits ]]--

local function FindGroup(layout, group)
	for r, row in ipairs(layout) do
		for c, g in ipairs(row) do
			if g == group then return r, c end
		end
	end
end

-- Inventory:AssignGroupToLayout + RemoveGroupFromLayout
function ns:MoveGroup(frame, group, insert, row, column)
	local layout = self:GetStructure(frame.id).layout
	local r, c = FindGroup(layout, group)
	if not r then return end
	if insert == 'column' and r == row and (column == c or column == c + 1) then
		return
	end

	tremove(layout[r], c)
	if insert == 'column' and r == row and c < column then
		column = column - 1
	end
	if #layout[r] == 0 then
		tremove(layout, r)
		if row > r then row = row - 1 end
	end
	self:InsertGroup(layout, group, insert, row, column)
	self:Refresh(true)
end

function ns:InsertGroup(layout, group, insert, row, column)
	if insert == 'row' or not layout[row] then
		tinsert(layout, max(1, min(row, #layout + 1)), { group })
	else
		tinsert(layout[row], max(1, min(column, #layout[row] + 1)), group)
	end
end

function ns:NewGroup(frame, insert, row, column, afterNamed)
	local layout = self:GetStructure(frame.id).layout
	local group = { name = '', categories = {} }
	self:InsertGroup(layout, group, insert, row, column)
	self:Refresh(false)
	self:RenameGroup(frame, group, true, afterNamed)
end

function ns:RenameGroup(frame, group, isNew, afterNamed)
	self:PromptText(isNew and L.NewGroup or (L.Rename .. ' ' .. L.Group), group.name or '', function(name)
		group.name = name
		self:Refresh(false)
		if afterNamed then afterNamed(group) end
	end, function()
		if isNew then
			self:DeleteGroup(frame, group)
		end
	end)
end

function ns:DeleteGroup(frame, group)
	local layout = self:GetStructure(frame.id).layout
	local r, c = FindGroup(layout, group)
	if r then
		tremove(layout[r], c)
		if #layout[r] == 0 then tremove(layout, r) end
		self:Refresh(true)
	end
end

-- Inventory:ToggleCategoryGroupAssignment: a category lives in one group at a time
function ns:ToggleCategoryInGroup(frame, id, group)
	local layout = self:GetStructure(frame.id).layout
	local wasHere = tContains(group.categories, id)
	for _, row in ipairs(layout) do
		for _, g in ipairs(row) do
			for i = #g.categories, 1, -1 do
				if g.categories[i] == id then tremove(g.categories, i) end
			end
		end
	end
	if not wasHere then
		tinsert(group.categories, id)
	end
	self:Refresh(true)
end

-- Direct item assignment (Categories:AssignItemToCategory). nil removes it.
function ns:AssignItem(itemID, categoryId)
	local previous = self.db.assignments[itemID]
	local old = previous and self.db.customCategories[previous]
	if old and old.list then
		tDeleteItem(old.list, itemID)
	end
	self.db.assignments[itemID] = categoryId
	local custom = categoryId and self.db.customCategories[categoryId]
	if custom then
		custom.list = custom.list or {}
		if not tContains(custom.list, itemID) then tinsert(custom.list, itemID) end
	end
	self:Refresh(true)
end


--[[ Group / target clicks (Group_OnClick, GroupMoveTarget_OnClick) ]]--

local function CursorItemID()
	local kind, itemID = GetCursorInfo()
	if kind == 'item' then return tonumber(itemID) end
end

function ns:GroupClicked(widget, mouse)
	local frame = widget.frame
	local state = self:State(frame)
	if not state.editMode then return end

	if CursorItemID() then
		return self:GroupReceivedDrag(widget)
	end

	local cursor = state.cursor
	if mouse == 'RightButton' then
		if cursor then
			return self:ClearEditCursor(frame)
		end
		return self:OpenGroupMenu(frame, widget)
	end

	if cursor then
		self:ClearEditCursor(frame)
		if cursor.type == 'group' then
			self:MoveGroup(frame, cursor.group, 'column', widget.row, widget.column)
		elseif cursor.type == 'item' and widget.group ~= (cursor.item.button and cursor.item.button.bshGroupWidget and cursor.item.button.bshGroupWidget.group) then
			self:OpenItemMenu(frame, widget, cursor.item.id, cursor.item.name, nil, widget.group)
		end
		PlaySound(SOUNDKIT.IG_ABILITY_ICON_DROP or 838)
	else
		GameTooltip:Hide()
		self:PickUpGroup(frame, widget.group)
	end
end

function ns:GroupReceivedDrag(widget)
	local frame = widget.frame
	if not self:State(frame).editMode then return end
	local itemID = CursorItemID()
	if itemID then
		ClearCursor()
		local name = C_Item.GetItemInfo(itemID)
		self:OpenItemMenu(frame, widget, itemID, name, nil, widget.group)
	end
end

function ns:TargetClicked(target, mouse)
	local frame = target.frame
	local state = self:State(frame)
	local cursor = state.cursor
	if mouse == 'RightButton' then
		return self:ClearEditCursor(frame)
	end
	self:ClearEditCursor(frame)

	if cursor and cursor.type == 'group' then
		self:MoveGroup(frame, cursor.group, target.insert, target.row, target.column)
	elseif cursor and cursor.type == 'item' then
		local item = cursor.item
		self:NewGroup(frame, target.insert, target.row, target.column, function(group)
			local id = self:CreateCategory(group.name)
			tinsert(group.categories, id)
			self:AssignItem(item.id, id)
		end)
	else
		local itemID = CursorItemID()
		if itemID then
			ClearCursor()
			self:NewGroup(frame, target.insert, target.row, target.column, function(group)
				local id = self:CreateCategory(group.name)
				tinsert(group.categories, id)
				self:AssignItem(itemID, id)
			end)
		else
			self:NewGroup(frame, target.insert, target.row, target.column)
		end
	end
end

function ns:GroupTooltip(widget)
	local state = self:State(widget.frame)
	if not state.editMode or state.cursor then return end
	local group = widget.group
	GameTooltip:SetOwner(widget, 'ANCHOR_LEFT')
	GameTooltip:AddLine(L.Group .. ': ' .. HIGHLIGHT_FONT_COLOR_CODE .. ((group.name ~= '' and group.name) or L.UnnamedGroup) .. '|r')
	GameTooltip:AddLine(L.Categories .. ':')
	if #group.categories > 0 then
		for _, id in ipairs(group.categories) do
			GameTooltip:AddLine(GRAY_FONT_COLOR_CODE .. '• |r' .. HIGHLIGHT_FONT_COLOR_CODE .. self:CategoryName(id) .. '|r')
		end
	else
		GameTooltip:AddLine(GRAY_FONT_COLOR_CODE .. 'None assigned|r')
	end
	GameTooltip:AddLine(' ')
	GameTooltip:AddLine('|A:NPE_LeftClick:14:14|a Move Group', 0.6, 0.6, 0.6)
	GameTooltip:AddLine('|A:NPE_RightClick:14:14|a Group Menu', 0.6, 0.6, 0.6)
	GameTooltip:Show()
end


--[[ Item click overlay ]]--

local function Catcher()
	local catcher = ns.catcher
	if catcher then return catcher end

	catcher = CreateFrame('Button', nil, UIParent)
	catcher:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	catcher:RegisterForDrag('LeftButton')
	catcher:SetToplevel(true)
	catcher:Hide()

	catcher:SetScript('OnEnter', function(self)
		local button = self.button
		if not button then return end
		GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
		local item = button.bshItem
		if item and item.emptySlot ~= 1 then
			if not item.cached and GameTooltip.SetBagItem then
				GameTooltip:SetBagItem(item.bagNum, item.slotNum)
			elseif item.itemLink then
				GameTooltip:SetHyperlink(item.itemLink)
			end
			GameTooltip:AddLine(' ')
			GameTooltip:AddLine(L.Category .. ': ' .. LIGHTYELLOW_FONT_COLOR_CODE .. ns:CategoryName(item.categoryId) .. '|r')
			GameTooltip:AddLine('|A:NPE_LeftClick:14:14|a Move Item', 0.6, 0.6, 0.6)
			GameTooltip:AddLine('|A:NPE_RightClick:14:14|a Item Menu', 0.6, 0.6, 0.6)
			GameTooltip:Show()
		end
	end)
	catcher:SetScript('OnLeave', function(self)
		GameTooltip:Hide()
		self:Hide()
	end)
	catcher:SetScript('OnClick', function(self, mouse)
		local button = self.button
		if not button then return end
		local frame = button.frame
		local state = ns:State(frame)
		local item = button.bshItem

		if CursorItemID() or state.cursor then
			-- something is picked up: treat the click as a click on this item's group
			if button.bshGroupWidget then
				ns:GroupClicked(button.bshGroupWidget, mouse)
			end
		elseif mouse == 'RightButton' then
			if item and item.emptySlot ~= 1 then
				ns:OpenItemMenu(frame, self, item.id, item.name, item.categoryId)
			end
		else
			GameTooltip:Hide()
			ns:PickUpItem(frame, item)
		end
	end)
	catcher:SetScript('OnDragStart', function(self)
		local button = self.button
		if button and not ns:State(button.frame).cursor then
			ns:PickUpItem(button.frame, button.bshItem)
		end
	end)
	catcher:SetScript('OnReceiveDrag', function(self)
		local button = self.button
		if button and button.bshGroupWidget then
			ns:GroupReceivedDrag(button.bshGroupWidget)
		end
	end)

	ns.catcher = catcher
	return catcher
end

function ns:OnItemEnter(button)
	if InCombatLockdown() or not button.bshActive or button.bshFooter or not button.frame then return end
	if not self:IsActive(button.frame) or not self:State(button.frame).editMode then return end

	local catcher = Catcher()
	catcher.button = button
	catcher:SetParent(button.frame)
	catcher:ClearAllPoints()
	catcher:SetAllPoints(button)
	catcher:SetFrameLevel(button:GetFrameLevel() + 5)
	catcher:Show()
	catcher:GetScript('OnEnter')(catcher)
end
