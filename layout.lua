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
	- While the window is open nothing moves (FrozenLayout): bag changes redraw each recorded position with what its
	  bag slot now holds, and items arriving in a slot that had no position join a "New" strip under the groups.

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

-- Group widths (in items) for one row so the row fits maxColumns. Returns widths, row height in items.
-- Uses the fewest item lines that fit, then makes every group exactly as wide as it needs for that
-- many lines (ceil(count / lines)). Bagshui's Inventory:UpdateWindow shrinks one column at a time
-- instead, which leaves big groups wide with a short, ragged top line when a row wraps.
local function FitRow(counts, editMode, maxColumns)
	local function WidthsAt(lines)
		local widths, total = {}, 0
		for i, count in ipairs(counts) do
			local w = count == 0 and (editMode and 1 or 0) or math.ceil(count / lines)
			widths[i] = w
			total = total + w
		end
		return widths, total
	end

	local most = 1
	for _, count in ipairs(counts) do most = max(most, count) end
	for lines = 1, most do
		local widths, total = WidthsAt(lines)
		if total <= maxColumns then
			return widths, lines
		end
	end
	-- more groups than columns: every group is one column wide and the row overflows
	return (WidthsAt(most)), most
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

-- Anchor one item button at a position inside a group widget (offsets from its bottom-right corner).
local function PlaceButton(items, item, widget, ox, oy, scale, level)
	local button = item.button
	button.bshActive = true
	button.bshFooter = nil
	button.bshItem = item
	button.bshGroupWidget = widget
	button.bshEmptyCount = item.emptySlot == 1 and item.stackCount or nil
	button:ClearAllPoints()
	button:SetScale(scale)
	button:SetPoint('BOTTOMRIGHT', widget, 'BOTTOMRIGHT', ox / scale, oy / scale)
	button:SetFrameLevel(level)
	button:Show()
	button:Update(item.info)
	tinsert(items.buttons, button)
end

local function SlotKey(bag, slot)
	return bag .. ':' .. slot
end

-- What the frozen layout is valid for: the character, the view and the slots each bag has.
local function FreezeKey(self, items, frame, state)
	local owner = frame.GetOwner and frame:GetOwner()
	local parts = {
		owner and tostring(owner.name) or '', owner and tostring(owner.realm) or '',
		state.editMode and 'e' or '', state.showHidden and 'h' or '',
	}
	for _, proxy in ipairs(items.bags) do
		local bag = proxy.id
		local showing = items:IsShowingBag(bag) and (bag ~= KEYRING_CONTAINER or self.db.showKeyring)
		tinsert(parts, bag .. ':' .. (showing and items:NumSlots(bag) or 0))
	end
	return table.concat(parts, '|')
end

-- The open window's layout, kept: every bag slot stays where it was first drawn. The size lock (skin.lua,
-- frame.bshSizeLock) marks an open window with no layout-changing action since its last layout; every action that
-- drops it (closing, settings, edit mode, hidden toggles, filters, another character) gets a full layout instead.
function ns:FrozenLayout(items, frame, state, frozen)
	local entries = Gather(self, items, frame)
	self:UpdateStock(frame, entries)

	local structure = self:GetStructure(frame.id)
	local active, activeSet = self:ActiveCategories(structure)
	local groupOf = GroupLookup(structure)
	local s = self:FrameSettings(frame.id)
	local byKey = {}
	state.partialStacks = {}
	for _, item in ipairs(entries) do
		item.categoryId = self:Categorize(item, active, activeSet)
		item.uncategorized = item.categoryId == 'Uncategorized' and 1 or 0
		if item.emptySlot ~= 1 and item.count < (item.maxStackCount or 1) then
			state.partialStacks[item.id] = (state.partialStacks[item.id] or 0) + 1
		end
		byKey[SlotKey(item.bagNum, item.slotNum)] = item
	end

	local m = frozen.measure
	local level = m.baseLevel + 2
	local used = {}

	-- the hearthstone stays in the footer, wherever it moves
	local hearth
	if frame.id == 'inventory' and s.hearthInFooter then
		for _, item in ipairs(entries) do
			if item.id == HEARTHSTONE and not item.cached then
				hearth = item
				used[SlotKey(item.bagNum, item.slotNum)] = true
				break
			end
		end
	end

	-- 1. every recorded position shows what its bag slot holds now
	for _, pos in ipairs(frozen.positions) do
		local item = byKey[pos.key]
		if item and not used[pos.key] then
			used[pos.key] = true
			item.stackCount = nil
			PlaceButton(items, item, pos.widget, pos.ox, pos.oy, m.scale, level)
		end
	end

	-- 2. an empty-slot stack keeps its place, standing for the empty slots of its bag type with no place of their own
	for _, pos in ipairs(frozen.stacks) do
		local first, count = nil, 0
		for _, item in ipairs(entries) do
			local key = SlotKey(item.bagNum, item.slotNum)
			if item.emptySlot == 1 and item.bagType == pos.bagType and not used[key] then
				count = count + 1
				first = first or item
			end
		end
		if first then
			for _, item in ipairs(entries) do
				if item.emptySlot == 1 and item.bagType == pos.bagType then
					used[SlotKey(item.bagNum, item.slotNum)] = true
				end
			end
			first.stackCount = count
			PlaceButton(items, first, pos.widget, pos.ox, pos.oy, m.scale, level)
		end
	end

	-- 3. anything else is new: it joins the "New" strip, in the order it arrived
	frozen.newKeys = frozen.newKeys or {}
	local isNew = {}
	for _, key in ipairs(frozen.newKeys) do isNew[key] = true end
	-- an item the full layout would hide (a hidden item, or one in a hidden group) stays hidden
	local function Hidden(item)
		if state.showHidden then return false end
		local group = groupOf[item.categoryId] or groupOf.Uncategorized
		return self.db.hiddenItems[item.id] or (group and group.hide) or not group
	end
	for _, item in ipairs(entries) do
		local key = SlotKey(item.bagNum, item.slotNum)
		if not used[key] and item.emptySlot ~= 1 and not isNew[key] and not Hidden(item) then
			tinsert(frozen.newKeys, key)
			isNew[key] = true
		end
	end
	local fresh = {}
	for _, key in ipairs(frozen.newKeys) do
		local item = byKey[key]
		if item and not used[key] then
			used[key] = true
			tinsert(fresh, item)
		end
	end

	local height = frozen.contentHeight
	local width = frozen.contentWidth
	local strip = self:AcquireGroupFrame(items, frozen.groupCount + 1)
	if #fresh > 0 then
		local perRow = max(1, m.maxColumns)
		local lines = math.ceil(#fresh / perRow)
		local cols = min(#fresh, perRow)
		local w = cols * (m.slotSize + m.margin) + m.margin + m.padding * 2
		local h = lines * (m.slotSize + m.margin) + m.margin + m.padding * 2
		local top = height + m.ySpacing
		strip.group = frozen.newGroup
		strip.row, strip.column = nil, nil
		strip:ClearAllPoints()
		strip:SetPoint('TOPRIGHT', items, 'TOPRIGHT', 0, -top)
		strip:SetSize(w, h)
		strip:SetFrameLevel(m.baseLevel)
		strip:SetAlpha(1)
		strip:EnableMouse(false)
		strip.mouseIsOver = false
		strip.label:ClearAllPoints()
		if m.showLabels then
			strip.label:SetHeight(m.labelHeight)
			strip.label:SetWidth(w + SKIN.groupLabelRelativeWidth)
			strip.label:SetPoint('BOTTOMLEFT', strip, 'TOPLEFT', SKIN.groupLabelXOffset, SKIN.groupLabelYOffset)
			strip.text:SetText(frozen.newGroup.name)
			strip.label:Show()
		else
			strip.label:Hide()
		end
		self:SetGroupColors(strip)
		strip:Show()
		-- left to right, top to bottom, so a later arrival never pushes an earlier one along
		for index, item in ipairs(fresh) do
			local col, line = (index - 1) % perRow, floor((index - 1) / perRow)
			local ox = -(m.padding + m.margin) - (cols - 1 - col) * (m.slotSize + m.margin)
			local oy = (m.padding + m.margin) + (lines - 1 - line) * (m.slotSize + m.margin)
			item.stackCount = nil
			PlaceButton(items, item, strip, ox, oy, m.scale, level)
		end
		height = top + h
		width = max(width, w)
	else
		strip:Hide()
	end

	-- 4. hearthstone in the footer
	state.hearthButton = nil
	if hearth then
		local button = hearth.button
		button.bshActive = true
		button.bshFooter = true
		button.bshItem = hearth
		button.bshGroupWidget = nil
		button.bshEmptyCount = nil
		local holder = self:GetChrome(frame).hearth
		button:ClearAllPoints()
		button:SetScale(holder:GetHeight() / BaseButtonSize(button))
		button:SetPoint('CENTER', holder, 'CENTER', 0, 0)
		button:SetFrameLevel(holder:GetFrameLevel() + 2)
		button:Show()
		button:Update(hearth.info)
		tinsert(items.buttons, button)
		state.hearthButton = button
	end

	state.contentWidth = width
	state.contentHeight = max(height, 1)
	items:SetSize(max(width, 1), max(height, 1))
	if self.UpdateChrome then
		self:UpdateChrome(frame)
	end
end

function ns:LayoutItems(items)
	local frame = items.frame
	if not self:IsActive(frame) then return end

	local state = self:State(frame)
	local frozen = frame.bshFrozen
	if frozen and frame:IsShown() and frame.bshSizeLock and not state.editMode
		and frozen.key == FreezeKey(self, items, frame, state) then
		return self:FrozenLayout(items, frame, state, frozen)
	end
	frame.bshFrozen = nil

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
	local positions, stacks = {}, {}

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
						local col, line = placed % perRow, floor(placed / perRow)
						local ox = -(padding + margin) - col * (slotSize + margin)
						local oy = (padding + margin) + line * (slotSize + margin)
						PlaceButton(items, item, widget, ox, oy, scale, baseLevel + 2)
						if item.stackCount then
							tinsert(stacks, { bagType = item.bagType, widget = widget, ox = ox, oy = oy })
						else
							tinsert(positions, { key = SlotKey(item.bagNum, item.slotNum), widget = widget, ox = ox, oy = oy })
						end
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

	-- Keep this layout for as long as the window stays open (FrozenLayout); never in Edit Mode.
	if frame:IsShown() and not editMode then
		frame.bshFrozen = {
			key = FreezeKey(self, items, frame, state),
			positions = positions,
			stacks = stacks,
			groupCount = groupIndex,
			contentWidth = max(contentWidth, 1),
			contentHeight = max(y, 1),
			newGroup = { name = self.L.New or 'New', categories = {} },
			measure = {
				scale = scale, slotSize = slotSize, margin = margin, padding = padding, ySpacing = ySpacing,
				showLabels = showLabels, labelHeight = labelHeight, maxColumns = maxColumns, baseLevel = baseLevel,
			},
		}
	end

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
	if items.frame then items.frame.bshFrozen = nil end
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
