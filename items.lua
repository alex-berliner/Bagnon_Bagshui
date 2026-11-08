--[[
	Bagnon_Bagshui: item info
	Builds a Bagshui-style item table (Bagshui BS_ITEM_SKELETON subset) from Bagnon's slot info,
	using the modern C_Item / C_Container / C_TooltipInfo APIs instead of 1.12 tooltip scanning.
--]]

local ADDON, ns = ...
if ns.disabled then return end

-- Bag family bit -> Bagshui bag type name (GetContainerNumFreeSlots bag family values)
local FAMILY_NAMES = {
	[0x1] = 'Quiver', [0x2] = 'Ammo Pouch', [0x4] = 'Soul Bag', [0x8] = 'Leatherworking Bag',
	[0x10] = 'Inscription Bag', [0x20] = 'Herb Bag', [0x40] = 'Enchanting Bag', [0x80] = 'Engineering Bag',
	[0x100] = 'Keyring', [0x200] = 'Gem Bag', [0x400] = 'Mining Bag', [0x8000] = 'Tackle Box',
	[0x10000] = 'Cooking Bag', [0x80000] = 'Reagent Bag',
}
ns.PROFESSION_BAG_TYPES = {
	['Herb Bag'] = true, ['Enchanting Bag'] = true, ['Engineering Bag'] = true, ['Gem Bag'] = true,
	['Mining Bag'] = true, ['Leatherworking Bag'] = true, ['Inscription Bag'] = true,
}

-- Bagshui Images/ItemSlot empty slot art per bag type
local EMPTY_TEXTURES = {
	['Soul Bag'] = 'EmptySlot-SoulBag', ['Herb Bag'] = 'EmptySlot-HerbBag', ['Enchanting Bag'] = 'EmptySlot-EnchantingBag',
	['Quiver'] = 'EmptySlot-Quiver', ['Ammo Pouch'] = 'EmptySlot-AmmoPouch',
}

function ns:BagTypeName(family, bag)
	if bag == KEYRING_CONTAINER then
		return 'Keyring'
	end
	family = family or 0
	if family == 3 then return 'Soul Bag' end  -- Bagnon maps some soul bag reports to 3
	if family == 9 then return 'Keyring' end   -- Bagnon's keyring family
	if family > 0 then
		if FAMILY_NAMES[family] then return FAMILY_NAMES[family] end
		for bit, name in pairs(FAMILY_NAMES) do
			if bit <= family and (family % (bit * 2)) >= bit then
				return name
			end
		end
	end
	return 'Bag'
end

function ns:EmptySlotTexture(bagType)
	return self.IMAGES .. 'ItemSlot\\' .. (EMPTY_TEXTURES[bagType] or 'EmptySlot')
end

local function LinkName(link)
	return link and link:match('%[(.-)%]')
end

--- Build the item table used by rules, sorting and badges.
function ns:BuildItem(frame, bag, slot, info, family)
	local item = {
		bagNum = bag,
		slotNum = slot,
		bagType = self:BagTypeName(family, bag),
		cached = frame:IsCached(bag) and true or false,
		frameId = frame.id,
	}

	if not (info and info.itemID) then
		item.emptySlot = 1
		item.id = 0
		item.name = ''
		item.type, item.subtype = '', ''
		item.quality = -1
		item.count = 0
		item.minLevel = 0
		item.equipLocation = ''
		return item
	end

	local id = info.itemID
	local link = info.hyperlink
	local _, itemType, itemSubType, equipLoc, icon, classID, subClassID = C_Item.GetItemInfoInstant(id)
	local name, _, quality, _, minLevel, _, _, maxStack, _, _, _, _, _, bindType = C_Item.GetItemInfo(link or id)

	item.emptySlot = 0
	item.id = id
	item.itemLink = link
	item.itemString = link and link:match('item[%-?%d:]+') or ('item:' .. id)
	item.name = info.itemName or name or LinkName(link) or ''
	item.count = info.stackCount or 1
	item.quality = info.quality or quality or 1
	item.minLevel = minLevel or 0
	item.maxStackCount = maxStack or 1
	item.bindType = bindType
	item.isBound = info.isBound and true or false
	item.locked = info.isLocked
	item.texture = info.iconFileID or icon
	item.type = itemType or ''
	item.subtype = itemSubType or ''
	item.classID = classID
	item.subClassID = subClassID
	item.equipLocation = equipLoc or ''
	item.loaded = name ~= nil

	if not item.loaded then
		self.waitingForItems = self.waitingForItems or {}
		self.waitingForItems[id] = true
		if C_Item.RequestLoadItemDataByID then
			C_Item.RequestLoadItemDataByID(id)
		end
	end

	if not item.cached and C_Container.GetContainerItemQuestInfo then
		local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
		if quest then
			item.questItem = quest.isQuestItem and true or false
			item.questID = quest.questID
			item.questActive = quest.isActive and true or false
		end
	end

	return item
end

--- Lowercased tooltip text, fetched on first use (Bagshui's Tooltip() rule data).
--- The raw C_TooltipInfo lines (with leftColor/rightColor) are kept in item.tooltipLines for usable checks.
function ns:ItemTooltip(item)
	if item.tooltip == nil then
		local data
		if C_TooltipInfo and item.emptySlot ~= 1 then
			if not item.cached and C_TooltipInfo.GetBagItem then
				data = C_TooltipInfo.GetBagItem(item.bagNum, item.slotNum)
			elseif item.itemLink and C_TooltipInfo.GetHyperlink then
				data = C_TooltipInfo.GetHyperlink(item.itemLink)
			end
		end

		local lines = {}
		if data and data.lines then
			for _, line in ipairs(data.lines) do
				if line.leftText then tinsert(lines, line.leftText) end
				if line.rightText then tinsert(lines, line.rightText) end
			end
		end

		item.tooltipLines = data and data.lines or {}
		item.tooltip = strlower(table.concat(lines, '\n'))
		if #lines <= 1 then
			item.incomplete = true  -- data not loaded yet; don't cache the category
		end
	end
	return item.tooltip
end

--- Remember equipped items for the Equipped() rule (Bagshui Character equippedHistory).
function ns:RecordEquipped()
	if not self.char then return end
	for slot = 1, 19 do
		local id = GetInventoryItemID('player', slot)
		if id then
			self.char.equipped[id] = true
		end
	end
end
