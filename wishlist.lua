--[[
	Bagnon_Bagshui: Wishlist() rule data
	Port of Bagshui's Wishlist() / Wishlist_AtlasLoot() rule functions (Config/RuleFunctions.lua).

	An item is wishlisted if it is on this addon's own wishlist (per account, Bagnon_BagshuiDB.wishlist,
	toggled from the item menu) or on the AtlasLoot wishlist when AtlasLoot is loaded
	(AtlasLootCharDB.WishList = { { itemID, icon, name, ... }, ... }, the format Bagshui reads).
--]]

local ADDON, ns = ...
if ns.disabled then return end

local function AtlasLootLoaded()
	if C_AddOns and C_AddOns.IsAddOnLoaded then
		return C_AddOns.IsAddOnLoaded('AtlasLoot')
	end
	return IsAddOnLoaded and IsAddOnLoaded('AtlasLoot')
end

local function OnAtlasLootWishlist(itemID)
	local db = _G.AtlasLootCharDB
	if not AtlasLootLoaded() or type(db) ~= 'table' or type(db.WishList) ~= 'table' then
		return false
	end
	for _, entry in ipairs(db.WishList) do
		if type(entry) == 'table' and tonumber(entry[1]) == itemID then
			return true
		end
	end
	return false
end

function ns:IsWishlisted(itemID)
	if not itemID or itemID == 0 then return false end
	if self.db and self.db.wishlist and self.db.wishlist[itemID] then
		return true
	end
	return OnAtlasLootWishlist(itemID)
end

-- Only our own list can be changed here; AtlasLoot entries are managed in AtlasLoot.
function ns:OnOwnWishlist(itemID)
	return self.db and self.db.wishlist and self.db.wishlist[itemID] and true or false
end

function ns:ToggleWishlist(itemID)
	if not itemID or itemID == 0 or not self.db then return end
	self.db.wishlist[itemID] = not self.db.wishlist[itemID] or nil
	self:Refresh(true)
end
