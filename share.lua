--[[
	Bagnon_Bagshui: Share (import / export)
	Port of Bagshui Components/Share.lua and the Util.Export/Import helpers (pfUI share.lua by Shagu):
	the export is a Lua table literal { bagshuiExportFormat = 1, Profile = {}, Category = {}, SortOrder = {} },
	LZW-compressed and base64-encoded, so strings can be exchanged with Bagshui itself.

	Differences from Bagshui:
	- Import parses the table literal with a small reader instead of loadstring, so pasted text can't run code.
	- Newlines inside strings are escaped as \n (Bagshui's loadstring reads that the same way).
	- Profiles are exported in Bagshui's shape (structure.primary) and accepted in either shape.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local UI, L = ns.UI, ns.L
local EXPORT_VERSION = 1  -- BS_EXPORT_VERSION
local Share = {}
ns.Share = Share


--[[ Serialize (Util.Serialize) ]]--

local function Printable(v)
	if type(v) == 'string' then
		return '"' .. v:gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\r', '\\r') .. '"'
	end
	return tostring(v)
end

local function SortedKeys(t)
	local keys = {}
	for k in pairs(t) do tinsert(keys, k) end
	sort(keys, function(a, b)
		if type(a) == type(b) and (type(a) == 'number' or type(a) == 'string') then return a < b end
		return type(a) == 'number'
	end)
	return keys
end

function Share.Serialize(tbl, key, spacing)
	if type(tbl) ~= 'table' then return tostring(tbl) end
	spacing = spacing or ''
	local match = false
	local out = { (spacing ~= '' and key ~= nil) and (spacing .. '[' .. Printable(key) .. '] = {\n') or '{\n' }
	for _, k in ipairs(SortedKeys(tbl)) do
		local v = tbl[k]
		if type(v) == 'table' then
			local result = Share.Serialize(v, k, spacing .. '  ')
			if result then
				match = true
				tinsert(out, result)
			end
		elseif type(v) == 'string' or type(v) == 'number' or type(v) == 'boolean' then
			match = true
			tinsert(out, spacing .. '  [' .. Printable(k) .. '] = ' .. Printable(v) .. ',\n')
		end
	end
	tinsert(out, spacing .. '}' .. (spacing == '' and '' or ',') .. '\n')
	return match and table.concat(out) or nil
end


--[[ Deserialize: a reader for the table literal (replaces loadstring) ]]--

local ESCAPES = { n = '\n', t = '\t', r = '\r', ['\\'] = '\\', ['"'] = '"', ["'"] = "'" }

function Share.Deserialize(str)
	if type(str) ~= 'string' then return nil, 'no data' end
	local pos, len = 1, #str

	local function Skip()
		while pos <= len do
			local c = str:sub(pos, pos)
			if c:match('%s') then
				pos = pos + 1
			elseif str:sub(pos, pos + 1) == '--' then
				local nl = str:find('\n', pos, true)
				pos = nl and nl + 1 or len + 1
			else
				break
			end
		end
	end

	local Value

	local function String(quote)
		pos = pos + 1
		local out = {}
		while pos <= len do
			local c = str:sub(pos, pos)
			if c == quote then
				pos = pos + 1
				return table.concat(out)
			elseif c == '\\' then
				local nxt = str:sub(pos + 1, pos + 1)
				local digits = str:match('^%d%d?%d?', pos + 1)
				if digits then
					tinsert(out, string.char(tonumber(digits) % 256))
					pos = pos + 1 + #digits
				else
					tinsert(out, ESCAPES[nxt] or nxt)
					pos = pos + 2
				end
			elseif c == '\n' then
				error('unfinished string')
			else
				tinsert(out, c)
				pos = pos + 1
			end
		end
		error('unfinished string')
	end

	local function Table()
		pos = pos + 1
		local t, n = {}, 0
		while true do
			Skip()
			local c = str:sub(pos, pos)
			if c == '}' then
				pos = pos + 1
				return t
			elseif c == '' then
				error('missing }')
			end
			local key, value
			if c == '[' then
				pos = pos + 1
				Skip()
				key = Value()
				Skip()
				if str:sub(pos, pos) ~= ']' then error('missing ]') end
				pos = pos + 1
				Skip()
				if str:sub(pos, pos) ~= '=' then error('missing =') end
				pos = pos + 1
				value = Value()
			else
				local name = str:match('^[%a_][%w_]*', pos)
				local after = name and str:match('^%s*=', pos + #name)
				if name and after and name ~= 'true' and name ~= 'false' and name ~= 'nil' then
					key = name
					pos = pos + #name
					Skip()
					pos = pos + 1
					value = Value()
				else
					n = n + 1
					key = n
					value = Value()
				end
			end
			if key == nil then error('nil key') end
			t[key] = value
			Skip()
			local sep = str:sub(pos, pos)
			if sep == ',' or sep == ';' then
				pos = pos + 1
			elseif sep ~= '}' then
				error('expected , or }')
			end
		end
	end

	function Value()
		Skip()
		local c = str:sub(pos, pos)
		if c == '{' then
			return Table()
		elseif c == '"' or c == "'" then
			return String(c)
		end
		local number = str:match('^%-?%d+%.?%d*[eE][%+%-]?%d+', pos) or str:match('^%-?%d*%.?%d+', pos) or str:match('^%-?%d+%.?', pos)
		if number then
			pos = pos + #number
			return tonumber(number)
		end
		for word, value in pairs({ ['true'] = true, ['false'] = false, ['nil'] = 'nil' }) do
			if str:sub(pos, pos + #word - 1) == word and not str:sub(pos + #word, pos + #word):match('[%w_]') then
				pos = pos + #word
				if value == 'nil' then return nil end
				return value
			end
		end
		error(format('unexpected "%s"', str:sub(pos, pos + 8)))
	end

	local ok, result = pcall(function()
		Skip()
		if str:sub(pos, pos + 5) == 'return' then pos = pos + 6 end
		local value = Value()
		Skip()
		return value
	end)
	if not ok then
		return nil, tostring(result):gsub('^.-:%d+: ', '')
	end
	return result
end


--[[ LZW compression (Util.Compress / Util.Decompress, based on Rochet2's lzw) ]]--

function Share.Compress(input)
	if type(input) ~= 'string' then return nil end
	local len = #input
	if len <= 1 then return 'u' .. input end

	local dict = {}
	for i = 0, 255 do
		dict[string.char(i)] = string.char(i, 0)
	end
	local a, b = 0, 1
	local result, resultLen, n = { 'c' }, 1, 2
	local word = ''
	for i = 1, len do
		local c = input:sub(i, i)
		local wc = word .. c
		if not dict[wc] then
			local write = dict[word]
			if not write then return nil end
			result[n] = write
			resultLen = resultLen + #write
			n = n + 1
			if len <= resultLen then return 'u' .. input end
			if a >= 256 then
				a, b = 0, b + 1
				if b >= 256 then
					dict = {}
					b = 1
				end
			end
			dict[wc] = string.char(a, b)
			a = a + 1
			word = c
		else
			word = wc
		end
	end
	result[n] = dict[word]
	resultLen = resultLen + #result[n]
	if len <= resultLen then return 'u' .. input end
	return table.concat(result)
end

function Share.Decompress(input)
	if type(input) ~= 'string' or #input < 1 then return nil end
	local control = input:sub(1, 1)
	if control == 'u' then
		return input:sub(2)
	elseif control ~= 'c' then
		return nil
	end
	input = input:sub(2)
	local len = #input
	if len < 2 then return nil end

	local dict = {}
	for i = 0, 255 do
		dict[string.char(i, 0)] = string.char(i)
	end
	local a, b = 0, 1
	local result, n = {}, 1
	local last = input:sub(1, 2)
	result[n] = dict[last]
	n = n + 1
	for i = 3, len, 2 do
		local code = input:sub(i, i + 1)
		local lastStr = dict[last]
		if not lastStr then return nil end
		local toAdd = dict[code]
		local str
		if toAdd then
			result[n] = toAdd
			str = lastStr .. toAdd:sub(1, 1)
		else
			str = lastStr .. lastStr:sub(1, 1)
			result[n] = str
		end
		n = n + 1
		if a >= 256 then
			a, b = 0, b + 1
			if b >= 256 then
				dict = {}
				b = 1
			end
		end
		dict[string.char(a, b)] = str
		a = a + 1
		last = code
	end
	return table.concat(result)
end


--[[ Base64 (Util.Encode / Util.Decode), 92 characters per line like Bagshui ]]--

local B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local B64_INDEX = {}
for i = 1, 64 do B64_INDEX[B64:sub(i, i)] = i - 1 end

function Share.Encode(data)
	if type(data) ~= 'string' or #data == 0 then return '' end
	local out, line = {}, {}
	local function Put(ch)
		tinsert(line, ch)
		if #line >= 92 then
			tinsert(out, table.concat(line))
			line = {}
		end
	end
	for i = 1, #data, 3 do
		local x, y, z = data:byte(i, i + 2)
		local triple = x * 65536 + (y or 0) * 256 + (z or 0)
		local c1 = floor(triple / 262144) % 64
		local c2 = floor(triple / 4096) % 64
		local c3 = floor(triple / 64) % 64
		local c4 = triple % 64
		Put(B64:sub(c1 + 1, c1 + 1))
		Put(B64:sub(c2 + 1, c2 + 1))
		Put(y and B64:sub(c3 + 1, c3 + 1) or '=')
		Put(z and B64:sub(c4 + 1, c4 + 1) or '=')
	end
	if #line > 0 then tinsert(out, table.concat(line)) end
	return table.concat(out, '\n')
end

function Share.Decode(text)
	if type(text) ~= 'string' then return nil end
	text = text:gsub('%s', '')
	local out = {}
	local bits, count = 0, 0
	for i = 1, #text do
		local ch = text:sub(i, i)
		if ch == '=' then break end
		local v = B64_INDEX[ch]
		if not v then return nil end
		bits = bits * 64 + v
		count = count + 6
		if count >= 8 then
			count = count - 8
			local byte = floor(bits / 2 ^ count)
			tinsert(out, string.char(byte % 256))
			bits = bits % 2 ^ count
		end
	end
	return table.concat(out)
end

--- Util.Export: serialize, then (unless `readable`) compress and encode.
function Share.Export(tbl, readable)
	local text = Share.Serialize(tbl) or '{\n}'
	if not readable then
		text = Share.Encode(Share.Compress(text))
	end
	return text
end

--- Util.Import: accepts encoded text or a plain table literal.
function Share.Import(text)
	text = strtrim(text or '')
	if not text:find('^{') and not text:find('^return') then
		text = strtrim(Share.Decompress(Share.Decode(text) or '') or '')
	end
	if not (text:find('^{') or text:find('^return')) then
		return nil, 'not Bagshui data'
	end
	return Share.Deserialize(text)
end


--[[ Objects (ObjectList Export / Import) ]]--

local CATEGORY_FIELDS = { 'name', 'nameSort', 'sequence', 'rule', 'list', 'classes' }
local GROUP_FIELDS = { 'name', 'categories', 'sortOrder', 'hide', 'background', 'border', 'label', 'hideStockBadge' }
local DESIGN_ALIASES = { showHearthstone = 'hearthInFooter' }  -- Bagshui setting name -> ours

local function Copy(v) return type(v) == 'table' and CopyTable(v) or v end

function Share:ExportCategory(id)
	local data = ns:CategoryData(id)
	if not data then return end
	local out = {}
	for _, key in ipairs(CATEGORY_FIELDS) do
		if data[key] ~= nil and data[key] ~= false then out[key] = Copy(data[key]) end
	end
	return out
end

function Share:ExportSortOrder(id)
	local order = ns:GetSortOrder(id)
	return order and { name = order.name, fields = CopyTable(order.fields) }
end

function Share:ExportProfile(id, deps)
	local profile = ns:GetProfile(id)
	if not profile then return end
	local structure = { layout = {} }
	for _, key in ipairs(ns.PROFILE_KEYS.Structure) do structure[key] = Copy(profile.structure[key]) end
	for r, row in ipairs(profile.structure.layout or {}) do
		structure.layout[r] = {}
		for c, group in ipairs(row) do
			local g = {}
			for _, key in ipairs(GROUP_FIELDS) do g[key] = Copy(group[key]) end
			structure.layout[r][c] = g
			for _, catId in ipairs(group.categories or {}) do
				if not ns:IsBuiltinCategory(catId) and deps then deps.Category[catId] = true end
			end
			if group.sortOrder and deps and not (ns:GetSortOrder(group.sortOrder) or {}).builtin then
				deps.SortOrder[group.sortOrder] = true
			end
		end
	end
	if deps and structure.defaultSortOrder and not (ns:GetSortOrder(structure.defaultSortOrder) or {}).builtin then
		deps.SortOrder[structure.defaultSortOrder] = true
	end
	local design = {}
	for _, key in ipairs(ns.PROFILE_KEYS.Design) do design[key] = Copy(profile.design[key]) end
	design.showHearthstone = design.hearthInFooter
	return { name = profile.name, structure = { primary = structure }, design = design }
end

--- Dependencies of a share selection key ("Profile::P1"): { Category = {id=true}, SortOrder = {id=true} }
function Share:Dependencies(key)
	local deps = { Category = {}, SortOrder = {} }
	local kind, id = key:match('^(%a+)::(.+)$')
	if kind == 'Profile' then
		self:ExportProfile(id, deps)
	end
	return deps
end

--- Build the export table for a set of keys ("Profile::P1", "Category::Custom2", "SortOrder::Sort1").
function Share:BuildExport(keys)
	local export = { bagshuiExportFormat = EXPORT_VERSION }
	local function Add(kind, id)
		export[kind] = export[kind] or {}
		if export[kind][id] then return end
		local object
		if kind == 'Profile' then
			local deps = { Category = {}, SortOrder = {} }
			object = self:ExportProfile(id, deps)
			for depKind, ids in pairs(deps) do
				for depId in pairs(ids) do Add(depKind, depId) end
			end
		elseif kind == 'Category' then
			object = self:ExportCategory(id)
		elseif kind == 'SortOrder' then
			object = self:ExportSortOrder(id)
		end
		export[kind][id] = object
	end
	for _, key in ipairs(keys) do
		local kind, id = key:match('^(%a+)::(.+)$')
		if kind then Add(kind, id) end
	end
	return export
end

function Share:ExportString(keys, readable)
	return Share.Export(self:BuildExport(keys), readable)
end

-- Imports keep existing identical objects instead of duplicating them (ObjectList:Import)
local function FindSame(list, object, fields)
	for id, existing in pairs(list) do
		local same = true
		for _, key in ipairs(fields) do
			if not ns.SameValue(existing[key], object[key]) then same = false break end
		end
		if same then return id end
	end
end

local function UniqueName(name, taken)
	local base, n = name, 1
	while taken(name) do
		name = format('%s [%d]', base, n)
		n = n + 1
	end
	return name
end

--- Share:ProcessImport. Returns ok, message.
function Share:ImportString(text)
	local data, err = Share.Import(text)
	if type(data) ~= 'table' or not data.bagshuiExportFormat then
		return false, 'This is not Bagshui data' .. (err and (' (' .. err .. ')') or '') .. '.'
	end
	if tonumber(data.bagshuiExportFormat) > EXPORT_VERSION then
		return false, 'This was exported by a newer version and can\'t be imported.'
	end

	local map = { Category = {}, SortOrder = {} }
	local counts = { new = 0, reused = 0 }
	local function Done(kind, name, reused)
		counts[reused and 'reused' or 'new'] = counts[reused and 'reused' or 'new'] + 1
		ns:Print(format(reused and '%s "%s" already exists; using it.' or 'imported %s "%s".', kind, name))
	end

	-- import order follows dependencies: sort orders and categories before profiles
	for exportedId, object in pairs(type(data.SortOrder) == 'table' and data.SortOrder or {}) do
		if type(object) == 'table' and type(object.fields) == 'table' then
			local existing = FindSame(ns:CustomSortOrders(), object, { 'name', 'fields' })
			if existing then
				map.SortOrder[exportedId] = existing
				Done('sort order', object.name, true)
			else
				local name = UniqueName(tostring(object.name or 'Sort Order'), function(candidate)
					for _, order in ipairs(ns:AllSortOrders()) do if order.name == candidate then return true end end
				end)
				map.SortOrder[exportedId] = ns:SaveSortOrder(nil, { name = name, fields = object.fields })
				Done('sort order', name)
			end
		end
	end

	for exportedId, object in pairs(type(data.Category) == 'table' and data.Category or {}) do
		if type(object) == 'table' then
			local clean = {}
			for _, key in ipairs(CATEGORY_FIELDS) do clean[key] = Copy(object[key]) end
			clean.sequence = tonumber(clean.sequence) or ns.DEFAULT_SEQUENCE
			if not clean.classes then clean.list = type(clean.list) == 'table' and clean.list or {} end
			local existing = FindSame(ns.db.customCategories, clean, CATEGORY_FIELDS)
			if existing then
				map.Category[exportedId] = existing
				Done('category', clean.name, true)
			else
				clean.name = UniqueName(tostring(clean.name or 'Category'), function(candidate)
					for _, id in ipairs(ns:ManagedCategoryIds()) do if ns:CategoryName(id) == candidate then return true end end
				end)
				map.Category[exportedId] = ns:SaveCategory(nil, clean)
				Done('category', clean.name)
			end
		end
	end

	for _, object in pairs(type(data.Profile) == 'table' and data.Profile or {}) do
		if type(object) == 'table' then
			local source = type(object.structure) == 'table' and (object.structure.primary or object.structure) or {}
			local structure = { layout = {} }
			for _, key in ipairs(ns.PROFILE_KEYS.Structure) do structure[key] = Copy(source[key]) end
			structure.defaultSortOrder = map.SortOrder[structure.defaultSortOrder] or structure.defaultSortOrder
			for r, row in ipairs(type(source.layout) == 'table' and source.layout or {}) do
				local newRow = {}
				for _, group in ipairs(type(row) == 'table' and row or {}) do
					if type(group) == 'table' then
						local g = {}
						for _, key in ipairs(GROUP_FIELDS) do g[key] = Copy(group[key]) end
						g.name = tostring(g.name or '')
						local categories = {}
						for _, catId in ipairs(type(g.categories) == 'table' and g.categories or {}) do
							tinsert(categories, map.Category[catId] or catId)
						end
						g.categories = categories
						if g.sortOrder then g.sortOrder = map.SortOrder[g.sortOrder] or g.sortOrder end
						tinsert(newRow, g)
					end
				end
				tinsert(structure.layout, newRow)
			end
			local design = {}
			for key, value in pairs(type(object.design) == 'table' and object.design or {}) do
				local ours = DESIGN_ALIASES[key] or key
				if ns.SETTING_SCOPE[ours] == 'Design' then design[ours] = Copy(value) end
			end
			local id = ns:AddProfile({ name = tostring(object.name or 'Imported Profile'), structure = structure, design = design })
			Done('profile', ns:ProfileName(id))
		end
	end

	if counts.new + counts.reused == 0 then
		return false, 'Nothing to import.'
	end
	return true, format('Imported %d object(s), reused %d.', counts.new, counts.reused)
end


--[[ Share window (Share:InitUi: ObjectManager with check boxes) ]]--

local Window

local function Entries()
	local entries = {}
	local function Section(title, kind, ids, nameOf)
		if #ids == 0 then return end
		tinsert(entries, { header = true, cols = { title } })
		for _, id in ipairs(ids) do
			tinsert(entries, { id = kind .. '::' .. id, cols = { nameOf(id) }, kind = kind, objectId = id })
		end
	end
	Section(L.Profiles, 'Profile', ns:ProfileIds(), function(id) return ns:ProfileName(id) end)
	local categories = {}
	for id in pairs(ns.db.customCategories) do tinsert(categories, id) end
	sort(categories, function(a, b) return strlower(ns:CategoryName(a)) < strlower(ns:CategoryName(b)) end)
	Section(L.Categories, 'Category', categories, function(id) return ns:CategoryName(id) end)
	local orders = {}
	for _, order in ipairs(ns:AllSortOrders()) do
		if not order.builtin then tinsert(orders, order.id) end
	end
	Section(L.SortOrders, 'SortOrder', orders, function(id) return ns:SortOrderName(id) end)
	return entries
end

-- selected keys plus their dependencies (Share:KeepDependenciesSelected)
local function Selection()
	local keys, locked = {}, {}
	for key in pairs(Window.checked) do
		tinsert(keys, key)
		local deps = Share:Dependencies(key)
		for kind, ids in pairs(deps) do
			for id in pairs(ids) do locked[kind .. '::' .. id] = true end
		end
	end
	return keys, locked
end

local function BuildWindow()
	Window = UI:Window('Share', 'Bagshui Import/Export', 400, 480)
	Window.checked = {}
	local c = Window.content

	Window.list = UI:List(c, 380, 380, {
		rowHeight = 18,
		columns = { { width = 1 } },
		rowInit = function(row)
			row.check = row:CreateTexture(nil, 'OVERLAY')
			row.check:SetSize(14, 14)
			row.check:SetPoint('RIGHT', -6, 0)
			row.check:SetTexture(UI.Icon('Check'))
		end,
		rowUpdate = function(row, entry)
			local _, locked = Selection()
			local on = Window.checked[entry.id] or locked[entry.id]
			row.check:SetShown(not entry.header and on and true or false)
			row.check:SetVertexColor(locked[entry.id] and 0.6 or 0.2, locked[entry.id] and 0.6 or 0.9, locked[entry.id] and 0.6 or 0.3)
			row.selected:SetShown(not entry.header and on and true or false)
			row.cols[1]:SetPoint('LEFT', entry.header and 3 or 14, 0)
		end,
		onClick = function(row, entry)
			local _, locked = Selection()
			if locked[entry.id] and not Window.checked[entry.id] then return true end
			Window.checked[entry.id] = not Window.checked[entry.id] or nil
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			Window:Update()
			return true
		end,
	})
	Window.list:SetPoint('TOPLEFT', 0, 0)

	Window.hint = UI:Text(c, 'Select what to export. Categories and sort orders a profile uses are included with it.', 'GameFontDisableSmall')
	Window.hint:SetPoint('TOPLEFT', Window.list, 'BOTTOMLEFT', 0, -4)
	Window.hint:SetPoint('RIGHT', c, 'RIGHT', 0, 0)
	Window.hint:SetWordWrap(true)

	Window.export = UI:Button(c, 'Export', 100, function() Share:ShowExport() end)
	Window.export:SetPoint('BOTTOMRIGHT', 0, 0)
	Window.import = UI:Button(c, 'Import…', 100, function() Share:ShowImport() end)
	Window.import:SetPoint('BOTTOMLEFT', 0, 0)

	function Window:Update()
		self.list:SetEntries(Entries(), false)
		for key in pairs(self.checked) do
			if not self.list:Find(key) then self.checked[key] = nil end
		end
		self.export:SetEnabled(next(self.checked) ~= nil)
	end
	Window:HookScript('OnShow', function(w) w:Update() end)
end

--- Open the Share window, optionally with objects selected (Share:OpenForExport).
function ns:OpenShare(kind, id)
	if not Window then BuildWindow() end
	if kind and id then
		wipe(Window.checked)
		Window.checked[kind .. '::' .. id] = true
	end
	Window:Show()
	Window:Raise()
	Window:Update()
end

function ns:OpenImport()
	Share:ShowImport()
end

function Share:ShowExport(keys)
	keys = keys or Selection()
	if #keys == 0 then return end
	local window = UI:TextWindow('ShareExport', 'Bagshui Export', 'Press Ctrl+C to copy.', self:ExportString(keys), true)
	if not window.readable then
		window.readable = UI:Check(window.content, 'Optimize for sharing', function() return not window.showReadable end, function(v)
			window.showReadable = not v
			window.text = Share:ExportString(window.keys, window.showReadable)
			window.box:SetText(window.text)
			window.box.edit:SetFocus()
			window.box.edit:HighlightText()
		end, 'Optimize for sharing', 'Share the compressed version: it survives any copy and paste. Untick to read what is being shared.')
		window.readable:SetPoint('BOTTOMLEFT', 0, -1)
	end
	window.keys, window.showReadable = keys, false
	window.readable:Show()
	window.readable:Refresh()
	return window
end

function Share:ShowImport()
	local window = UI:TextWindow('ShareImport', 'Bagshui Import', 'Paste the Bagshui data you want to import using Ctrl+V.', '', false, function(text)
		local ok, message = Share:ImportString(text)
		ns:Print(message)
		if ok and Window and Window:IsShown() then Window:Update() end
		return ok
	end, 'Import')
	return window
end

ns:AddSetting('general', {
	type = 'button', label = 'Import/Export…', tip = 'Share profiles, categories and sort orders as text.', apply = 'none',
	set = function() ns:OpenShare() end,
})
