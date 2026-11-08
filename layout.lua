--[[
	Bagnon_Bagshui: group packing
	Port of Bagshui Inventory:CategorizeItems(), Inventory:UpdateWindow() and Inventory:AssignItemsToSlots()
	(Components/Inventory.Layout.lua), run on Bagnon's own item buttons.

	- Rows come from the structure, top to bottom; each row is right-aligned.
	- Every group starts as wide as its item count; while the row is wider than windowMaxColumns the
	  row grows one item taller and groups shrink by one column until everything fits.
	- All groups in a row share the row's height.
	- Items are placed from the bottom-right corner, right to left and then upwards, in reverse sort order.
	- Empty slots of the same bag type collapse into one slot with a count (stackEmptySlots), except in Edit Mode.

	Bagnon's item buttons stay parented to Bagnon's bag proxies (Blizzard's container button code reads
	the bag ID from the parent); they are only anchored to our group frames.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local HEARTHSTONE = 6948
local SKIN = {
	itemSlotMarginFudge = 2,
	groupPaddingFudge = 2,
	groupMarginFudge = -4,
	groupLabelXOffset = 2,
	groupLabelYOffset = -2,
	groupLabelRelativeWidth = -4,
	groupLabelEditModeXOffset = 7,
	groupLabelEditModeYOffset = -5,
	moveTargetThin = 3,
	editModeGap = 7,
}
ns.SKIN = SKIN

local function BaseButtonSize(button)
	local w = button and button:GetWidth()
	return (w and w > 0) and w or 37
end


--[[ Categorize ]]--

local function Gather(self, items, frame)
	items:ForAll('Hide')
	wipe(items.buttons)

	local entries = {}
	for _, proxy in ipairs(items.bags) do
		local bag = proxy.id
		local numSlots = items:NumSlots(bag)
		if numSlots > 0 and items:IsShowingBag(bag) and (bag ~= KEYRING_CONTAINER or self.db.showKeyring) then
			local family = items:GetBagFamily(bag)
			local slots = items.byBag[bag]
			for slot = 1, numSlots do
				local info = items:GetItemInfo(bag, slot)
				if items:IsShowingItem(bag, slot, info, family) then
					local button = slots[slot] or items.Button(proxy, bag, slot)
					slots[slot] = button
					self:PrepareButton(button)

					local item = self:BuildItem(frame, bag, slot, info, family)
					item.info = info
					item.button = button
					tinsert(entries, item)
				end
			end
		end
	end
	return entries
end

local function GroupLookup(structure)
	local lookup = {}
	for _, row in ipairs(structure.layout) do
		for _, group in ipairs(row) do
			for _, id in ipairs(group.categories) do
				lookup[id] = group
			end
		end
	end
	return lookup
end

-- Collapse empty slots of the same bag type into the first one (Inventory:CountEmptySlots)
local function StackEmptySlots(list)
	local display, stacks = {}, {}
	for _, item in ipairs(list) do
		if item.emptySlot == 1 then
			local stack = stacks[item.bagType]
			if stack then
				stack.stackCount = stack.stackCount + 1
			else
				item.stackCount = 1
				stacks[item.bagType] = item
				tinsert(display, item)
			end
		else
			tinsert(display, item)
		end
	end
	return display
end


--[[ Layout ]]--

-- Group widths (in items) for one row, shrunk until the row fits maxColumns (Inventory:UpdateWindow).
-- Returns widths, row height in items.
local function FitRow(counts, editMode, maxColumns)
	local n, widths = #counts, {}
	local rowWidth, rowHeight = 0, 1
	for i, count in ipairs(counts) do
		widths[i] = (count == 0 and editMode) and 1 or count
		rowWidth = rowWidth + widths[i]
	end

	while rowWidth > maxColumns do
		rowHeight = rowHeight + 1
		local unshrinkable
		repeat
			rowWidth, unshrinkable = 0, 0
			for i = 1, n do
				if widths[i] > 1 and counts[i] / (widths[i] - 1) <= rowHeight then
					widths[i] = widths[i] - 1
				else
					unshrinkable = unshrinkable + 1
				end
				rowWidth = rowWidth + widths[i]
			end
		until rowWidth <= maxColumns or unshrinkable >= n

		-- more groups than columns: nothing can shrink any further, so let the row overflow
		local canShrink = false
		for _, w in ipairs(widths) do
			if w > 1 then canShrink = true break end
		end
		if not canShrink then break end
	end
	return widths, rowHeight
end

-- Rows to draw. Normally one per structure row. With Compact Rows, a row is merged into the row
-- below it when the merged row is no taller than the taller of the two; the upper row's groups stay
-- at the right end. Edit Mode always shows the real structure so move targets match it.
local function DisplayRows(layout, byGroup, showHidden, editMode, compact, maxColumns, state)
	local display = {}
	for rowNum, row in ipairs(layout) do
		local entries, counts, total = {}, {}, 0
		for column, group in ipairs(row) do
			if group.hide then state.hasHiddenGroups = true end
			local count = (group.hide and not showHidden) and 0 or #(byGroup[group] or {})
			if count > 0 or editMode then
				tinsert(entries, { group = group, row = rowNum, column = column })
				tinsert(counts, count)
				total = total + count
			end
		end

		if total > 0 or editMode then
			local _, height = FitRow(counts, editMode, maxColumns)
			local last = display[#display]
			local merged = false
			if compact and last then
				local mergedCounts, mergedEntries = {}, {}
				for i, count in ipairs(counts) do
					tinsert(mergedCounts, count)
					tinsert(mergedEntries, entries[i])
				end
				for i, count in ipairs(last.counts) do
					tinsert(mergedCounts, count)
					tinsert(mergedEntries, last.entries[i])
				end
				local _, mergedHeight = FitRow(mergedCounts, false, maxColumns)
				if mergedHeight <= max(height, last.height) then
					last.entries, last.counts, last.height = mergedEntries, mergedCounts, mergedHeight
					merged = true
				end
			end
			if not merged then
				tinsert(display, { rowNum = rowNum, entries = entries, counts = counts, height = height })
			end
		end
	end
	return display
end

function ns:LayoutItems(items)
	local frame = items.frame
	if not self:IsActive(frame) then return end

	local state = self:State(frame)
	local s = self:FrameSettings(frame.id)
	local structure = self:GetStructure(frame.id)
	self:ValidateStructure(structure)

	local editMode = state.editMode
	local showHidden = state.showHidden or editMode
	local active, activeSet = self:ActiveCategories(structure)
	local groupOf = GroupLookup(structure)

	-- 1. gather and categorize
	local entries = Gather(self, items, frame)
	self:UpdateStock(frame, entries)

	local hearth
	local byGroup = {}
	state.hasHiddenGroups, state.hasHiddenItems = false, false
	state.partialStacks = {}

	for _, item in ipairs(entries) do
		item.categoryId = self:Categorize(item, active, activeSet)
		item.uncategorized = item.categoryId == 'Uncategorized' and 1 or 0

		if item.emptySlot ~= 1 and item.count < (item.maxStackCount or 1) then
			state.partialStacks[item.id] = (state.partialStacks[item.id] or 0) + 1
		end

		local hidden = item.emptySlot ~= 1 and self.db.hiddenItems[item.id]
		if hidden then state.hasHiddenItems = true end

		if not hearth and item.id == HEARTHSTONE and frame.id == 'inventory' and s.hearthInFooter and not item.cached then
			hearth = item
		elseif not hidden or showHidden then
			local group = groupOf[item.categoryId] or groupOf.Uncategorized
			if group then
				byGroup[group] = byGroup[group] or {}
				tinsert(byGroup[group], item)
			end
		end
	end

	-- 2. sort each group and stack empty slots
	local stackEmpty = s.stackEmptySlots and not editMode
	for group, list in pairs(byGroup) do
		self:SortGroup(list, group.sortOrder, s.defaultSortOrder)
		if stackEmpty then
			byGroup[group] = StackEmptySlots(list)
		end
	end

	-- 3. measurements (Bagshui settings + Bagshui skin fudge factors)
	local baseSize = BaseButtonSize(items.byBag[items.bags[1].id] and items.byBag[items.bags[1].id][1])
	local slotSize = s.itemSize
	local scale = slotSize / baseSize
	local margin = s.itemMargin + SKIN.itemSlotMarginFudge
	local padding = s.groupPadding + SKIN.groupPaddingFudge + (SKIN.itemSlotMarginFudge / 2) * scale
	local groupMargin = s.groupMargin + SKIN.groupMarginFudge
	local showLabels = (s.showGroupLabels and not s.hideGroupLabelsOverride) or editMode
	local labelHeight = self:LabelHeight(items)
	local maxColumns = frame.id == 'bank' and s.windowMaxColumnsBank or s.windowMaxColumns

	local xSpacing, ySpacing, edge
	if editMode then
		xSpacing, ySpacing, edge = SKIN.editModeGap, SKIN.editModeGap, SKIN.editModeGap
	else
		xSpacing = groupMargin
		ySpacing = showLabels and max(groupMargin, labelHeight) or groupMargin
		edge = 0
	end

	local groupIndex, targetIndex = 0, 0
	local y = editMode and edge or (showLabels and labelHeight or 0)
	local contentWidth = 0
	local layout = structure.layout
	local baseLevel = items:GetFrameLevel() + 1
	state.groupWidgets = {}

	local function AddTarget(insert, row, column, x0, y0, w, h)
		targetIndex = targetIndex + 1
		local target = self:AcquireMoveTarget(items, targetIndex)
		target.insert, target.row, target.column = insert, row, column
		target:ClearAllPoints()
		target:SetPoint('TOPRIGHT', items, 'TOPRIGHT', -x0, -y0)
		target:SetSize(w, h)
		target:SetFrameLevel(baseLevel)
		target.mouseIsOver = false
		self:SetGroupColors(target)
		target:Show()
	end

	local display = DisplayRows(layout, byGroup, showHidden, editMode, s.compactRows and not editMode, maxColumns, state)

	for _, line in ipairs(display) do
		local rowNum, entries = line.rowNum, line.entries
		local widths, rowHeight = FitRow(line.counts, editMode, maxColumns)

		do
			local height = rowHeight * (slotSize + margin) + margin + padding * 2
			if editMode then
				height = height + labelHeight
				-- between-row target above this row
				AddTarget('row', rowNum, 1, edge, y - SKIN.editModeGap / 2 - SKIN.moveTargetThin / 2, slotSize + margin * 2 + padding * 2, SKIN.moveTargetThin)
			end

			local x = edge
			if editMode then
				AddTarget('column', rowNum, #layout[rowNum] + 1, x - SKIN.editModeGap / 2 - SKIN.moveTargetThin / 2, y, SKIN.moveTargetThin, height)
			end

			for index = #entries, 1, -1 do
				local entry = entries[index]
				local group, column = entry.group, entry.column
				if widths[index] > 0 then
					local width = widths[index] * (slotSize + margin) + margin + padding * 2
					groupIndex = groupIndex + 1
					local widget = self:AcquireGroupFrame(items, groupIndex)
					widget.group, widget.row, widget.column = group, entry.row, column
					widget:ClearAllPoints()
					widget:SetPoint('TOPRIGHT', items, 'TOPRIGHT', -x, -y)
					widget:SetSize(width, height)
					widget:SetFrameLevel(baseLevel)
					widget:SetAlpha(group.hide and 0.6 or 1)
					widget:EnableMouse(editMode and true or false)
					widget.mouseIsOver = false
					tinsert(state.groupWidgets, widget)

					-- label (outside above the box normally, inside in Edit Mode)
					widget.label:ClearAllPoints()
					if showLabels then
						widget.label:SetHeight(labelHeight)
						if editMode then
							widget.label:SetWidth(width - padding * 2 - margin)
							widget.label:SetPoint('TOPLEFT', widget, 'TOPLEFT', SKIN.groupLabelEditModeXOffset, SKIN.groupLabelEditModeYOffset)
						else
							widget.label:SetWidth(width + SKIN.groupLabelRelativeWidth)
							widget.label:SetPoint('BOTTOMLEFT', widget, 'TOPLEFT', SKIN.groupLabelXOffset, SKIN.groupLabelYOffset)
						end
						widget.text:SetText((group.name and group.name ~= '') and group.name or ' ')
						widget.label:Show()
					else
						widget.label:Hide()
					end
					self:SetGroupColors(widget)
					widget:Show()

					-- items: reverse order from the bottom-right corner (Inventory:AssignItemsToSlots)
					local list = (group.hide and not showHidden) and {} or (byGroup[group] or {})
					local perRow = widths[index]
					local placed = 0
					for position = #list, 1, -1 do
						local item = list[position]
						local button = item.button
						local col, line = placed % perRow, floor(placed / perRow)
						local ox = -(padding + margin) - col * (slotSize + margin)
						local oy = (padding + margin) + line * (slotSize + margin)

						button.bshActive = true
						button.bshFooter = nil
						button.bshItem = item
						button.bshGroupWidget = widget
						button.bshEmptyCount = item.emptySlot == 1 and item.stackCount or nil
						button:ClearAllPoints()
						button:SetScale(scale)
						button:SetPoint('BOTTOMRIGHT', widget, 'BOTTOMRIGHT', ox / scale, oy / scale)
						button:SetFrameLevel(baseLevel + 2)
						button:Show()
						button:Update(item.info)
						tinsert(items.buttons, button)
						placed = placed + 1
					end

					x = x + width + xSpacing
					if editMode then
						AddTarget('column', rowNum, column, x - SKIN.editModeGap / 2 - SKIN.moveTargetThin / 2, y, SKIN.moveTargetThin, height)
					end
				end
			end

			contentWidth = max(contentWidth, x - xSpacing + (editMode and edge or 0))
			y = y + height + ySpacing
		end
	end

	if editMode then
		AddTarget('row', #layout + 1, 1, edge, y - SKIN.editModeGap / 2 - SKIN.moveTargetThin / 2, slotSize + margin * 2 + padding * 2, SKIN.moveTargetThin)
		y = y + edge - ySpacing
	else
		y = y - ySpacing
	end

	self:HideGroupWidgets(items, groupIndex + 1, targetIndex + 1)

	-- 4. hearthstone goes into the footer (Bagshui's toolbar hearthstone button), using its real item button
	state.hearthButton = nil
	if hearth then
		local button = hearth.button
		button.bshActive = true
		button.bshFooter = true
		button.bshItem = hearth
		button.bshGroupWidget = nil
		button.bshEmptyCount = nil
		local holder = self:GetChrome(frame).hearth
		local s2 = holder:GetHeight() / BaseButtonSize(button)
		button:ClearAllPoints()
		button:SetScale(s2)
		button:SetPoint('CENTER', holder, 'CENTER', 0, 0)
		button:SetFrameLevel(holder:GetFrameLevel() + 2)
		button:Show()
		button:Update(hearth.info)
		tinsert(items.buttons, button)
		state.hearthButton = button
	end

	state.contentWidth = contentWidth
	state.contentHeight = max(y, 1)
	items:SetSize(max(contentWidth, 1), max(y, 1))

	if self.UpdateChrome then
		self:UpdateChrome(frame)
	end
end

-- In combat nothing moves; just refresh what is already shown.
function ns:CombatRefresh(items)
	for _, button in ipairs(items.buttons or {}) do
		if button:IsShown() then
			button:Update()
		end
	end
end

-- Hand the item group back to Bagnon's layout
function ns:ReleaseItems(items)
	for _, slots in pairs(items.byBag or {}) do
		for _, button in pairs(slots) do
			button:ClearAllPoints()
			self:ClearButton(button)
		end
	end
	self:HideGroupWidgets(items, 1, 1)
	items.bshLastLayout = nil
end


--[[ Hooks into Bagnon's item grid ]]--

function ns:InstallLayoutHooks()
	local ItemGroup = self.Bagnon.ItemGroup
	if not (ItemGroup and ItemGroup.Layout and ItemGroup.IsDynamic) then
		return self:Print('Bagnon internals changed; item layout is disabled.')
	end

	local Layout = ItemGroup.Layout
	ItemGroup.Layout = function(items, ...)
		if ns:IsActive(items.frame) then
			items.bshOwned = true
			return ns:RequestLayout(items)
		elseif items.bshOwned then
			if InCombatLockdown() then
				ns.combatQueue[items] = true
				return
			end
			items.bshOwned = nil
			ns:ReleaseItems(items)
		end
		return Layout(items, ...)
	end

	-- Our groups depend on contents, so any bag change means a new layout
	local IsDynamic = ItemGroup.IsDynamic
	ItemGroup.IsDynamic = function(items, ...)
		if ns:IsActive(items.frame) then
			return true
		end
		return IsDynamic(items, ...)
	end
end
