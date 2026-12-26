--[[
	Bagnon_Bagshui: usable items
	Port of Bagshui ItemInfo:IsUsable() (which follows EquipColor by Mr_Rosh) for the Usable() rule and the
	red "unusable" / green "already known" item tinting and badges.

	Bagshui checks the minimum level, the "Classes:" tooltip line, "Requires <Skill> (<rank>)" and weapon/armor
	proficiency by subtype name. This client colors those tooltip lines red when the character fails them, so the
	primary test is red text in the C_TooltipInfo lines. Bagshui's level check always runs too; its class, skill
	and proficiency checks only run when the tooltip carries no color data.

	Results are cached per item link and dropped when level, skills or known spells change.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local cache = {}  -- link -> USABLE | KNOWN | UNUSABLE
local USABLE, KNOWN, UNUSABLE = 1, 2, 0
local levelOverride = 0

-- Weapon (class 2) and armor (class 4) subclass -> required skill line ID
local PROFICIENCY = {
	[2] = { [0] = 44, [1] = 172, [2] = 45, [3] = 46, [4] = 54, [5] = 160, [6] = 229, [7] = 43, [8] = 55,
	        [10] = 136, [13] = 473, [15] = 173, [16] = 176, [18] = 226, [19] = 228, [20] = 356 },
	[4] = { [1] = 415, [2] = 414, [3] = 413, [4] = 293, [6] = 433 },
}
local RELIC_CLASS = { [7] = 'PALADIN', [8] = 'DRUID', [9] = 'SHAMAN' }  -- librams, idols, totems
local DUAL_WIELD = 118
local BOWS, CROSSBOWS, GUNS = 45, 226, 46


--[[ Tooltip patterns from Blizzard global strings ]]--

--- Turn a Blizzard format string ("Requires %s (%d)") into a Lua pattern with captures.
function ns.PatternFromFormat(text)
	if not text or text == '' then return nil end
	text = text:gsub('%%%d%$', '%%')  -- positional args (%1$s)
	text = text:gsub('([%^%$%(%)%.%[%]%*%+%-%?])', '%%%1')
	text = text:gsub('%%s', '(.-)'):gsub('%%d', '(%%d+)')
	return '^' .. text .. '$'
end

local patterns
local function Patterns()
	if not patterns then
		patterns = {
			known = ITEM_SPELL_KNOWN or 'Already known',
			locked = LOCKED or 'Locked',
			durability = ns.PatternFromFormat(DURABILITY_TEMPLATE or 'Durability %d / %d'),
			skill = ns.PatternFromFormat(ITEM_MIN_SKILL or 'Requires %s (%d)'),
			classes = ns.PatternFromFormat(ITEM_CLASSES_ALLOWED or 'Classes: %s'),
		}
	end
	return patterns
end

local function IsRed(color)
	return type(color) == 'table' and type(color.r) == 'number' and color.r > 0.99 and color.g < 0.2 and color.b < 0.2
end

local function IgnoredRedLine(text, p)
	return text == p.locked or (p.durability and text:find(p.durability)) or false
end


--[[ Checks ]]--

local function PlayerLevel()
	return math.max(UnitLevel('player') or 0, levelOverride)
end

-- Bagshui: "Classes: X, Y" must contain the character's localized class
local function ClassAllowed(item, p)
	local localized = UnitClass('player')
	for _, line in ipairs(item.tooltipLines) do
		local list = line.leftText and p.classes and line.leftText:match(p.classes)
		if list then
			return localized and list:find('%f[%a]' .. localized:gsub('(%p)', '%%%1') .. '%f[%A]') and true or false
		end
	end
	return true
end

-- Fallback when the tooltip has no colors: Bagshui's required skill and proficiency checks
local function SkillsAllow(item, p)
	local skills = ns:GetSkills()
	if skills.count == 0 then return true end

	for _, line in ipairs(item.tooltipLines) do
		local name, rank = line.leftText and p.skill and line.leftText:match(p.skill)
		if name then
			local have = ns:GetSkillLevel(name)
			if have < 1 or (tonumber(rank) and have < tonumber(rank)) then
				return false
			end
		end
	end

	local class, subclass = item.classID, item.subClassID
	if class == 2 or class == 4 then
		local skill = PROFICIENCY[class] and PROFICIENCY[class][subclass]
		if skill and ns:GetSkillLevel(skill) < 1 then return false end
		if class == 4 and RELIC_CLASS[subclass] and RELIC_CLASS[subclass] ~= select(2, UnitClass('player')) then return false end
		if item.equipLocation == 'INVTYPE_WEAPONOFFHAND' and ns:GetSkillLevel(DUAL_WIELD) < 1 then return false end
	elseif class == 6 or class == 11 then  -- arrows/quivers need bows or crossbows, bullets/ammo pouches need guns
		if subclass == 2 and ns:GetSkillLevel(BOWS) < 1 and ns:GetSkillLevel(CROSSBOWS) < 1 then return false end
		if subclass == 3 and ns:GetSkillLevel(GUNS) < 1 then return false end
	end
	return true
end

local function Evaluate(item)
	local level = PlayerLevel()
	if level > 0 and (item.minLevel or 0) > level then
		return UNUSABLE
	end

	ns:ItemTooltip(item)
	local p = Patterns()

	local hasColor, known = false, false
	local isRecipe = item.classID == 9
	for index, line in ipairs(item.tooltipLines) do
		local left, right = line.leftText, line.rightText
		if index > 1 then
			-- recipes embed the crafted item's tooltip after the first blank line; its requirements don't count
			if isRecipe and (left == nil or left == '' or left == ' ') then break end
			if line.leftColor or line.rightColor then hasColor = true end
			if left == p.known then
				known = true
			elseif (left and IsRed(line.leftColor) and not IgnoredRedLine(left, p)) or (right and right ~= '' and IsRed(line.rightColor)) then
				return UNUSABLE
			end
		end
	end

	if not hasColor and not (ClassAllowed(item, p) and SkillsAllow(item, p)) then
		return UNUSABLE
	end
	return known and KNOWN or USABLE
end

local function CacheKey(item)
	return item.itemLink or ('item:' .. tostring(item.id))
end

--- Bagshui ItemInfo:IsUsable(item): returns usable, alreadyKnown.
function ns:ItemUsable(item)
	if not item or item.emptySlot == 1 or not item.id or item.id == 0 or PlayerLevel() == 0 then
		return true, false
	end

	local state = item.usableState
	if state == nil then
		local key = CacheKey(item)
		state = cache[key]
		if state == nil then
			state = Evaluate(item)
			if item.loaded ~= false and not item.incomplete then
				cache[key] = state
			end
		end
		item.usableState = state
	end
	return state ~= UNUSABLE, state == KNOWN
end


--[[ Invalidation ]]--

local refreshTimer, deferred
local function Invalidate()
	if InCombatLockdown() then
		deferred = true  -- weapon skill-ups fire constantly in combat; catch up afterwards
		return
	end
	wipe(cache)
	ns:InvalidateSkills()
	if not refreshTimer then
		refreshTimer = true
		C_Timer.After(0.5, function()
			refreshTimer = nil
			ns:Refresh(true, true)  -- drops cached categories too, since rules may use Usable()
		end)
	end
end
ns.InvalidateUsable = Invalidate

local events = CreateFrame('Frame')
for _, event in ipairs({ 'PLAYER_LEVEL_UP', 'SKILL_LINES_CHANGED', 'LEARNED_SPELL_IN_SKILL_LINE', 'NEW_RECIPE_LEARNED', 'PLAYER_REGEN_ENABLED' }) do
	pcall(events.RegisterEvent, events, event)  -- not every event exists on every client
end
events:SetScript('OnEvent', function(_, event, arg1)
	if event == 'PLAYER_REGEN_ENABLED' then
		if not deferred then return end
		deferred = nil
	elseif event == 'PLAYER_LEVEL_UP' then
		levelOverride = tonumber(arg1) or 0  -- UnitLevel() lags behind right after a level up
		wipe(cache)  -- the level check must not wait for combat to end
	end
	Invalidate()
end)
