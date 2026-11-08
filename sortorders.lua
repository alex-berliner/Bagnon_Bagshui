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

function ns:GetSortOrder(id)
	return byId[id]
end

function ns:AllSortOrders()
	local list = {}
	for _, order in ipairs(self.SORT_ORDERS) do
		tinsert(list, order)
	end
	return list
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
function ns:SortGroup(items, sortOrderId)
	local order = byId[sortOrderId] or byId[self:Setting('defaultSortOrder')] or byId.Default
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
