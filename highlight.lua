--[[
	Bagnon_Bagshui: stock changes, badges and item button styling
	Ports Bagshui's stock state tracking (Inventory.Cache.lua: New / Up / Down with an expiration time),
	"Highlight Changes" mode (Ui.ItemButton.lua: unchanged items are dimmed) and the item slot look
	(Config/Skins.lua: tooltip-edge quality border, inner glow, 12px badges in the top corners).

	Stock state is tracked per item ID per window from total counts, so moving items between slots
	does not count as a change (Bagshui's "post-update stock state rectification").
--]]

local ADDON, ns = ...
if ns.disabled then return end

local STOCK_TEXTURES = {
	New = 'ItemSlot\\Stock-New',
	Up = 'ItemSlot\\Stock-Up',
	Down = 'ItemSlot\\Stock-Down',
}
local DIMMED = 0.25        -- BsSkin.itemSlotTextureDimmedOpacity
local EDIT_MODE_ALPHA = 0.5 -- BsSkin.itemSlotTextureEditModeOpacity


--[[ Stock state ]]--

--- Compare live totals with the last known totals and record New/Up/Down states.
function ns:UpdateStock(frame, entries)
	if frame:IsCached() or frame:GetOwner() ~= self.Bagnon.player then
		return
	end

	local counts = {}
	for _, item in ipairs(entries) do
		if item.emptySlot ~= 1 then
			counts[item.id] = (counts[item.id] or 0) + (item.count or 1)
		end
	end

	local id = frame.id
	local previous = self.char.counts[id]
	local stock = self.char.stock[id] or {}
	local now = time()

	if previous then
		for itemID, count in pairs(counts) do
			local old = previous[itemID] or 0
			if count > old then
				stock[itemID] = { state = old == 0 and 'New' or 'Up', date = now }
			elseif count < old then
				stock[itemID] = { state = 'Down', date = now }
			end
		end
	end

	local expiration = (self:Setting('itemStockChangeExpiration') or 45) * 60
	for itemID, info in pairs(stock) do
		if not counts[itemID] or now - (info.date or 0) > expiration then
			stock[itemID] = nil
		end
	end

	self.char.counts[id] = counts
	self.char.stock[id] = stock
end

function ns:StockState(frame, itemID)
	local stock = itemID and self.char.stock[frame.id]
	local info = stock and stock[itemID]
	if info then
		local expiration = (self:Setting('itemStockChangeExpiration') or 45) * 60
		local age = time() - (info.date or 0)
		if age <= expiration then
			return info.state, age
		end
	end
end

-- Alt-click on Highlight Changes (Inventory:ResetStockState)
function ns:ResetStockState(frame, itemID)
	local stock = self.char.stock[frame.id]
	if stock then
		if itemID then
			stock[itemID] = nil
		else
			wipe(stock)
		end
	end
	self:Refresh(false)
end

function ns:HasChanges(frame)
	local stock = self.char.stock[frame.id]
	return stock and next(stock) ~= nil
end


--[[ Item button styling ]]--

local function Icon(button)
	if GetItemButtonIconTexture then
		local icon = GetItemButtonIconTexture(button)
		if icon then return icon end
	end
	return button.icon or button.Icon or _G[(button:GetName() or '') .. 'IconTexture']
end

function ns:PrepareButton(button)
	if button.bshPrepared then return end
	button.bshPrepared = true

	local border = CreateFrame('Frame', nil, button, 'BackdropTemplate')
	border:SetPoint('TOPLEFT', -3, 3)       -- BsSkin.itemSlotBorderAnchor
	border:SetPoint('BOTTOMRIGHT', 3, -3)
	border:SetBackdrop({ edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border', edgeSize = 16 })
	border:EnableMouse(false)
	button.bshBorder = border

	local glow = border:CreateTexture(nil, 'ARTWORK')
	glow:SetTexture('Interface\\Buttons\\UI-ActionButton-Border')  -- BsSkin.itemSlotInnerGlowTexture
	glow:SetBlendMode('ADD')
	glow:SetPoint('TOPLEFT', button, -14 + 3, 14 - 3)
	glow:SetPoint('BOTTOMRIGHT', button, 14 - 3, -14 + 3)
	button.bshGlow = glow

	local stock = border:CreateTexture(nil, 'OVERLAY')
	stock:SetSize(12, 12)
	stock:SetPoint('TOPRIGHT', button, 'TOPRIGHT', -2, -2)  -- BsSkin.itemSlotDecorationAnchor
	button.bshStock = stock

	local quest = border:CreateTexture(nil, 'OVERLAY')
	quest:SetSize(12, 12)
	quest:SetPoint('TOPLEFT', button, 'TOPLEFT', 2, -2)
	quest:SetTexture(self.IMAGES .. 'ItemSlot\\Quest')
	button.bshQuest = quest

	-- Instance hooks: Bagnon copies class methods into each button (Item:Bind), so hook the instance.
	hooksecurefunc(button, 'Update', function(b) ns:DecorateButton(b) end)
	hooksecurefunc(button, 'UpdateBorder', function(b) ns:DecorateButton(b) end)
	button:HookScript('OnEnter', function(b) if ns.OnItemEnter then ns:OnItemEnter(b) end end)
end

function ns:ClearButton(button)
	if not button.bshPrepared then return end
	button.bshBorder:Hide()
	button.bshActive = nil
	button.bshEmptyCount = nil
	button.bshItem = nil
	local normal = button:GetNormalTexture()
	if normal then normal:SetAlpha(1) end
	local icon = Icon(button)
	if icon then icon:SetAlpha(1) end
	button:SetScale(1)
end

function ns:DecorateButton(button)
	if not button.bshActive or not self:IsActive(button.frame) then
		return
	end

	local frame = button.frame
	local state = self:State(frame)
	local info = button.info or {}
	local hasItem = info.itemID and true or false
	local editMode = state.editMode

	-- flat slot: hide the Blizzard slot frame and Bagnon's own quality art
	local normal = button:GetNormalTexture()
	if normal then normal:SetAlpha(0) end
	if button.IconBorder then button.IconBorder:Hide() end
	if button.IconGlow then button.IconGlow:Hide() end
	if button.IconOverlay and not hasItem then button.IconOverlay:Hide() end

	local border = button.bshBorder
	if button.bshFooter then
		-- hearthstone in the footer: plain icon, like Bagshui's toolbar hearthstone button
		border:Hide()
		return
	end
	border:SetFrameLevel(button:GetFrameLevel() + 1)
	border:Show()

	local quality = hasItem and (info.quality or 1) or -1
	local color = quality >= 0 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	local r, g, b = 1, 1, 1
	if color then r, g, b = color.r, color.g, color.b end
	border:SetBackdropBorderColor(r, g, b, (hasItem and not info.isLocked) and 1 or 0)
	button.bshGlow:SetVertexColor(r, g, b, (quality > 1 and not info.isLocked) and 0.4 or 0)

	-- empty slots: Bagshui slot art, and the stack count when empty slots are collapsed
	if not hasItem then
		SetItemButtonTexture(button, self:EmptySlotTexture(button.bshItem and button.bshItem.bagType or 'Bag'))
		local count = button.Count or _G[(button:GetName() or '') .. 'Count']
		if count then
			if button.bshEmptyCount then
				count:SetText(button.bshEmptyCount)
				count:Show()
			else
				count:Hide()
			end
		end
	end

	-- badges
	local stockState = hasItem and not editMode and not frame:IsCached() and self:StockState(frame, info.itemID)
	if stockState then
		button.bshStock:SetTexture(self.IMAGES .. STOCK_TEXTURES[stockState])
		button.bshStock:Show()
	else
		button.bshStock:Hide()
	end

	local item = button.bshItem
	local quest = hasItem and not editMode and self:Setting('itemActiveQuestBadges') and item and item.id == info.itemID
	              and item.questItem and not (item.questID and not item.questActive)
	button.bshQuest:SetShown(quest and true or false)
	if quest and button.QuestBang then
		button.QuestBang:Hide()
	end

	-- dimming: edit mode, and Highlight Changes (everything that has not changed)
	local icon = Icon(button)
	if icon then
		icon:SetAlpha(editMode and EDIT_MODE_ALPHA or 1)
	end
	if state.highlightChanges and not editMode and not stockState then
		button:SetAlpha(DIMMED)
		SetItemButtonDesaturated(button, true)
	end
end
