--[[
	Bagnon_Bagshui: Categories manager and editor
	Port of Bagshui Components/Categories.Ui.lua on top of the ObjectManager/ObjectEditor pattern:
	a list of built-in and custom categories (Name, Seq., Source, Used) with New / Duplicate / Edit /
	Delete / Reset, and an editor for name, sort name, sequence, class, rule expression (validated with
	Rules:Compile plus a dry run) and the directly assigned item list.

	Built-ins can't be deleted; editing one stores an override that Reset removes.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local UI, L = ns.UI, ns.L
local ORANGE, GREEN, GRAY = { 1, 0.6, 0 }, { 0.2, 0.9, 0.3 }, '|cff808080'
local CLASSES = { 'DRUID', 'HUNTER', 'MAGE', 'PALADIN', 'PRIEST', 'ROGUE', 'SHAMAN', 'WARLOCK', 'WARRIOR' }

-- Example calls inserted by the Add Rule Function menu (Config/RuleFunctionTemplates.lua)
local TEMPLATES = {
	ActiveQuest = 'ActiveQuest()', Bag = 'Bag(1)', BagType = 'BagType("Herb Bag")', BindsOnEquip = 'BindsOnEquip()',
	CharacterLevelRange = 'CharacterLevelRange(5)', Count = 'Count(1, 20)', EmptySlot = 'EmptySlot()',
	EquipLocation = 'EquipLocation("INVTYPE_FINGER")', Equipped = 'Equipped()', Id = 'Id(6948)', Junk = 'Junk()',
	MinLevel = 'MinLevel(1, 60)', Name = 'Name("Potion")', NameExact = 'NameExact("Hearthstone")', Quality = 'Quality(2)',
	RequiresClass = 'RequiresClass("Mage")', Soulbound = 'Soulbound()', Stacks = 'Stacks()', Subtype = 'Subtype("Potion")',
	Tooltip = 'Tooltip("Use:")', Type = 'Type("Consumable")', PeriodicTable = 'PeriodicTable("Misc.Bag")',
}

local function ClassName(class)
	return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class:sub(1, 1) .. class:sub(2):lower()
end

local function ItemInfo(itemID)
	local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(itemID)
	if not name then
		if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
		icon = select(5, C_Item.GetItemInfoInstant(itemID))
	end
	return name, icon, quality
end

local function ParseItemID(text)
	text = strtrim(text or '')
	return tonumber(text) or tonumber(text:match('item:(%d+)'))
end


--[[ Rule validation (BsRules:Validate) ]]--

-- An item that every rule function can be run against without touching the game API
local TEST_ITEM = {
	emptySlot = 0, id = 6948, name = 'Hearthstone', type = 'Miscellaneous', subtype = 'Junk', quality = 1, count = 1,
	maxStackCount = 1, minLevel = 0, bagNum = 0, slotNum = 1, bagType = 'Bag', equipLocation = '', cached = true,
	tooltip = '', frameId = 'inventory', classID = 15, subClassID = 0,
}
local KEYWORDS = { ['and'] = true, ['or'] = true, ['not'] = true, ['true'] = true, ['false'] = true, ['nil'] = true }

--- Returns true, or false plus an error message.
function ns:ValidateRule(rule)
	rule = strtrim(rule or '')
	if rule == '' or rule == '*' then return true end
	local fn, err = self.Rules:Compile(rule)
	if not fn then
		return false, (tostring(err or 'syntax error'):gsub('^%[string ".-"%]:%d+: ', ''))
	end
	-- every name must resolve, even ones a short-circuit would skip (fields after "." are not names)
	local stripped = rule:gsub('"[^"]*"', '""'):gsub("'[^']*'", "''")
	for pos, name in stripped:gmatch('()([%a_][%w_]*)') do
		local prev = pos > 1 and stripped:sub(pos - 1, pos - 1) or ''
		if not KEYWORDS[name] and not prev:match('[%.:%w_]') then
			local _, nameErr = self.Rules:Match(name .. ' ~= nil', TEST_ITEM)
			if nameErr then
				return false, (tostring(nameErr):gsub('^.-:%d+: ', ''))
			end
		end
	end
	local _, runErr = self.Rules:Match(rule, TEST_ITEM)
	if runErr then
		return false, (tostring(runErr):gsub('^.-:%d+: ', ''))
	end
	return true
end


--[[ Manager ]]--

local Manager

local function SourceText(id)
	if not ns:IsBuiltinCategory(id) then return 'Custom' end
	return ns:IsCategoryModified(id) and 'Modified' or 'Built-in'
end

local function CategoryTooltip(tip, entry)
	local id = entry.id
	local category = ns:GetCategory(id)
	if not category then return end
	tip:AddLine(ns:CategoryName(id), 1, 1, 1)
	tip:AddDoubleLine('ID', tostring(id), 0.6, 0.6, 0.6, 0.8, 0.8, 0.8)
	tip:AddDoubleLine('Sequence', tostring(category.sequence or ns.DEFAULT_SEQUENCE), 0.6, 0.6, 0.6, 0.8, 0.8, 0.8)
	if category.classes then
		tip:AddLine('Class category', 0.6, 0.6, 0.6)
	elseif category.rule and category.rule ~= '' then
		tip:AddLine(' ')
		tip:AddLine(category.rule, 0.8, 0.8, 0.8, true)
	end
	if type(category.list) == 'table' and #category.list > 0 then
		tip:AddLine(format('%d directly assigned item(s)', #category.list), 0.6, 0.6, 0.6)
	end
	local err = ns.ruleErrors and ns.ruleErrors[id]
	if err then
		tip:AddLine(' ')
		tip:AddLine('Rule error: ' .. err, ORANGE[1], ORANGE[2], ORANGE[3], true)
	end
	local uses = ns:CategoryUses(id)
	tip:AddLine(' ')
	if #uses > 0 then
		tip:AddLine('Used in:', 1, 0.82, 0)
		for _, use in ipairs(uses) do tip:AddLine(use, 0.9, 0.9, 0.9) end
	else
		tip:AddLine('Not assigned to any group', 0.6, 0.6, 0.6)
	end
end

local function Entries()
	local entries = {}
	for _, id in ipairs(ns:ManagedCategoryIds()) do
		local category = ns:GetCategory(id)
		local name = ns:CategoryName(id)
		local err = ns.ruleErrors and ns.ruleErrors[id]
		local used = #ns:CategoryUses(id) > 0
		local source = SourceText(id)
		local seq = category.sequence or ns.DEFAULT_SEQUENCE
		tinsert(entries, {
			id = id,
			cols = { name .. (err and ' |cffff9900<!>|r' or ''), seq, source, used and 'Yes' or '' },
			sort = { strlower(name), seq, source, used and 1 or 0 },
			color = source == 'Custom' and { 0.75, 1, 0.75 } or (source == 'Modified' and { 1, 0.9, 0.6 }) or nil,
			tooltip = CategoryTooltip,
		})
	end
	return entries
end

local function NewMenu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:SetTag('BAGNON_BAGSHUI_NEW_CATEGORY')
		root:CreateButton(L.Category, function() ns:EditCategory(nil, { name = '', sequence = ns.DEFAULT_SEQUENCE, rule = '', list = {} }) end)
		root:CreateButton('Class Category', function() ns:EditCategory(nil, { name = '', sequence = ns.DEFAULT_SEQUENCE, classes = {} }) end)
	end)
end

local function BuildManager()
	Manager = UI:Manager({
		key = 'Categories', title = 'Bagshui Categories', width = 500, height = 580, footerHeight = 18,
		columns = {
			{ title = 'Name', width = 0.6 },
			{ title = 'Seq.', width = 0.1, justify = 'RIGHT' },
			{ title = 'Source', width = 0.18 },
			{ title = 'Used', width = 0.12 },
		},
		entries = Entries,
		onDoubleClick = function(entry) ns:EditCategory(entry.id) end,
		buttons = {
			{ icon = 'Add', title = 'New', tip = 'Create a category or class category.', onClick = function(_, button) NewMenu(button) end },
			{ icon = 'Duplicate', title = 'Duplicate', enabled = function(e) return e end,
			  onClick = function(e)
				local id = ns:DuplicateCategory(e.id)
				if id then Manager:Update(id); ns:EditCategory(id) end
			  end },
			{ icon = 'Edit', title = 'Edit', enabled = function(e) return e end, onClick = function(e) ns:EditCategory(e.id) end },
			{ icon = 'Delete', title = 'Delete', tip = 'Built-in categories can be reset instead.',
			  enabled = function(e) return e and not ns:IsBuiltinCategory(e.id) end,
			  onClick = function(e)
				ns:Confirm(format('Delete the category "%s"?|nThis can\'t be undone.', ns:CategoryName(e.id)), function()
					ns:DeleteCategory(e.id)
					Manager:Update()
				end, L.Delete)
			  end },
			{ icon = 'Replace', title = 'Reset to Default', tip = 'Undo your changes to a built-in category.',
			  enabled = function(e) return e and ns:IsCategoryModified(e.id) end,
			  onClick = function(e)
				ns:Confirm(format('Reset "%s" to Bagshui\'s definition?', ns:CategoryName(e.id)), function()
					ns:ResetCategory(e.id)
					Manager:Update(e.id)
				end)
			  end },
			{ icon = 'Share', title = 'Share', tip = 'Export this category as text.', gap = true,
			  enabled = function(e) return e and not ns:IsBuiltinCategory(e.id) end,
			  onClick = function(e) if ns.OpenShare then ns:OpenShare('Category', e.id) end end },
			{ icon = 'Import', title = 'Import', onClick = function() if ns.OpenImport then ns:OpenImport() end end },
		},
	})
	Manager.hint = UI:Text(Manager.footer, 'Double-click to edit. Categories are tested lowest sequence first; the first match wins.', 'GameFontDisableSmall')
	Manager.hint:SetPoint('LEFT', 0, 0)
	Manager.hint:SetPoint('RIGHT', 0, 0)
	ns.CategoryManager = Manager
end

function ns:OpenCategories(selectId)
	if not Manager then BuildManager() end
	Manager:Show()
	Manager:Raise()
	Manager:Update(selectId)
end

function ns:ToggleCategories()
	if Manager and Manager:IsShown() then Manager:Hide() else self:OpenCategories() end
end

function ns:OnCategoriesChanged()
	if Manager and Manager:IsShown() then Manager:Update() end
end

ns:AddSetting('general', {
	type = 'button', label = L.Categories .. '…', tip = 'Create and edit categories and their rules.', apply = 'none',
	set = function() ns:OpenCategories() end,
})


--[[ Editor (ObjectEditor) ]]--

local Editor
local LABEL_WIDTH = 110

local function Label(parent, text, y)
	local fs = UI:Text(parent, text, 'GameFontNormalSmall')
	fs:SetPoint('TOPLEFT', 0, -y - 4)
	fs:SetWidth(LABEL_WIDTH - 6)
	return fs
end

-- Storage for rule and list: the category, or the selected class of a class category
local function Target()
	local data = Editor.data
	if data.classes then
		data.classes[Editor.class] = data.classes[Editor.class] or {}
		return data.classes[Editor.class]
	end
	return data
end

local function InsertRuleFunction(code)
	local edit = Editor.rule.edit
	local text = edit:GetText() or ''
	if strtrim(text) ~= '' then
		if not (text:find('%s+or%s*$') or text:find('%s+and%s*$')) then
			text = text .. ' or'
		end
		if not text:find('%s$') then text = text .. ' ' end
	end
	edit:SetText(text .. code)
	Target().rule = edit:GetText()
	Editor:Validate()
	edit:SetFocus()
end

local function RuleFunctionMenu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:SetTag('BAGNON_BAGSHUI_RULE_FUNCTIONS')
		root:CreateTitle('Add Rule Function')
		local names = {}
		for name in pairs(ns.Rules.functions) do tinsert(names, name) end
		sort(names)
		for _, name in ipairs(names) do
			local code = TEMPLATES[name] or (name .. '()')
			root:CreateButton(code, function() InsertRuleFunction(code) end)
		end
		root:CreateDivider()
		root:CreateTitle(GRAY .. 'Combine with and / or / not and parentheses.|r')
		root:CreateTitle(GRAY .. 'Wrap text in /slashes/ for Lua patterns.|r')
	end)
end

local function ItemEntries()
	local entries = {}
	for _, item in ipairs(Editor.items) do
		local name, icon, quality = ItemInfo(item.id)
		local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		tinsert(entries, {
			id = item.id, icon = icon,
			cols = { name or ('item:' .. item.id), item.assigned and ('|cff9ad0ff' .. item.id .. '|r') or item.id },
			sort = { strlower(name or ''), item.id },
			color = color and { color.r, color.g, color.b } or nil,
			tooltip = function(tip)
				tip:SetHyperlink('item:' .. item.id)
				if item.assigned then
					tip:AddLine(' ')
					tip:AddLine('Directly assigned (wins over every rule)', 0.6, 0.8, 1)
				end
			end,
		})
	end
	return entries
end

local function AddItem(itemID)
	if not itemID or itemID <= 0 then return end
	for _, item in ipairs(Editor.items) do
		if item.id == itemID then
			Editor.itemList:Select(itemID)
			Editor.itemList:ScrollTo(itemID)
			return
		end
	end
	-- built-in categories keep their own list; new items become direct assignments
	tinsert(Editor.items, { id = itemID, assigned = not Editor.data.classes and (Editor.isBuiltin or nil) or nil, new = true })
	Editor:RefreshItems()
	Editor.itemList:Select(itemID)
	Editor.itemList:ScrollTo(itemID)
end

local function CursorItem()
	local kind, itemID = GetCursorInfo()
	if kind == 'item' then
		ClearCursor()
		return tonumber(itemID)
	end
end

local function BuildEditor()
	Editor = UI:Window('CategoryEditor', 'Category Editor', 540, 610)
	local c = Editor.content
	local fieldWidth = 520 - LABEL_WIDTH
	local y = 0

	Label(c, 'Name', y)
	Editor.name = UI:EditBox(c, 260, function(text) Editor.data.name = text; Editor:UpdateState() end)
	Editor.name:SetPoint('TOPLEFT', LABEL_WIDTH, -y)
	y = y + 26

	Label(c, 'Name (Sort By)', y)
	Editor.nameSort = UI:EditBox(c, 260, function(text) Editor.data.nameSort = text ~= '' and text or nil end)
	Editor.nameSort:SetPoint('TOPLEFT', LABEL_WIDTH, -y)
	UI:Tooltip(Editor.nameSort, 'Name (Sort By)', 'Override the name used by sort orders without changing how it is displayed.')
	y = y + 26

	Label(c, 'Sequence', y)
	Editor.sequence = UI:EditBox(c, 60, function(text) Editor.data.sequence = tonumber(text) end, true)
	Editor.sequence:SetMaxLetters(3)
	Editor.sequence:SetPoint('TOPLEFT', LABEL_WIDTH, -y)
	local seqHint = UI:Text(c, '0 = tested first, 100 = last', 'GameFontDisableSmall')
	seqHint:SetPoint('LEFT', Editor.sequence, 'RIGHT', 8, 0)
	y = y + 26

	Editor.classLabel = Label(c, 'Class', y)
	Editor.classDrop = UI:Dropdown(c, nil, 160, function() return Editor.class and ClassName(Editor.class) or '' end, function(root)
		for _, class in ipairs(CLASSES) do
			root:CreateRadio(ClassName(class), function() return Editor.class == class end, function()
				Editor:StoreTarget()
				Editor.class = class
				Editor:LoadTarget()
			end)
		end
	end)
	Editor.classDrop:SetPoint('TOPLEFT', LABEL_WIDTH, -y)
	Editor.classY = y
	y = y + 26
	Editor.ruleTop = y

	-- rule (ScrollableEditBox) with Add Rule Function and validation buttons
	Editor.ruleLabel = UI:Text(c, 'Rule', 'GameFontNormalSmall')
	Editor.rule = UI:MultiLineEdit(c, fieldWidth, 120, function(text)
		Target().rule = text
		Editor.dirtyRule = true
	end)
	Editor.rule.edit:HookScript('OnEditFocusLost', function() Editor:Validate() end)
	Editor.addFunction = UI:IconButton(c, 'RuleFunction', function(b) RuleFunctionMenu(b) end, 'Add Rule Function')
	Editor.validate = UI:IconButton(c, 'Compile', function() Editor:Validate(true) end, 'Validate rule')
	Editor.ruleStatus = UI:Text(c, '', 'GameFontHighlightSmall')
	Editor.ruleStatus:SetWidth(fieldWidth)
	Editor.ruleStatus:SetWordWrap(true)

	-- directly assigned items (ItemList widget)
	Editor.listLabel = UI:Text(c, 'Directly Assigned', 'GameFontNormalSmall')
	UI:Tooltip(Editor.listLabel, 'Directly Assigned', 'Items that always belong to this category. Drop an item on the list, or type an item ID or paste a link.')
	Editor.itemList = UI:List(c, fieldWidth, 150, {
		icons = true, rowHeight = 18,
		columns = { { width = 0.78 }, { width = 0.22, justify = 'RIGHT' } },
		onClick = function(_, _, mouse)
			local itemID = CursorItem()
			if itemID then AddItem(itemID) return true end
		end,
		onSelect = function() Editor:UpdateState() end,
		rowInit = function(row)
			row:SetScript('OnReceiveDrag', function() AddItem(CursorItem()) end)
		end,
	})
	Editor.itemList:SetScript('OnReceiveDrag', function() AddItem(CursorItem()) end)
	Editor.itemList:SetScript('OnMouseUp', function() AddItem(CursorItem()) end)
	Editor.itemList.sortColumn = 1

	Editor.addBox = UI:EditBox(c, 160)
	Editor.addBox:SetScript('OnEnterPressed', function(e)
		AddItem(ParseItemID(e:GetText()))
		e:SetText('')
	end)
	Editor.addBox:SetScript('OnReceiveDrag', function() AddItem(CursorItem()) end)
	UI:Tooltip(Editor.addBox, 'Add Item', 'Type an item ID, or Shift+click an item while this box has focus, then press Enter.')
	Editor.addButton = UI:Button(c, 'Add', 60, function()
		AddItem(ParseItemID(Editor.addBox:GetText()))
		Editor.addBox:SetText('')
	end)
	Editor.removeButton = UI:Button(c, 'Remove', 70, function()
		local selected = Editor.itemList:Selected()
		if not selected then return end
		for i, item in ipairs(Editor.items) do
			if item.id == selected.id then tremove(Editor.items, i) break end
		end
		Editor:RefreshItems()
	end)

	Editor.uses = UI:Text(c, '', 'GameFontHighlightSmall')
	Editor.uses:SetWidth(520)
	Editor.uses:SetWordWrap(true)

	Editor.save = UI:Button(c, 'Save', 90, function() Editor:Save() end)
	Editor.save:SetPoint('BOTTOMRIGHT', 0, 0)
	Editor.cancel = UI:Button(c, CANCEL, 90, function() Editor:Hide() end)
	Editor.cancel:SetPoint('RIGHT', Editor.save, 'LEFT', -UI.SPACING, 0)
	Editor.reset = UI:Button(c, 'Reset to Default', 120, function()
		ns:Confirm(format('Reset "%s" to Bagshui\'s definition?', ns:CategoryName(Editor.id)), function()
			ns:ResetCategory(Editor.id)
			ns:EditCategory(Editor.id)
		end)
	end)
	Editor.reset:SetPoint('BOTTOMLEFT', 0, 0)

	-- Shift+click an item while the add box has focus (ChatEdit_InsertLink)
	local function Insert(link)
		if Editor:IsShown() and Editor.addBox:HasFocus() and type(link) == 'string' then
			local itemID = ParseItemID(link)
			if itemID then
				Editor.addBox:SetText(tostring(itemID))
				return true
			end
		end
	end
	if ChatFrameUtil and ChatFrameUtil.InsertLink then
		hooksecurefunc(ChatFrameUtil, 'InsertLink', Insert)
	elseif ChatEdit_InsertLink then
		hooksecurefunc('ChatEdit_InsertLink', Insert)
	end

	local events = CreateFrame('Frame', nil, Editor)
	events:SetScript('OnEvent', function()
		if Editor:IsShown() and not Editor.itemTimer then
			Editor.itemTimer = true
			C_Timer.After(0.2, function()
				Editor.itemTimer = nil
				Editor:RefreshItems(true)
			end)
		end
	end)
	Editor:HookScript('OnShow', function() events:RegisterEvent('GET_ITEM_INFO_RECEIVED') end)
	Editor:HookScript('OnHide', function() events:UnregisterAllEvents() end)

	function Editor:Layout()
		local c = self.content
		local y = self.data.classes and self.ruleTop or self.classY
		self.classLabel:SetShown(self.data.classes and true or false)
		self.classDrop:SetShown(self.data.classes and true or false)

		self.ruleLabel:ClearAllPoints()
		self.ruleLabel:SetPoint('TOPLEFT', 0, -y - 4)
		self.rule:ClearAllPoints()
		self.rule:SetPoint('TOPLEFT', LABEL_WIDTH, -y)
		self.addFunction:ClearAllPoints()
		self.addFunction:SetPoint('TOPRIGHT', self.rule, 'TOPLEFT', -8, -20)
		self.validate:ClearAllPoints()
		self.validate:SetPoint('TOP', self.addFunction, 'BOTTOM', 0, -UI.SPACING)
		self.ruleStatus:ClearAllPoints()
		self.ruleStatus:SetPoint('TOPLEFT', self.rule, 'BOTTOMLEFT', 2, -4)
		y = y + 120 + 34

		self.listLabel:ClearAllPoints()
		self.listLabel:SetPoint('TOPLEFT', 0, -y - 4)
		self.itemList:ClearAllPoints()
		self.itemList:SetPoint('TOPLEFT', LABEL_WIDTH, -y)
		y = y + 150 + 4
		self.addBox:ClearAllPoints()
		self.addBox:SetPoint('TOPLEFT', LABEL_WIDTH, -y)
		self.addButton:ClearAllPoints()
		self.addButton:SetPoint('LEFT', self.addBox, 'RIGHT', 6, 0)
		self.removeButton:ClearAllPoints()
		self.removeButton:SetPoint('TOPRIGHT', self.itemList, 'BOTTOMRIGHT', 0, -4)
		y = y + 30
		self.uses:ClearAllPoints()
		self.uses:SetPoint('TOPLEFT', 0, -y)
	end

	-- class categories: keep the selected class's item list when switching class
	function Editor:StoreTarget()
		if not self.data.classes then return end
		local list = {}
		for _, item in ipairs(self.items or {}) do tinsert(list, item.id) end
		Target().list = list
	end

	function Editor:LoadTarget()
		local target = Target()
		self.rule:SetText(target.rule or '')
		self.items = {}
		local seen = {}
		for _, itemID in ipairs(type(target.list) == 'table' and target.list or {}) do
			if not seen[itemID] then
				seen[itemID] = true
				tinsert(self.items, { id = itemID })
			end
		end
		-- edit mode assignments to this category (not class-specific)
		if self.id and not self.data.classes then
			for itemID, assigned in pairs(ns.db.assignments) do
				if assigned == self.id and not seen[itemID] then
					seen[itemID] = true
					tinsert(self.items, { id = itemID, assigned = self.isBuiltin or nil })
				end
			end
		end
		self.classDrop:Refresh()
		self:RefreshItems()
		self:Validate()
	end

	function Editor:RefreshItems(keepScroll)
		self.itemList:SetEntries(ItemEntries())
		self:UpdateState()
	end

	function Editor:Validate(force)
		local rule = strtrim(Target().rule or '')
		if rule == '' then
			UI:SetIcon(self.validate, 'Compile')
			self.validate:SetEnabled(false)
			self.ruleStatus:SetText(GRAY .. 'No rule: only directly assigned items match.|r')
			self.ruleValid = true
			return true
		end
		self.validate:SetEnabled(true)
		local ok, err = ns:ValidateRule(rule)
		self.ruleValid = ok
		if ok then
			UI:SetIcon(self.validate, 'Check', GREEN)
			self.ruleStatus:SetText('|cff33e64dRule is valid.|r')
		else
			UI:SetIcon(self.validate, 'Exclamation', ORANGE)
			self.ruleStatus:SetText('|cffff9900Rule validation error:|r ' .. tostring(err))
		end
		self:UpdateState()
		return ok
	end

	function Editor:UpdateState()
		local name = strtrim(self.data.name or '')
		self.save:SetEnabled(name ~= '')
		self.removeButton:SetEnabled(self.itemList:Selected() and true or false)
		self.reset:SetShown(self.isBuiltin and ns:IsCategoryModified(self.id) or false)
	end

	function Editor:Save()
		local data = self.data
		data.name = strtrim(data.name or '')
		if data.name == '' then return end
		data.sequence = tonumber(self.sequence:GetText()) or ns.DEFAULT_SEQUENCE
		if not self.ruleValid then
			ns:Print(format('saved "%s" with an invalid rule; it will not match until fixed.', data.name))
		end

		-- split the item list into the category's own list and direct assignments
		local target = Target()
		local list, assigned = {}, {}
		for _, item in ipairs(self.items) do
			if item.assigned then assigned[item.id] = true else tinsert(list, item.id) end
		end
		target.list = list

		local id = ns:SaveCategory(self.id, data)
		if not data.classes then
			local custom = not ns:IsBuiltinCategory(id)
			for itemID, current in pairs(ns.db.assignments) do
				if current == id and not assigned[itemID] and not (custom and tContains(list, itemID)) then
					ns.db.assignments[itemID] = nil
				end
			end
			-- custom categories keep list and assignments in step (edit mode AssignItem)
			local toAssign = custom and list or {}
			for itemID in pairs(assigned) do tinsert(toAssign, itemID) end
			for _, itemID in ipairs(toAssign) do
				local previous = ns.db.assignments[itemID]
				if previous ~= id then
					local old = previous and ns.db.customCategories[previous]
					if old and old.list then tDeleteItem(old.list, itemID) end
					ns.db.assignments[itemID] = id
				end
			end
			ns:CategoriesChanged(id)
		end
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		self:Hide()
		if Manager and Manager:IsShown() then Manager:Update(id) end
	end
end

--- Open the editor for `id`, or for a new category from `template`.
function ns:EditCategory(id, template)
	if not Editor then BuildEditor() end
	local data = id and self:CategoryData(id) or CopyTable(template or { name = '', sequence = self.DEFAULT_SEQUENCE, rule = '', list = {} })
	if not data then return end
	Editor.id = id
	Editor.isBuiltin = id and self:IsBuiltinCategory(id) or false
	Editor.data = data
	for _, key in ipairs({ 'rule', 'nameSort' }) do
		if data[key] == false then data[key] = nil end
	end
	if data.list == false then data.list = {} end
	if data.classes then
		local _, class = UnitClass('player')
		Editor.class = class or CLASSES[1]
	else
		Editor.class = nil
	end

	Editor.title:SetText(id and format('Category Editor: %s', self:CategoryName(id)) or ('Category Editor: ' .. L.NewCategory))
	Editor.name:SetText(data.name or '')
	Editor.nameSort:SetText(data.nameSort or '')
	Editor.sequence:SetText(tostring(data.sequence or self.DEFAULT_SEQUENCE))
	Editor:Layout()
	Editor:LoadTarget()

	local uses = id and self:CategoryUses(id) or {}
	Editor.uses:SetText('|cffffd100Used in:|r ' .. (#uses > 0 and table.concat(uses, ', ') or (GRAY .. 'no group (assign it from a group menu in Edit Mode)|r')))
	Editor:UpdateState()
	if Manager and Manager:IsShown() then
		Editor:ClearAllPoints()
		Editor:SetPoint('TOPLEFT', Manager, 'TOPRIGHT', 4, 0)
	end
	Editor:Show()
	Editor:Raise()
	if not id then Editor.name:SetFocus() end
end
