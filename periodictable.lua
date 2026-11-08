--[[
	Bagnon_Bagshui: PeriodicTable() data
	Port of the PeriodicTable() rule (Bagshui Config/PeriodicTable.lua + Libs/PeriodicTable by Tekkub).

	Bagshui bundles the whole PeriodicTable 1.x library (about 130 KB of sets). The library carries no license,
	so this port only includes:
	- the sets Bagshui's default categories use: Consumable.Bandage (and its Basic/Alterac/Arathi/Warsong
	  subsets) and Misc.Antivenom, from PeriodicTable's Misc element;
	- Bagshui's own custom sets (MIT): Tokens and Tokens.<Faction/Zone>.
	Any other set name raises a rule error naming the set, so a rule that relies on it fails visibly.

	A set is a list of item IDs, or { sets = {...} } for a parent set that includes other sets.
	Set names are matched case-insensitively (Bagshui/PeriodicTable are case-sensitive).
--]]

local ADDON, ns = ...
if ns.disabled then return end

local SETS = {
	-- PeriodicTable Elements/Misc (bandagesgeneral, bandagesalterac, bandagesarathi, bandageswarsong, antivenom)
	['Consumable.Bandage'] = { sets = { 'Consumable.Bandage.Basic', 'Consumable.Bandage.Alterac', 'Consumable.Bandage.Arathi', 'Consumable.Bandage.Warsong' } },
	['Consumable.Bandage.Basic'] = { 1251, 2581, 3530, 3531, 6450, 6451, 8544, 8545, 14529, 14530 },
	['Consumable.Bandage.Alterac'] = { 19307 },
	['Consumable.Bandage.Arathi'] = { 20067, 20244, 20235, 20065, 20237, 20232, 20066, 20243, 20234 },
	['Consumable.Bandage.Warsong'] = { 19068, 19067, 19066 },
	['Misc.Antivenom'] = { 6452, 6453, 13462, 2633, 19440, 12586, 9030, 3386 },

	-- Bagshui Config/PeriodicTable.lua ptCustomItems (MIT)
	['Tokens'] = { sets = { 'Tokens.AnQuiraj', 'Tokens.ArgentDawn', 'Tokens.Battleground', 'Tokens.BlastedLands', 'Tokens.CenarionCircle',
	                        'Tokens.Felwood', 'Tokens.ThoriumBrotherhood', 'Tokens.UnGoroCrater', 'Tokens.Winterspring', 'Tokens.ZandalarTribe' } },

	["Tokens.AnQuiraj"] = {
		20402, -- Agent of Nozdormu
		21230, -- Ancient Qiraji Artifact
		21762, -- Greater Scarab Coffer Key
		20403, -- Proxy of Nozdormu
		21229, -- Qiraji Lord's Insignia
		21156, -- Scarab Bag
		21761, -- Scarab Coffer Key
		20384, -- Silithid Carapace Fragment

		20858, -- AQ20/40 Scarab (Cenarion Circle / Brood of Nozdormu)
		20859, -- AQ20/40 Scarab (Cenarion Circle / Brood of Nozdormu)
		20860, -- AQ20/40 Scarab (Cenarion Circle / Brood of Nozdormu)
		20861, -- AQ20/40 Scarab (Cenarion Circle / Brood of Nozdormu)
		20862, -- AQ20/40 Scarab (Cenarion Circle / Brood of Nozdormu)
		20863, -- AQ20/40 Scarab (Cenarion Circle / Brood of Nozdormu)
		20864, -- AQ20/40 Scarab (Cenarion Circle / Brood of Nozdormu)
		20865, -- AQ20/40 Scarab (Cenarion Circle / Brood of Nozdormu)

		20876, -- Idol of Death
		20879, -- Idol of Life
		20875, -- Idol of Night
		20878, -- Idol of Rebirth
		20877, -- Idol of the Sage
		20881, -- Idol of Strife
		20874, -- Idol of the Sun
		20882, -- Idol of War
	},

	["Tokens.ArgentDawn"] = {
		12846, -- Argent Dawn Commission (Seal of the Dawn, Rune of the Dawn, Mark of the Champion not listed)
		12844, -- Argent Dawn Valor Token

		22523, -- Insignia of the Dawn
		22524, -- Insignia of the Crusade

		12840, -- Minion's Scourgestone
		12841, -- Invader's Scourgestone
		12843, -- Corruptor's Scourgestone

		22527, -- Core of Elements
		22528, -- Dark Iron Scraps
		22529, -- Savage Frond

		22373, -- Wartorn Leather Scrap
		22374, -- Wartorn Chain Scrap
		22375, -- Wartorn Plate Scrap
		22376, -- Wartorn Cloth Scrap

		23055, -- Word of Thawing
	},

	["Tokens.Battleground"] = {
		20560, -- Alterac Valley Mark of Honor
		20559, -- Arathi Basin Mark of Honor
		19322, -- Warsong Mark of Honor
		20558, -- Warsong Gulch Mark of Honor
	},

	["Tokens.BlastedLands"] = {
		8394, -- Basilisk Brain
		8392, -- Blasted Boar Lung
		8393, -- Scorpok Pincer
		8391, -- Snickerfang Jowl
		8396, -- Vulture Gizzard
	},

	["Tokens.CenarionCircle"] = {
		20802, -- Cenarion Combat Badge
		20800, -- Cenarion Logistics Badge
		20801, -- Cenarion Tactical Badge
		20404, -- Encrypted Twilight Text
		21508, -- Mark of Cenarius
		20447, -- Scepter of Beckoning: Fire
		20448, -- Scepter of Beckoning: Thunder
		20449, -- Scepter of Beckoning: Stone
		20450, -- Scepter of Beckoning: Water
		20408, -- Twilight Cultist Cowl
		20406, -- Twilight Cultist Mantle
		20422, -- Twilight Cultist Medallion of Station
		20451, -- Twilight Cultist Ring of Lordship	
		20407, -- Twilight Cultist Robe
	},

	["Tokens.Felwood"] = {
		11511, -- Cenarion Beacon
		11516, -- Cenarion Plant Salve
		11515, -- Corrupted Soul Shard	
		11514, -- Fel Creep
		11512, -- Patch of Tainted Skin
		11513, -- Tainted Vitriol
	},

	["Tokens.ThoriumBrotherhood"] = {
		18945, -- Dark Iron Residue
	},

	["Tokens.UnGoroCrater"] = {
		11184, -- Blue Power Crystal
		11185, -- Green Power Crystal
		11188, -- Red Power Crystal
		11186, -- Yellow Power Crystal
	},

	["Tokens.Winterspring"] = {
		12384, -- Cache of Mau'ari
		12434, -- Chillwind E'ko
		12435, -- Ice Maul E'ko
		12436, -- Frostmaul E'ko
		12430, -- Frostsaber E'ko
		12432, -- Shardtooth E'ko
		12433, -- Wildkin E'ko
	},

	["Tokens.ZandalarTribe"] = {
		19708, -- Blue Hakkari Bijou
		19713, -- Bronze Hakkari Bijou
		19711, -- Green Hakkari Bijou
		19715, -- Gold Hakkari Bijou
		19710, -- Orange Hakkari Bijou
		19712, -- Purple Hakkari Bijou
		19707, -- Red Hakkari Bijou
		19714, -- Silver Hakkari Bijou
		19709, -- Yellow Hakkari Bijou

		19858, -- Zandalar Honor Token
		19698, -- Zul'Gurub Coin
		19699, -- Zul'Gurub Coin
		19700, -- Zul'Gurub Coin
		19701, -- Zul'Gurub Coin
		19702, -- Zul'Gurub Coin
		19703, -- Zul'Gurub Coin
		19704, -- Zul'Gurub Coin
		19705, -- Zul'Gurub Coin
		19706, -- Zul'Gurub Coin
		19706, -- Zul'Gurub Coin
	},
}
ns.PERIODIC_TABLE_SETS = SETS


--[[ Lookup (PeriodicTable:ItemInSet) ]]--

local index  -- lowercase set name -> { [itemID] = true }

local function Collect(name, into, depth)
	local set = SETS[name]
	if not set or depth > 8 then return end
	if set.sets then
		for _, child in ipairs(set.sets) do
			Collect(child, into, depth + 1)
		end
	end
	for _, id in ipairs(set) do
		into[id] = true
	end
end

local function Index()
	if not index then
		index = {}
		for name in pairs(SETS) do
			local items = {}
			Collect(name, items, 0)
			index[strlower(name)] = items
		end
	end
	return index
end

--- True if itemID is in the named set; nil if the set is unknown.
function ns:ItemInPeriodicTableSet(itemID, setName)
	local items = Index()[strlower(strtrim(tostring(setName or '')))]
	if not items then return nil end
	return items[itemID] == true
end

--- Sorted set names (for rule templates and menus).
function ns:PeriodicTableSetNames()
	local names = {}
	for name in pairs(SETS) do tinsert(names, name) end
	sort(names)
	return names
end
