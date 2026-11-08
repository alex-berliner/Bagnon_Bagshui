--[[
	Bagnon_Bagshui: Sort Orders manager and editor
	Port of Bagshui Components/SortOrders.Ui.lua: a list of sort orders (Name, Source, Used) with
	New / Duplicate / Edit / Delete, and an editor whose field list has Bagshui's per-field direction
	toggle and reversed word order toggle (Name only), plus Add Field, Remove, Up and Down.

	Built-in sort orders are read-only; duplicate one to change it.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local UI, L = ns.UI, ns.L
local GRAY = '|cff808080'


--[[ Text ]]--

local function FieldText(spec)
	local info = ns:SortFieldInfo(spec)
	local text = info and info.name or ns:SortFieldId(spec)
	if spec.reverseWords then text = text .. ' (Reversed)' end
	return text
end

local function OrderTooltip(tip, order)
	tip:AddLine(order.name, 1, 1, 1)
	for _, spec in ipairs(order.fields or {}) do
		tip:AddDoubleLine(FieldText(spec), spec.direction or 'asc', 0.9, 0.9, 0.9, 1, 1, 0.6)
	end
	local uses = ns:SortOrderUses(order.id)
	tip:AddLine(' ')
	if #uses > 0 then
		tip:AddLine('Used in:', 1, 0.82, 0)
		for _, use in ipairs(uses) do tip:AddLine(use, 0.9, 0.9, 0.9) end
	else
		tip:AddLine('Not used', 0.6, 0.6, 0.6)
	end
end
ns.SortOrderTooltip = OrderTooltip


--[[ Manager ]]--

local Manager

local function Entries()
	local entries = {}
	for i, order in ipairs(ns:AllSortOrders()) do
		local used = #ns:SortOrderUses(order.id) > 0
		local source = order.builtin and 'Built-in' or 'Custom'
		tinsert(entries, {
			id = order.id,
			cols = { order.name, source, used and 'Yes' or '' },
			sort = { order.builtin and format('%03d', i) or ('~' .. strlower(order.name)), source, used and 1 or 0 },
			color = not order.builtin and { 0.75, 1, 0.75 } or nil,
			tooltip = function(tip) OrderTooltip(tip, order) end,
		})
	end
	return entries
end

local function BuildManager()
	Manager = UI:Manager({
		key = 'SortOrders', title = 'Bagshui Sort Orders', width = 480, height = 380, footerHeight = 18,
		columns = {
			{ title = 'Name', width = 0.72 },
			{ title = 'Source', width = 0.16 },
			{ title = 'Used', width = 0.12 },
		},
		entries = Entries,
		onDoubleClick = function(entry) ns:EditSortOrder(entry.id) end,
		buttons = {
			{ icon = 'Add', title = 'New', onClick = function()
				ns:EditSortOrder(nil, { name = '', fields = CopyTable(ns:GetSortOrder('Default').fields) })
			end },
			{ icon = 'Duplicate', title = 'Duplicate', enabled = function(e) return e end, onClick = function(e)
				local id = ns:DuplicateSortOrder(e.id)
				if id then Manager:Update(id); ns:EditSortOrder(id) end
			end },
			{ icon = 'Edit', title = 'Edit', enabled = function(e) return e end, onClick = function(e) ns:EditSortOrder(e.id) end },
			{ icon = 'Delete', title = 'Delete', tip = 'Groups using it switch to the default sort order.',
			  enabled = function(e) return e and not ns:GetSortOrder(e.id).builtin end,
			  onClick = function(e)
				ns:Confirm(format('Delete the sort order "%s"?|nThis can\'t be undone.', ns:SortOrderName(e.id)), function()
					ns:DeleteSortOrder(e.id)
					Manager:Update()
				end, L.Delete)
			  end },
			{ icon = 'Share', title = 'Share', tip = 'Export this sort order as text.', gap = true,
			  enabled = function(e) return e and not ns:GetSortOrder(e.id).builtin end,
			  onClick = function(e) if ns.OpenShare then ns:OpenShare('SortOrder', e.id) end end },
			{ icon = 'Import', title = 'Import', onClick = function() if ns.OpenImport then ns:OpenImport() end end },
		},
	})
	Manager.list.sortColumn = 1
	local hint = UI:Text(Manager.footer, 'Double-click to edit. Built-in sort orders can be duplicated, not changed.', 'GameFontDisableSmall')
	hint:SetPoint('LEFT', 0, 0)
	hint:SetPoint('RIGHT', 0, 0)
	ns.SortOrderManager = Manager
end

function ns:OpenSortOrders(selectId)
	if not Manager then BuildManager() end
	Manager:Show()
	Manager:Raise()
	Manager:Update(selectId)
end

function ns:OnSortOrdersChanged()
	if Manager and Manager:IsShown() then Manager:Update() end
end

ns:AddSetting('general', {
	type = 'button', label = L.SortOrders .. '…', tip = 'Create and edit sort orders.', apply = 'none',
	set = function() ns:OpenSortOrders() end,
})


--[[ Editor ]]--

local Editor

local function Selected()
	local entry = Editor.list:Selected()
	return entry and entry.id
end

local function FieldEntries()
	local entries = {}
	for i, spec in ipairs(Editor.fields) do
		tinsert(entries, { id = i, cols = { FieldText(spec) }, spec = spec })
	end
	return entries
end

local function Move(delta)
	local i = Selected()
	local j = i and i + delta
	if not j or j < 1 or j > #Editor.fields then return end
	Editor.fields[i], Editor.fields[j] = Editor.fields[j], Editor.fields[i]
	Editor:RefreshFields(j)
end

local function AddFieldMenu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:SetTag('BAGNON_BAGSHUI_SORT_FIELDS')
		root:CreateTitle('Add Sort Field')
		local present = {}
		for _, spec in ipairs(Editor.fields) do present[ns:SortFieldId(spec)] = true end
		local fields = {}
		for _, info in ipairs(ns.SORT_FIELDS) do tinsert(fields, info) end
		sort(fields, function(a, b) return a.name < b.name end)
		for _, info in ipairs(fields) do
			if not present[ns:SortFieldId(info)] then
				root:CreateButton(info.name, function()
					local at = (Selected() or #Editor.fields) + 1
					tinsert(Editor.fields, at, { field = info.field, lookup = info.lookup, direction = 'asc' })
					Editor:RefreshFields(at)
				end)
			end
		end
	end)
end

local function BuildEditor()
	Editor = UI:Window('SortOrderEditor', 'Sort Order Editor', 440, 470)
	local c = Editor.content

	local nameLabel = UI:Text(c, 'Name', 'GameFontNormalSmall')
	nameLabel:SetPoint('TOPLEFT', 0, -4)
	Editor.name = UI:EditBox(c, 300, function(text) Editor.data.name = text; Editor:UpdateState() end)
	Editor.name:SetPoint('TOPLEFT', 60, 0)

	local fieldsLabel = UI:Text(c, 'Fields', 'GameFontNormalSmall')
	fieldsLabel:SetPoint('TOPLEFT', 0, -34)
	UI:Tooltip(fieldsLabel, 'Fields', 'Items are compared by the first field, then the next one on a tie, and so on.')

	Editor.list = UI:List(c, 300, 330, {
		rowHeight = 20,
		columns = { { width = 0.75 } },
		onSelect = function() Editor:UpdateState() end,
		rowInit = function(row)
			row.direction = UI:IconButton(row, 'UI\\SortDirectionAsc', function(b)
				local spec = row.entry and row.entry.spec
				if not spec or Editor.readOnly then return end
				spec.direction = spec.direction == 'desc' and 'asc' or 'desc'
				Editor:RefreshFields(row.entry.id)
			end, nil, nil, 12)
			row.direction:SetPoint('RIGHT', -4, 0)
			row.reverse = UI:IconButton(row, 'UI\\ReverseWordsOff', function()
				local spec = row.entry and row.entry.spec
				if not spec or Editor.readOnly then return end
				spec.reverseWords = (not spec.reverseWords) or nil
				Editor:RefreshFields(row.entry.id)
			end, nil, nil, 12)
			row.reverse:SetPoint('RIGHT', row.direction, 'LEFT', -8, 0)
			UI:Tooltip(row.direction, function(b)
				local spec = row.entry and row.entry.spec
				return spec and (spec.direction == 'desc' and 'Sort Descending' or 'Sort Ascending')
			end, 'Click for the opposite.')
			UI:Tooltip(row.reverse, function()
				local spec = row.entry and row.entry.spec
				return spec and (spec.reverseWords and 'Reverse Word Order' or 'Normal Word Order')
			end, '"Major Healing Potion" sorts as "Potion Healing Major" when reversed.')
		end,
		rowUpdate = function(row, entry)
			local spec = entry.spec
			UI:SetIcon(row.direction, spec.direction == 'desc' and 'UI\\SortDirectionDesc' or 'UI\\SortDirectionAsc')
			local info = ns:SortFieldInfo(spec)
			row.reverse:SetShown(info and info.reverseWords and true or false)
			UI:SetIcon(row.reverse, spec.reverseWords and 'UI\\ReverseWordsOn' or 'UI\\ReverseWordsOff')
			row.direction:SetEnabled(not Editor.readOnly)
			row.reverse:SetEnabled(not Editor.readOnly)
		end,
	})
	Editor.list:SetPoint('TOPLEFT', 60, -30)

	Editor.add = UI:IconButton(c, 'Add', function(b) AddFieldMenu(b) end, 'Add Sort Field')
	Editor.add:SetPoint('TOPLEFT', Editor.list, 'TOPRIGHT', UI.SPACING, -4)
	Editor.remove = UI:IconButton(c, 'Remove', function()
		local i = Selected()
		if i then
			tremove(Editor.fields, i)
			Editor:RefreshFields(min(i, #Editor.fields))
		end
	end, 'Remove Sort Field')
	Editor.remove:SetPoint('TOP', Editor.add, 'BOTTOM', 0, -UI.SPACING)
	Editor.up = UI:IconButton(c, 'Up', function() Move(-1) end, 'Move Up')
	Editor.up:SetPoint('TOP', Editor.remove, 'BOTTOM', 0, -UI.GROUP_SPACING)
	Editor.down = UI:IconButton(c, 'Down', function() Move(1) end, 'Move Down')
	Editor.down:SetPoint('TOP', Editor.up, 'BOTTOM', 0, -UI.SPACING)

	Editor.note = UI:Text(c, '', 'GameFontDisableSmall')
	Editor.note:SetPoint('TOPLEFT', Editor.list, 'BOTTOMLEFT', 0, -6)
	Editor.note:SetPoint('RIGHT', c, 'RIGHT', 0, 0)

	Editor.save = UI:Button(c, 'Save', 90, function() Editor:Save() end)
	Editor.save:SetPoint('BOTTOMRIGHT', 0, 0)
	Editor.cancel = UI:Button(c, CANCEL, 90, function() Editor:Hide() end)
	Editor.cancel:SetPoint('RIGHT', Editor.save, 'LEFT', -UI.SPACING, 0)
	Editor.duplicate = UI:Button(c, 'Duplicate', 90, function()
		local id = ns:DuplicateSortOrder(Editor.id)
		if id then ns:EditSortOrder(id) end
	end)
	Editor.duplicate:SetPoint('BOTTOMLEFT', 0, 0)

	function Editor:RefreshFields(selectIndex)
		self.list:SetEntries(FieldEntries(), false)
		if selectIndex and selectIndex > 0 then
			self.list:Select(selectIndex, true)
			self.list:ScrollTo(selectIndex)
		end
		self:UpdateState()
	end

	function Editor:UpdateState()
		local i = Selected()
		local editable = not self.readOnly
		self.name:SetEnabled(editable)
		self.add:SetEnabled(editable)
		self.remove:SetEnabled(editable and i and true or false)
		self.up:SetEnabled(editable and i and i > 1 or false)
		self.down:SetEnabled(editable and i and i < #self.fields or false)
		self.save:SetEnabled(editable and strtrim(self.data.name or '') ~= '' and #self.fields > 0)
		self.duplicate:SetShown(self.id and true or false)
	end

	function Editor:Save()
		local name = strtrim(self.data.name or '')
		if self.readOnly or name == '' then return end
		local id = ns:SaveSortOrder(self.id, { name = name, fields = self.fields })
		self:Hide()
		if Manager and Manager:IsShown() then Manager:Update(id) end
	end
end

function ns:EditSortOrder(id, template)
	if not Editor then BuildEditor() end
	local order = id and self:GetSortOrder(id)
	local data = order and { name = order.name, fields = CopyTable(order.fields) } or CopyTable(template or { name = '', fields = {} })
	Editor.id = id
	Editor.data = data
	Editor.fields = data.fields
	Editor.readOnly = order and order.builtin or false
	Editor.title:SetText('Sort Order Editor: ' .. (order and order.name or 'New Sort Order'))
	Editor.name:SetText(data.name or '')
	if Editor.readOnly then
		Editor.note:SetText('Built-in sort orders can\'t be changed. Duplicate this one to make your own.')
	else
		local uses = id and self:SortOrderUses(id) or {}
		Editor.note:SetText(#uses > 0 and ('Used in: ' .. table.concat(uses, ', ')) or (GRAY .. 'Pick it in a group\'s menu or as the default in Settings.|r'))
	end
	Editor:RefreshFields(1)
	if Manager and Manager:IsShown() then
		Editor:ClearAllPoints()
		Editor:SetPoint('TOPLEFT', Manager, 'TOPRIGHT', 4, 0)
	end
	Editor:Show()
	Editor:Raise()
	if not id then Editor.name:SetFocus() end
end
