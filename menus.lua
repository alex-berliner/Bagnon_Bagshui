--[[
	Bagnon_Bagshui: menus and toolbar actions
	Port of Bagshui Components/Inventory.Menus.lua (Main, Group and Item menus) and the toolbar actions
	from Inventory.Ui.lua / Inventory.Cache.lua (Organize, Restack, Show Hidden, Highlight Changes),
	built with the modern MenuUtil API.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local L = ns.L

local function Icon(name)
	return ns.IMAGES .. 'Icons\\' .. name
end

-- small yellow icon on the right of a menu row, like Bagshui's menus
local function WithIcon(element, icon)
	element:AddInitializer(function(button)
		local texture = button:AttachTexture()
		texture:SetSize(14, 14)
		texture:SetPoint('RIGHT', -2, 0)
		texture:SetTexture(Icon(icon))
		local c = ns.COLOR.YELLOW
		texture:SetVertexColor(c[1], c[2], c[3])
	end)
	return element
end

local function Title(root, text, color)
	return root:CreateTitle(color and (color .. text .. '|r') or text)
end

local function NotPorted(what)
	ns:Print(format('%s is not available in this port.', what))
end


--[[ Toolbar actions ]]--

function ns:OpenSearch(frame)
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	self.Bagnon.canSearch = true
	self.Bagnon:SendSignal('SEARCH_TOGGLED', frame.id)
end

-- Organize = Bagshui "Resort": re-categorize and re-sort. Right-click runs Bagnon's physical cleanup.
function ns:Organize(frame, mouse)
	if mouse == 'RightButton' then
		if not frame:IsCached() and not InCombatLockdown() then
			frame:SortItems()
		end
		return
	end
	PlaySound(SOUNDKIT.IG_QUEST_LOG_OPEN or 875)
	self:Refresh(true)
end

function ns:ToggleShowHidden(frame)
	local state = self:State(frame)
	state.showHidden = not state.showHidden
	PlaySound(state.showHidden and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
	self:Refresh(false)
end

function ns:ToggleHighlightChanges(frame)
	if IsAltKeyDown() then
		return self:ResetStockState(frame)
	end
	local state = self:State(frame)
	state.highlightChanges = not state.highlightChanges
	PlaySound(state.highlightChanges and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
	self:Refresh(false)
end

function ns:ToggleKeyring(frame)
	self.db.showKeyring = not self.db.showKeyring
	PlaySound(self.db.showKeyring and SOUNDKIT.IG_BACKPACK_OPEN or SOUNDKIT.IG_BACKPACK_CLOSE)
	if frame.id ~= 'inventory' and self.db.showKeyring then
		self.Bagnon.Frames:Show('inventory')
	end
	self:Refresh(false)
end

function ns:ToggleCatalog()
	NotPorted(L.Catalog)
end

function ns:CharacterMenu(frame, mouse)
	if mouse == 'RightButton' then
		return self.Bagnon.Frames:Toggle(frame.id == 'bank' and 'inventory' or 'bank')
	end
	if frame:HasOfflineSelector() then
		local selector = frame:GetWidget('OfflineSelector')
		selector:SetAlpha(0)
		selector:EnableMouse(false)
		selector:OnClick('LeftButton')
	end
end

-- Restack (Inventory:Restack / ProcessRestackQueue): merge partial stacks into the fullest one, one move at a time
function ns:Restack(frame)
	if frame:IsCached() or InCombatLockdown() or self.restacking then return end
	PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
	self.restacking = 0

	local function Step()
		if not self.restacking or self.restacking > 100 or InCombatLockdown() then
			self.restacking = nil
			return
		end
		self.restacking = self.restacking + 1

		local partials = {}
		local locked = false
		for _, bag in ipairs(frame.Bags) do
			if not (bag == KEYRING_CONTAINER and not self.db.showKeyring) and not frame:IsCached(bag) then
				for slot = 1, frame:NumSlots(bag) do
					local info = C_Container.GetContainerItemInfo(bag, slot)
					if info and info.itemID then
						if info.isLocked then locked = true end
						local maxStack = C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(info.itemID) or 1
						if maxStack and info.stackCount < maxStack then
							partials[info.itemID] = partials[info.itemID] or {}
							tinsert(partials[info.itemID], { bag = bag, slot = slot, count = info.stackCount })
						end
					end
				end
			end
		end

		if locked or CursorHasItem() then
			return C_Timer.After(0.2, Step)
		end

		for _, stacks in pairs(partials) do
			if #stacks > 1 then
				sort(stacks, function(a, b) return a.count > b.count end)
				local target, source = stacks[1], stacks[#stacks]
				C_Container.PickupContainerItem(source.bag, source.slot)
				C_Container.PickupContainerItem(target.bag, target.slot)
				if CursorHasItem() then
					C_Container.PickupContainerItem(source.bag, source.slot)
				end
				return C_Timer.After(0.2, Step)
			end
		end
		self.restacking = nil
	end
	Step()
end


--[[ Main menu (Inventory:InitMenus "Main") ]]--

function ns:OpenMainMenu(frame, owner)
	local state = self:State(frame)
	local tb = self:GetChrome(frame).toolbar
	local isBank = frame.id == 'bank'

	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:SetTag('BAGNON_BAGSHUI_MAIN')
		Title(root, 'Bagshui ' .. (isBank and L.Bank or L.Bags), ns.PINK)
		WithIcon(root:CreateCheckbox(L.EditMode, function() return state.editMode end, function()
			ns:SetEditMode(frame, not state.editMode)
		end), 'Edit')
		local settings = WithIcon(root:CreateButton(L.Settings .. '…'), 'Settings')
		ns:AddSettingsMenu(settings, frame)

		Title(root, L.Actions, ns.GOLD)
		WithIcon(root:CreateButton(L.Search, function() ns:OpenSearch(frame) end), 'Search')
		WithIcon(root:CreateButton(L.Organize, function() ns:Organize(frame) end), 'Resort'):SetEnabled(tb.resort:IsEnabled())
		WithIcon(root:CreateButton(L.Restack, function() ns:Restack(frame) end), 'Restack'):SetEnabled(tb.restack:IsEnabled())
		WithIcon(root:CreateCheckbox(L.ShowHidden, function() return state.showHidden end, function() ns:ToggleShowHidden(frame) end), 'Show')
		WithIcon(root:CreateCheckbox(L.HighlightChanges, function() return state.highlightChanges end, function() ns:ToggleHighlightChanges(frame) end), 'HighlightChanges')
		WithIcon(root:CreateButton(L.Character, function() ns:CharacterMenu(frame, 'LeftButton') end), 'CharacterRobed')

		Title(root, L.Manage, ns.GOLD)
		WithIcon(root:CreateButton(L.Categories .. '…', function() NotPorted('The Categories manager') end), 'Category')
		WithIcon(root:CreateButton(L.SortOrders .. '…', function() NotPorted('The Sort Orders manager') end), 'SortOrder')
		WithIcon(root:CreateButton(L.Profiles .. '…', function() NotPorted('Profiles') end), 'Characters')

		Title(root, L.Toggle, ns.GOLD)
		if isBank then
			WithIcon(root:CreateButton(L.Bags, function() ns.Bagnon.Frames:Toggle('inventory') end), 'Bags')
		else
			WithIcon(root:CreateButton(L.Bank, function() ns.Bagnon.Frames:Toggle('bank') end), 'Bank')
		end
		WithIcon(root:CreateCheckbox(L.Keyring, function() return ns.db.showKeyring end, function() ns:ToggleKeyring(frame) end), 'Keyring')
		WithIcon(root:CreateButton(L.Catalog, function() ns:ToggleCatalog() end), 'Catalog'):SetEnabled(false)
	end)
end

function ns:AddSettingsMenu(root, frame)
	local s = self.db.settings
	local function Changed()
		ns:Refresh(true)
	end

	local columnsKey = frame.id == 'bank' and 'windowMaxColumnsBank' or 'windowMaxColumns'
	local columns = root:CreateButton('Maximum Columns')
	for n = 8, 24 do
		columns:CreateRadio(tostring(n), function() return s[columnsKey] == n end, function() s[columnsKey] = n; Changed() end)
	end

	local size = root:CreateButton('Item Size')
	for _, n in ipairs({ 28, 30, 32, 35, 37, 40 }) do
		size:CreateRadio(tostring(n), function() return s.itemSize == n end, function() s.itemSize = n; Changed() end)
	end

	local order = root:CreateButton('Default Sort Order')
	for _, sortOrder in ipairs(self.SORT_ORDERS) do
		order:CreateRadio(sortOrder.name, function() return s.defaultSortOrder == sortOrder.id end, function()
			s.defaultSortOrder = sortOrder.id; Changed()
		end)
	end

	root:CreateCheckbox('Stack Empty Slots', function() return s.stackEmptySlots end, function() s.stackEmptySlots = not s.stackEmptySlots; Changed() end)
	root:CreateCheckbox('Show Group Labels', function() return s.showGroupLabels end, function() s.showGroupLabels = not s.showGroupLabels; Changed() end)
	root:CreateCheckbox('Active Quest Badges', function() return s.itemActiveQuestBadges end, function() s.itemActiveQuestBadges = not s.itemActiveQuestBadges; Changed() end)
	root:CreateCheckbox(L.Setting_itemUsableColors, function() return s.itemUsableColors end, function() s.itemUsableColors = not s.itemUsableColors; Changed() end)
	local forced = s.colorblindMode and (LIGHTYELLOW_FONT_COLOR_CODE .. ' √|r') or ''  -- on because of Colorblind Mode
	root:CreateCheckbox(L.Setting_itemUsableBadges .. forced, function() return s.itemUsableBadges end, function() s.itemUsableBadges = not s.itemUsableBadges; Changed() end)
	root:CreateCheckbox(L.Setting_itemQualityBadges .. forced, function() return s.itemQualityBadges end, function() s.itemQualityBadges = not s.itemQualityBadges; Changed() end)
	root:CreateCheckbox(L.Setting_colorblindMode, function() return s.colorblindMode end, function() s.colorblindMode = not s.colorblindMode; Changed() end)
	root:CreateCheckbox('Hearthstone in Footer', function() return s.hearthInFooter end, function() s.hearthInFooter = not s.hearthInFooter; Changed() end)
	root:CreateCheckbox('Use Bagshui for the Bank', function() return s.bank end, function() s.bank = not s.bank; ns:ApplyEnabled() end)
	root:CreateDivider()
	root:CreateButton('Reset Structure', function() ns:ResetStructure(frame.id); Changed() end)
end


--[[ Group menu (Inventory:InitMenus "Group") ]]--

function ns:OpenGroupMenu(frame, widget)
	local group = widget.group
	MenuUtil.CreateContextMenu(widget, function(_, root)
		root:SetTag('BAGNON_BAGSHUI_GROUP')
		Title(root, (group.name ~= '' and group.name) or L.UnnamedGroup, ns.GOLD)
		root:CreateButton(L.Rename .. '…', function() ns:RenameGroup(frame, group) end)
		root:CreateButton(L.Move, function() ns:PickUpGroup(frame, group) end)
		root:CreateButton(L.Delete, function() ns:DeleteGroup(frame, group) end)

		local categories = root:CreateButton(L.Categories)
		for _, id in ipairs(ns:AllCategoryIds()) do
			categories:CreateCheckbox(ns:CategoryName(id), function() return tContains(group.categories, id) end, function()
				ns:ToggleCategoryInGroup(frame, id, group)
			end)
		end
		categories:CreateDivider()
		categories:CreateButton(L.New .. '…', function()
			ns:PromptText(L.NewCategory, '', function(name)
				local id = ns:CreateCategory(name)
				ns:ToggleCategoryInGroup(frame, id, group)
			end)
		end)

		local sortMenu = root:CreateButton(L.SortOrder)
		sortMenu:CreateRadio('(' .. L.UseDefault .. ')', function() return group.sortOrder == nil end, function()
			group.sortOrder = nil; ns:Refresh(false)
		end)
		for _, sortOrder in ipairs(ns.SORT_ORDERS) do
			sortMenu:CreateRadio(sortOrder.name, function() return group.sortOrder == sortOrder.id end, function()
				group.sortOrder = sortOrder.id; ns:Refresh(false)
			end)
		end

		root:CreateCheckbox(L.HideGroup, function() return group.hide end, function()
			group.hide = not group.hide or nil; ns:Refresh(false)
		end)
	end)
end


--[[ Item menu (Inventory:InitMenus "Item") ]]--

-- onlyGroup: limit the category choices to one group (item dropped onto a group in Edit Mode)
function ns:OpenItemMenu(frame, owner, itemID, itemName, currentCategory, onlyGroup)
	if not itemID or itemID == 0 then return end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:SetTag('BAGNON_BAGSHUI_ITEM')
		Title(root, itemName or ('item:' .. itemID), ns.GOLD)
		if currentCategory then
			root:CreateTitle(L.Category .. ': ' .. LIGHTYELLOW_FONT_COLOR_CODE .. ns:CategoryName(currentCategory) .. '|r')
		end

		local assign = onlyGroup and root or root:CreateButton(L.AssignToCategory)
		local ids = onlyGroup and onlyGroup.categories or ns:AllCategoryIds()
		for _, id in ipairs(ids) do
			assign:CreateRadio(ns:CategoryName(id), function() return ns.db.assignments[itemID] == id end, function()
				ns:AssignItem(itemID, id)
			end)
		end
		assign:CreateButton(L.New .. '…', function()
			ns:PromptText(L.NewCategory, itemName or '', function(name)
				local id = ns:CreateCategory(name)
				ns:AssignItem(itemID, id)
				if onlyGroup then
					ns:ToggleCategoryInGroup(frame, id, onlyGroup)
				end
			end)
		end)

		if not onlyGroup then
			if ns.db.assignments[itemID] then
				root:CreateButton(L.RemoveAssignment, function() ns:AssignItem(itemID, nil) end)
			end
			root:CreateCheckbox(L.HideItem, function() return ns.db.hiddenItems[itemID] end, function()
				ns.db.hiddenItems[itemID] = not ns.db.hiddenItems[itemID] or nil
				ns:Refresh(false)
			end)
			root:CreateButton(L.ResetStockState, function() ns:ResetStockState(frame, itemID) end)
			root:CreateCheckbox(L.AddToWishlist, function() return ns:OnOwnWishlist(itemID) end, function() ns:ToggleWishlist(itemID) end)
		end
	end)
end


--[[ Text prompt ]]--

function ns:PromptText(title, default, onAccept, onCancel)
	local Sushi = LibStub('Sushi-3.2', true)
	if not (Sushi and Sushi.Popup) then
		return self:Print('cannot open a dialog (Sushi-3.2 missing).')
	end
	Sushi.Popup {
		id = 'BAGNON_BAGSHUI_PROMPT',
		text = title, editBox = default or '', button1 = OKAY, button2 = CANCEL,
		whileDead = 1, hideOnEscape = 1,
		OnAccept = function(_, text)
			text = strtrim(text or '')
			if text ~= '' then
				onAccept(text)
			elseif onCancel then
				onCancel()
			end
		end,
		OnCancel = function() if onCancel then onCancel() end end,
	}
end
