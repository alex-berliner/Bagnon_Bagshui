--[[
	Bagnon_Bagshui: Catalog
	Port of Bagshui Components/Catalog.lua: an account-wide, searchable list of every item on every
	character, with per-character and per-location counts ("Bags: 2 + Bank: 5 = 7") in the tooltip.

	Data comes from BagBrother's cache (BrotherBags, via Bagnon.Owners), which Bagnon already keeps for
	its offline view: bags, keyring and bank per character (the bank is saved when it closes), plus
	equipped items. Items are keyed by ID and random suffix, like Bagshui's itemString.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local UI, L = ns.UI, ns.L
local LOCATIONS = { 'Bags', 'Keyring', 'Bank', 'Equipped' }
local GRAY, WHITE = '|cff808080', '|cffffffff'

local Catalog = { items = {}, characters = {}, filter = nil, mode = 'name', search = '' }
ns.Catalog = Catalog


--[[ Index (Catalog:CalculatePerCharacterTotal) ]]--

-- BagBrother item strings: "id", "id;count", "id:enchant:...;count"
local function Parse(data)
	if type(data) ~= 'string' or not data:find('^%d') then return end
	local payload, count = strsplit(';', data)
	local id = tonumber(payload:match('^(%d+)'))
	if not id or id <= 0 then return end
	local fields = { strsplit(':', payload) }
	local suffix = tonumber(fields[7]) or 0  -- modern link layout: id:enchant:gem1-4:suffix:unique
	return id, id .. ':' .. suffix, 'item:' .. payload, tonumber(count) or 1
end

local function Bags(owner, location)
	local Addon, bags = ns.Bagnon, {}
	if location == 'Bank' then
		for _, bag in ipairs(Addon.BankBags or {}) do tinsert(bags, bag) end
	else
		for _, bag in ipairs(Addon.InventoryBags or {}) do
			if (bag == KEYRING_CONTAINER) == (location == 'Keyring') then tinsert(bags, bag) end
		end
	end
	return bags
end

function Catalog:Build()
	local items, characters = {}, {}
	local byKey = {}
	local Owners = ns.Bagnon.Owners
	if not (Owners and Owners.Iterate) then
		self.items, self.characters = items, characters
		return
	end

	for _, owner in Owners:Iterate() do
		if not owner.isguild and owner.cache then
			local character = {
				owner = owner, id = owner.id .. '-' .. owner.realm,
				name = owner.GetDisplayName and owner:GetDisplayName(14) or owner.name,
				plain = owner.name, money = owner.GetMoney and owner:GetMoney() or owner.money,
			}
			tinsert(characters, character)

			local function Add(data, location)
				local id, key, link, count = Parse(data)
				if not id then return end
				local item = byKey[key]
				if not item then
					item = { id = id, key = key, link = link, total = 0, counts = {} }
					byKey[key] = item
					tinsert(items, item)
				end
				item.counts[character] = item.counts[character] or {}
				item.counts[character][location] = (item.counts[character][location] or 0) + count
				item.total = item.total + count
			end

			for _, location in ipairs(LOCATIONS) do
				if location == 'Equipped' then
					for _, data in pairs(owner.cache.equip or {}) do Add(data, location) end
				else
					for _, bag in ipairs(Bags(owner, location)) do
						local info = owner.cache[bag]
						for _, data in pairs(info and info.items or {}) do Add(data, location) end
					end
				end
			end
		end
	end

	self.items, self.characters = items, characters
	self.built = GetTime()
end

--- "Bags: 2 + Bank: 5 = 7" (the per-character tooltip strings Bagshui pre-builds)
function Catalog:LocationText(counts)
	local parts, total = {}, 0
	for _, location in ipairs(LOCATIONS) do
		local n = counts[location]
		if n then
			tinsert(parts, location .. ': ' .. n)
			total = total + n
		end
	end
	if #parts > 1 then
		return table.concat(parts, GRAY .. ' + |r') .. GRAY .. ' = |r' .. WHITE .. total .. '|r', total
	end
	return (parts[1] or ''):gsub('(%d+)$', WHITE .. '%1|r'), total
end

function Catalog:Count(item)
	if not self.filter then return item.total end
	local total = 0
	for character, counts in pairs(item.counts) do
		if character.id == self.filter then
			for _, n in pairs(counts) do total = total + n end
		end
	end
	return total
end


--[[ Window (Catalog:InitUi: ObjectManager with an item list) ]]--

local Window

local function ItemData(item)
	local name, link, quality, _, _, itemType, _, _, _, icon, _, classID = C_Item.GetItemInfo(item.link)
	if not name then
		if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(item.id) end
		local _, typeName, _, _, iconInstant, class = C_Item.GetItemInfoInstant(item.id)
		icon, itemType, classID = iconInstant, typeName, class
	end
	item.name, item.fullLink, item.quality, item.icon = name, link, quality, icon
	item.typeName, item.classID = itemType or (OTHER or 'Other'), classID or 99
	return item
end

local function Matches(item, search)
	if search == '' then return true end
	local ItemSearch = LibStub('ItemSearch-1.3', true)
	if ItemSearch and ItemSearch.Matches and item.fullLink then
		local ok, result = pcall(ItemSearch.Matches, ItemSearch, item.fullLink, search)
		if ok then return result end
	end
	return item.name and strlower(item.name):find(strlower(search), 1, true) and true or false
end

local function Tooltip(tip, entry)
	local item = entry.item
	tip:SetHyperlink(item.fullLink or item.link)
	-- Bagnon's own tooltip counts already list every character
	if ns.Bagnon.sets and ns.Bagnon.sets.countItems then return end
	tip:AddLine(' ')
	local lines = 0
	for _, character in ipairs(Catalog.characters) do
		local counts = item.counts[character]
		if counts and (not Catalog.filter or Catalog.filter == character.id) then
			tip:AddDoubleLine(character.name, (Catalog:LocationText(counts)))
			lines = lines + 1
		end
	end
	if lines > 1 then
		tip:AddDoubleLine('Total', WHITE .. Catalog:Count(item) .. '|r', 1, 0.82, 0)
	end
end

local QUALITY_FIRST = function(a, b)
	if (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) > (b.quality or 0) end
	return strlower(a.name or '') < strlower(b.name or '')
end
local MODES = {
	{ id = 'name', text = 'Sort by Name' },
	{ id = 'quality', text = 'Sort by Quality' },
	{ id = 'count', text = 'Sort by Count' },
	{ id = 'type', text = 'Group by Type' },
	{ id = 'character', text = 'Group by Character' },
}

function Catalog:Entries()
	local search = strtrim(self.search or '')
	local visible = {}
	for _, item in ipairs(self.items) do
		ItemData(item)
		if self:Count(item) > 0 and Matches(item, search) then tinsert(visible, item) end
	end

	local function Entry(item, count)
		local color = item.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[item.quality]
		return {
			id = item.key, item = item, icon = item.icon,
			cols = { item.name or (RETRIEVING_ITEM_INFO or 'Loading…'), count or self:Count(item) },
			color = color and { color.r, color.g, color.b } or nil,
			tooltip = Tooltip,
		}
	end

	local entries = {}
	local mode = self.mode
	if mode == 'character' then
		for _, character in ipairs(self.characters) do
			if not self.filter or self.filter == character.id then
				local list = {}
				for _, item in ipairs(visible) do
					if item.counts[character] then tinsert(list, item) end
				end
				if #list > 0 then
					sort(list, function(a, b) return strlower(a.name or '') < strlower(b.name or '') end)
					tinsert(entries, { header = true, cols = { character.name, '' } })
					for _, item in ipairs(list) do
						local _, n = self:LocationText(item.counts[character])
						local entry = Entry(item, n)
						entry.id = character.id .. '/' .. item.key
						tinsert(entries, entry)
					end
				end
			end
		end
		return entries
	end

	if mode == 'type' then
		sort(visible, function(a, b)
			if a.classID ~= b.classID then return a.classID < b.classID end
			return strlower(a.name or '') < strlower(b.name or '')
		end)
		local last
		for _, item in ipairs(visible) do
			if item.typeName ~= last then
				last = item.typeName
				tinsert(entries, { header = true, cols = { last, '' } })
			end
			tinsert(entries, Entry(item))
		end
		return entries
	end

	if mode == 'quality' then
		sort(visible, QUALITY_FIRST)
	elseif mode == 'count' then
		sort(visible, function(a, b)
			local ca, cb = self:Count(a), self:Count(b)
			if ca ~= cb then return ca > cb end
			return strlower(a.name or '') < strlower(b.name or '')
		end)
	else
		sort(visible, function(a, b) return strlower(a.name or '') < strlower(b.name or '') end)
	end
	for _, item in ipairs(visible) do tinsert(entries, Entry(item)) end
	return entries
end

local function CharacterMenu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:SetTag('BAGNON_BAGSHUI_CATALOG_CHARACTERS')
		root:CreateTitle('Displaying inventory from:')
		root:CreateRadio('All Characters', function() return Catalog.filter == nil end, function()
			Catalog.filter = nil
			Catalog:Refresh()
		end)
		for _, character in ipairs(Catalog.characters) do
			root:CreateRadio(character.name, function() return Catalog.filter == character.id end, function()
				Catalog.filter = character.id
				Catalog:Refresh()
			end)
		end
	end)
end

local function ModeMenu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:SetTag('BAGNON_BAGSHUI_CATALOG_MODE')
		for _, mode in ipairs(MODES) do
			root:CreateRadio(mode.text, function() return Catalog.mode == mode.id end, function()
				Catalog.mode = mode.id
				if ns.db then ns.db.catalogMode = mode.id end
				Catalog:Refresh()
			end)
		end
	end)
end

local function BuildWindow()
	Window = UI:Window('Catalog', 'Bagshui Catalog', 420, 660)
	Window.title:SetText('Bagshui Catalog')
	Window.logo:SetTexture(UI.Icon('Catalog'))
	local c = Window.content

	Window.search = CreateFrame('EditBox', nil, c, 'BackdropTemplate')
	Window.search:SetSize(250, 20)
	UI:SetBox(Window.search)
	Window.search:SetAutoFocus(false)
	Window.search:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
	Window.search:SetTextInsets(22, 20, 2, 2)
	Window.search:SetPoint('TOPLEFT', 0, 0)
	local icon = Window.search:CreateTexture(nil, 'OVERLAY')
	icon:SetSize(12, 12)
	icon:SetPoint('LEFT', 6, 0)
	icon:SetTexture(UI.Icon('Search'))
	icon:SetVertexColor(ns.COLOR.YELLOW[1], ns.COLOR.YELLOW[2], ns.COLOR.YELLOW[3])
	Window.placeholder = UI:Text(Window.search, 'Search Account-Wide Inventory', 'GameFontDisableSmall')
	Window.placeholder:SetPoint('LEFT', 22, 0)
	Window.clear = UI:IconButton(Window.search, 'UI\\Clear', function()
		Window.search:SetText('')
		Window.search:ClearFocus()
		Catalog.search = ''
		Catalog:Refresh()
	end, CLEAR or 'Clear', nil, 12)
	Window.clear:SetPoint('RIGHT', -5, 0)
	Window.search:SetScript('OnEscapePressed', Window.search.ClearFocus)
	Window.search:SetScript('OnEnterPressed', Window.search.ClearFocus)
	Window.search:SetScript('OnTextChanged', function(e)
		local text = e:GetText() or ''
		Window.placeholder:SetShown(text == '')
		Window.clear:SetShown(text ~= '')
		if text ~= Catalog.search then
			Catalog.search = text
			Catalog:Refresh()
		end
	end)

	Window.character = UI:IconButton(c, 'CharacterRobed', function(b) CharacterMenu(b) end, function()
		return 'Characters'
	end, function(tip)
		tip:AddLine('Displaying inventory from:', 1, 0.82, 0)
		for _, character in ipairs(Catalog.characters) do
			tip:AddDoubleLine(character.name, character.money and GetMoneyString and GetMoneyString(character.money, true) or '')
		end
		tip:AddLine(' ')
		tip:AddLine('Click to show one character. Bank contents update when you close the bank.', 0.7, 0.7, 0.7, true)
	end)
	Window.character:SetPoint('TOPRIGHT', -2, -2)
	Window.mode = UI:IconButton(c, 'SortOrder', function(b) ModeMenu(b) end, 'Sort and Group')
	Window.mode:SetPoint('RIGHT', Window.character, 'LEFT', -UI.SPACING, 0)

	Window.list = UI:List(c, 400, 560, {
		icons = true, rowHeight = 18, headers = true,
		columns = { { title = 'Item', width = 0.8, sortable = false }, { title = 'Count', width = 0.2, justify = 'RIGHT', sortable = false } },
		onClick = function(row, entry, mouse)
			local link = entry.item and (entry.item.fullLink or select(2, C_Item.GetItemInfo(entry.item.link)))
			if link and IsModifiedClick and (IsModifiedClick('CHATLINK') or IsModifiedClick('DRESSUP')) then
				HandleModifiedItemClick(link)
				return true
			end
		end,
	})
	Window.list:SetPoint('TOPLEFT', Window.search, 'BOTTOMLEFT', 0, -6)
	Window.list.sortColumn = nil

	Window.status = UI:Text(c, '', 'GameFontDisableSmall')
	Window.status:SetPoint('TOPLEFT', Window.list, 'BOTTOMLEFT', 0, -4)
	Window.status:SetPoint('RIGHT', c, 'RIGHT', 0, 0)

	local events = CreateFrame('Frame', nil, Window)
	events:SetScript('OnEvent', function(_, event)
		if event == 'GET_ITEM_INFO_RECEIVED' then
			if not Window.infoTimer then
				Window.infoTimer = true
				C_Timer.After(0.3, function()
					Window.infoTimer = nil
					if Window:IsShown() then Catalog:Refresh(true) end
				end)
			end
		elseif not Window.bagTimer then
			Window.bagTimer = true
			C_Timer.After(0.75, function()  -- BAGSHUI_CATALOG_SHOULD_UPDATE delay
				Window.bagTimer = nil
				if Window:IsShown() then Catalog:Refresh() end
			end)
		end
	end)
	Window:HookScript('OnShow', function()
		events:RegisterEvent('GET_ITEM_INFO_RECEIVED')
		events:RegisterEvent('BAG_UPDATE_DELAYED')
		events:RegisterEvent('PLAYER_EQUIPMENT_CHANGED')
		events:RegisterEvent('BANKFRAME_CLOSED')
		Catalog:Refresh()
		ns:ForActiveFrames(function(frame) ns:UpdateChrome(frame) end)
	end)
	Window:HookScript('OnHide', function()
		events:UnregisterAllEvents()
		ns:ForActiveFrames(function(frame) ns:UpdateChrome(frame) end)
	end)
	ns.CatalogWindow = Window
end

function Catalog:Refresh(keepIndex)
	if not Window then return end
	if not keepIndex then self:Build() end
	Window.list:SetEntries(self:Entries(), false)
	local shown, total = 0, 0
	for _, entry in ipairs(Window.list.entries) do
		if not entry.header then shown = shown + 1 end
	end
	total = #self.items
	Window.status:SetText(format('%d of %d items, %d characters%s', shown, total, #self.characters,
		self.filter and ' (filtered)' or ''))
	UI:SetIconChecked(Window.character, self.filter ~= nil)
end

function ns:OpenCatalog(search)
	if not Window then BuildWindow() end
	Catalog.mode = (self.db and self.db.catalogMode) or Catalog.mode
	Window:Show()
	Window:Raise()
	if type(search) == 'string' then
		Window.search:SetText(search)
		Window.search:SetFocus()
	end
end

function ns:IsCatalogShown()
	return Window and Window:IsShown() or false
end

-- toolbar button / main menu (Inventory "Catalog" toolbar item)
function ns:ToggleCatalog()
	if Window and Window:IsShown() then
		Window:Hide()
	else
		self:OpenCatalog()
	end
end

ns:AddSetting('general', {
	type = 'button', label = L.Catalog .. '…', tip = 'Account-wide inventory: every item on every character.', apply = 'none',
	set = function() ns:OpenCatalog() end,
})
