--[[
	Bagnon_Bagshui: sort orders
	Port of Bagshui Config/SortOrders.lua and SortOrders:SortGroup() (Components/SortOrders.lua).
	`charges` is omitted: the modern container API does not expose it without tooltip parsing.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local function Standard(minLevel, reverseNames, slotsDesc)
	local fields = {
		{ field = 'emptySlot', direction = 'desc' },
		{ field = 'uncategorized', direction = 'asc' },
		{ lookup = 'Category', field = 'name', direction = 'asc' },
		{ field = 'type', direction = 'asc' },
		{ field = 'subtype', direction = 'asc' },
	}
	if minLevel then
		tinsert(fields, { field = 'minLevel', direction = 'desc' })
	end
	tinsert(fields, { field = 'quality', direction = 'desc' })
	tinsert(fields, { field = 'name', direction = 'asc', reverseWords = reverseNames })
	tinsert(fields, { field = 'count', direction = 'desc' })
	tinsert(fields, { field = 'bagNum', direction = slotsDesc and 'desc' or 'asc' })
	tinsert(fields, { field = 'slotNum', direction = slotsDesc and 'desc' or 'asc' })
	return fields
end

ns.SORT_ORDERS = {
	{ id = 'Default', name = 'Standard', fields = Standard(false, false, false) },
	{ id = 'NameRev', name = 'Standard - Reversed Item Names', fields = Standard(false, true, false) },
	{ id = 'MinLevel', name = 'Standard with Minimum Level', fields = Standard(true, false, true) },
	{ id = 'MinLevelNameRev', name = 'Standard with Minimum Level - Reversed Item Names', fields = Standard(true, true, true) },
	{ id = 'Manual', name = 'Manual (Bag/Slot# Only)', fields = {
		{ field = 'bagNum', direction = 'desc' },
		{ field = 'slotNum', direction = 'desc' },
	} },
}

local byId = {}
for _, order in ipairs(ns.SORT_ORDERS) do
	byId[order.id] = order
end

for _, order in ipairs(ns.SORT_ORDERS) do
	order.builtin = true
end

-- Fields a sort order can use (BS_ITEM_PROPERTIES_ALLOWED_IN_SORT_ORDERS + Category name, enUS ItemPropFriendly_*)
ns.SORT_FIELDS = {
	{ field = 'bagNum', name = 'Bag Number' },
	{ field = 'bagType', name = 'Bag Type' },
	{ field = 'count', name = 'Count' },
	{ field = 'emptySlot', name = 'Empty Slot' },
	{ field = 'equipLocation', name = 'Equip Location' },
	{ field = 'equipLocationLocalized', name = 'Equip Location (Localized)' },
	{ field = 'id', name = 'Item ID' },
	{ field = 'itemLink', name = 'Item Link' },
	{ field = 'itemString', name = 'Item String' },
	{ field = 'minLevel', name = 'Minimum Level' },
	{ field = 'name', name = 'Name', reverseWords = true },
	{ field = 'quality', name = 'Quality' },
	{ field = 'slotNum', name = 'Slot Number' },
	{ field = 'subtype', name = 'Subtype' },
	{ field = 'tooltip', name = 'Tooltip' },
	{ field = 'type', name = 'Type' },
	{ field = 'uncategorized', name = 'Uncategorized' },
	{ field = 'name', lookup = 'Category', name = 'Category Name' },
}

function ns:SortFieldId(spec)
	return (spec.lookup and (spec.lookup .. '::') or '') .. spec.field
end

function ns:SortFieldInfo(spec)
	local id = self:SortFieldId(spec)
	for _, info in ipairs(self.SORT_FIELDS) do
		if self:SortFieldId(info) == id then return info end
	end
end

function ns:CustomSortOrders()
	self.db.customSortOrders = type(self.db.customSortOrders) == 'table' and self.db.customSortOrders or {}
	return self.db.customSortOrders
end

function ns:GetSortOrder(id)
	return byId[id] or (id and self.db and self.db.customSortOrders and self.db.customSortOrders[id])
end

function ns:SortOrderName(id)
	local order = self:GetSortOrder(id)
	return order and order.name or tostring(id)
end

--- Built-in sort orders in Bagshui's order, then custom ones by name.
function ns:AllSortOrders()
	local list, custom = {}, {}
	for _, order in ipairs(self.SORT_ORDERS) do
		tinsert(list, order)
	end
	for _, order in pairs(self:CustomSortOrders()) do
		tinsert(custom, order)
	end
	sort(custom, function(a, b) return strlower(a.name or '') < strlower(b.name or '') end)
	for _, order in ipairs(custom) do
		tinsert(list, order)
	end
	return list
end

--- Validate and store a custom sort order (SortOrders:ValidateSortOrder). `id` nil creates one.
function ns:SaveSortOrder(id, data)
	if id and byId[id] then return end
	local fields = {}
	for _, spec in ipairs(data.fields or {}) do
		if self:SortFieldInfo(spec) then
			tinsert(fields, {
				field = spec.field, lookup = spec.lookup,
				direction = strlower(spec.direction or '') == 'desc' and 'desc' or 'asc',
				reverseWords = (spec.reverseWords and spec.field == 'name' and not spec.lookup) or nil,
			})
		end
	end
	local custom = self:CustomSortOrders()
	if not id then
		local n = 1
		while custom['Sort' .. n] do n = n + 1 end
		id = 'Sort' .. n
	end
	custom[id] = { id = id, name = (data.name and data.name ~= '') and data.name or id, fields = fields }
	self:SortOrdersChanged()
	return id
end

function ns:DuplicateSortOrder(id, name)
	local order = self:GetSortOrder(id)
	if not order then return end
	return self:SaveSortOrder(nil, { name = name or format('%s (Copy)', order.name), fields = CopyTable(order.fields) })
end

--- Where a sort order is used: { "Bags: Default", "Bags: Food [2:1]" }
function ns:SortOrderUses(id)
	local uses = {}
	for _, entry in ipairs(self:AllStructures()) do
		local default = entry.structure.defaultSortOrder or (entry.frameId and self:FrameSettings(entry.frameId).defaultSortOrder)
		if default == id then
			tinsert(uses, entry.label .. ': Default')
		end
		for r, row in ipairs(entry.structure.layout or {}) do
			for c, group in ipairs(row) do
				if group.sortOrder == id then
					tinsert(uses, format('%s: %s [%d:%d]', entry.label, (group.name ~= '' and group.name) or self.L.UnnamedGroup, r, c))
				end
			end
		end
	end
	return uses
end

function ns:DeleteSortOrder(id)
	if byId[id] or not self:CustomSortOrders()[id] then return false end
	self.db.customSortOrders[id] = nil
	for _, entry in ipairs(self:AllStructures()) do
		if entry.structure.defaultSortOrder == id then entry.structure.defaultSortOrder = 'Default' end
		for _, row in ipairs(entry.structure.layout or {}) do
			for _, group in ipairs(row) do
				if group.sortOrder == id then group.sortOrder = nil end
			end
		end
	end
	if self.db.settings.defaultSortOrder == id then self.db.settings.defaultSortOrder = 'Default' end
	self:SortOrdersChanged()
	return true
end

function ns:SortOrdersChanged()
	if self.Refresh then self:Refresh(false) end
	if self.OnSortOrdersChanged then self:OnSortOrdersChanged() end
end

-- "Major Healing Potion" -> "potion healing major"
local reversed = {}
local function ReverseWords(name)
	local cached = reversed[name]
	if not cached then
		local words = {}
		for word in name:gmatch('%S+') do
			tinsert(words, 1, word)
		end
		cached = strlower(table.concat(words, ' '))
		reversed[name] = cached
	end
	return cached
end

local function Value(item, spec)
	local value
	if spec.lookup == 'Category' then
		value = ns:CategorySortName(item.categoryId)
	elseif spec.field == 'equipLocationLocalized' then
		value = _G[item.equipLocation or ''] or item.equipLocation
	elseif spec.field == 'tooltip' then
		value = item.emptySlot ~= 1 and ns:ItemTooltip(item) or ''
	else
		value = item[spec.field]
		if spec.reverseWords and type(value) == 'string' then
			return ReverseWords(value)
		end
	end
	if type(value) == 'string' then
		return strlower(value)
	end
	return value
end

--- Sort a group's items in place (SortOrders:SortGroup).
function ns:SortGroup(items, sortOrderId, defaultId)
	local order = self:GetSortOrder(sortOrderId) or self:GetSortOrder(defaultId or self:Setting('defaultSortOrder')) or byId.Default
	local fields = order.fields
	sort(items, function(a, b)
		for _, spec in ipairs(fields) do
			local va, vb = Value(a, spec), Value(b, spec)
			if va ~= vb then
				if va == nil then return false end
				if vb == nil then return true end
				if type(va) ~= type(vb) then
					va, vb = tostring(va), tostring(vb)
				end
				if spec.direction == 'desc' then
					return va > vb
				end
				return va < vb
			end
		end
		return false
	end)
end
