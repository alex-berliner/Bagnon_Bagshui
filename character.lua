--[[
	Bagnon_Bagshui: character skills and profession items
	Port of Bagshui Components/Character.lua: skill tracking (UpdateSkillsAndSpells / GetSkillLevel) and the
	profession crafts/reagents lists behind ProfessionCraft() and ProfessionReagent() (UpdateProfessionItems,
	PruneProfessionItems, TestItem).

	Like Bagshui, crafts and reagents can only be read while a profession window is open, so they are recorded
	when it opens and kept per character in Bagnon_BagshuiCharDB:
	  professionCrafts / professionReagents = { [itemID] = { [profession name] = true } }

	Differences from Bagshui:
	- Skills come from C_SkillInfo and are keyed by skill line ID as well as by name, and grouped by
	  skillLineCategoryID instead of localized header names, so lookups work on any locale.
	- The list is rebuilt lazily after SKILL_LINES_CHANGED instead of on every SPELLS_CHANGED.
	- Recipes are read with C_TradeSkillUI (learned recipes, their output item and reagent items); the 1.12
	  GetTradeSkill*/GetCraft* path is kept for clients that still have it. Enchanting works the same way
	  as the other professions on this client (its outputs are spells, so it only adds reagents).
	- Pruning keeps secondary skills (Bagshui's check drops Cooking/First Aid/Fishing items by mistake).
	- Profession names in rule arguments are matched case-insensitively.
--]]

local ADDON, ns = ...
if ns.disabled then return end

-- SkillLineCategory IDs (C_SkillInfo skillLineCategoryID)
ns.SKILL_CATEGORY = {
	WEAPON = 6, CLASS = 7, ARMOR = 8, SECONDARY = 9, LANGUAGE = 10, PROFESSION = 11,
}

local IGNORE_CATEGORY = { [7] = true, [10] = true }  -- Bagshui IGNORE_SKILL_CATEGORY (class skills, languages)

local skills  -- { byId = {id -> rank}, byName = {lowercase name -> rank}, names = {id -> name}, category = {id -> categoryID} }

local function AddSkill(id, name, rank, category)
	if id then
		skills.byId[id] = rank
		skills.names[id] = name
		skills.category[id] = category
	end
	if name and name ~= '' then
		skills.byName[strlower(name)] = rank
	end
	skills.count = skills.count + 1
end

local function Build()
	skills = { byId = {}, byName = {}, names = {}, category = {}, count = 0 }

	if C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then
		for index = 1, C_SkillInfo.GetNumSkillLines() or 0 do
			local info = C_SkillInfo.GetSkillLineInfo(index)
			if info and not info.isHeader and not IGNORE_CATEGORY[info.skillLineCategoryID] then
				AddSkill(info.skillID, info.name, info.rank or 0, info.skillLineCategoryID)
			end
		end
	elseif GetNumSkillLines and GetSkillLineInfo then
		-- 1.12-style API: name, isHeader, isExpanded, rank
		for index = 1, GetNumSkillLines() or 0 do
			local name, isHeader, _, rank = GetSkillLineInfo(index)
			if name and not isHeader then
				AddSkill(nil, name, rank or 0, nil)
			end
		end
	end

	-- primary/secondary professions from the spellbook API, which also covers collapsed skill headers
	if GetProfessions and GetProfessionInfo then
		for _, index in pairs({ GetProfessions() }) do
			local name, _, rank, _, _, _, skillLine = GetProfessionInfo(index)
			if skillLine and not skills.byId[skillLine] then
				AddSkill(skillLine, name, rank or 0, ns.SKILL_CATEGORY.PROFESSION)
			end
		end
	end
	return skills
end

function ns:GetSkills()
	return skills or Build()
end

--- Bagshui Character:GetSkillLevel(): rank of a skill by name or skill line ID, or -1 if unknown.
function ns:GetSkillLevel(skill)
	local list = self:GetSkills()
	local rank
	if type(skill) == 'number' then
		rank = list.byId[skill]
	elseif skill then
		rank = list.byName[strlower(tostring(skill))]
	end
	return rank or -1
end

function ns:InvalidateSkills()
	skills = nil
end

-- Profession skill line ID -> Bagshui bag type (GameInfo professionsToBags, plus later bag families)
ns.PROFESSION_BAGS = {
	[333] = 'Enchanting Bag', [182] = 'Herb Bag', [202] = 'Engineering Bag', [186] = 'Mining Bag',
	[165] = 'Leatherworking Bag', [773] = 'Inscription Bag', [755] = 'Gem Bag',
}

--- Bag types of the professions this character has trained (BagType(ProfessionBags)).
function ns:TrainedProfessionBags()
	local list = self:GetSkills()
	if not list.bags then
		list.bags = {}
		for skillLine, bagType in pairs(self.PROFESSION_BAGS) do
			if (list.byId[skillLine] or 0) > 0 then
				list.bags[bagType] = true
			end
		end
	end
	return list.bags
end


--[[ Profession crafts and reagents ]]--

-- English profession name -> skill line ID
local PROFESSION_SKILL_LINES = {
	alchemy = 171, blacksmithing = 164, enchanting = 333, engineering = 202, herbalism = 182, leatherworking = 165,
	mining = 186, skinning = 393, tailoring = 197, jewelcrafting = 755, inscription = 773,
	cooking = 185, ['first aid'] = 129, fishing = 356,
}

--- Bagshui Character:TestItem(): is itemID in the list, optionally for one of the given professions?
function ns:TestProfessionItem(itemID, list, professions)
	local entry = type(list) == 'table' and itemID and list[itemID]
	if not entry then
		return false
	end
	local allEmpty = true
	for _, profession in ipairs(professions or {}) do
		profession = strlower(strtrim(tostring(profession or '')))
		if profession ~= '' then
			allEmpty = false
			-- English names also match on other locales, via the skill line's localized name
			local skillLine = PROFESSION_SKILL_LINES[profession]
			local localized = skillLine and self:GetSkills().names[skillLine]
			localized = localized and strlower(localized)
			for name in pairs(entry) do
				local lower = strlower(name)
				if lower == profession or lower == localized then
					return true
				end
			end
		end
	end
	return allEmpty
end

local function AddItem(list, itemID, profession)
	if not itemID or not profession then return false end
	local entry = list[itemID]
	if not entry then
		entry = {}
		list[itemID] = entry
	end
	if not entry[profession] then
		entry[profession] = true
		return true
	end
	return false
end

local function LinkItemID(link)
	return type(link) == 'string' and tonumber(link:match('item:(%d+)')) or nil
end

-- C_TradeSkillUI (this client): learned recipes, their output item and reagent items
local function ReadTradeSkillUI(crafts, reagents)
	local T = C_TradeSkillUI
	if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
	   or (T.IsNPCCrafting and T.IsNPCCrafting()) then
		return false  -- someone else's recipes
	end
	if T.IsTradeSkillReady and not T.IsTradeSkillReady() then
		return false
	end

	local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
	local profession = base and base.professionName
	if not profession or profession == '' then
		local child = T.GetChildProfessionInfo and T.GetChildProfessionInfo()
		profession = child and (child.parentProfessionName or child.professionName)
	end
	if not profession or profession == '' then
		return false
	end

	local recipeIDs = (T.GetAllRecipeIDs and T.GetAllRecipeIDs()) or (T.GetFilteredRecipeIDs and T.GetFilteredRecipeIDs()) or {}
	local changed = false
	for _, recipeID in ipairs(recipeIDs) do
		local info = T.GetRecipeInfo and T.GetRecipeInfo(recipeID)
		if info and info.learned and not info.isRecraft then
			local schematic = T.GetRecipeSchematic and T.GetRecipeSchematic(recipeID, false)
			if schematic then
				if schematic.outputItemID and AddItem(crafts, schematic.outputItemID, profession) then
					changed = true
				end
				for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
					for _, reagent in ipairs(slot.reagents or {}) do
						if reagent.itemID and AddItem(reagents, reagent.itemID, profession) then
							changed = true
						end
					end
				end
			end
		end
	end
	return changed
end

-- 1.12 API (Bagshui Character:UpdateProfessionItems): TradeSkill, or Craft for Enchanting
local function ReadLegacy(crafts, reagents, isCraft)
	local getLine, getNum, getInfo, getLink, getNumReagents, getReagentLink
	if isCraft then
		getLine, getNum, getInfo = GetCraftDisplaySkillLine, GetNumCrafts, GetCraftInfo
		getLink, getNumReagents, getReagentLink = GetCraftItemLink, GetCraftNumReagents, GetCraftReagentItemLink
	else
		getLine, getNum, getInfo = GetTradeSkillLine, GetNumTradeSkills, GetTradeSkillInfo
		getLink, getNumReagents, getReagentLink = GetTradeSkillItemLink, GetTradeSkillNumReagents, GetTradeSkillReagentItemLink
	end
	if not (getLine and getNum and getInfo and getLink and getNumReagents and getReagentLink) then
		return false
	end

	local profession = getLine()
	if not profession then return false end  -- hunter pet training shows up as a nameless craft
	local changed = false
	for index = 1, getNum() or 0 do
		local name, kind, _
		if isCraft then
			name, _, kind = getInfo(index)
		else
			name, kind = getInfo(index)
		end
		if name and kind ~= 'header' then
			if AddItem(crafts, LinkItemID(getLink(index)), profession) then changed = true end
			for reagent = 1, getNumReagents(index) or 0 do
				if AddItem(reagents, LinkItemID(getReagentLink(index, reagent)), profession) then changed = true end
			end
		end
	end
	return changed
end

function ns:UpdateProfessionItems(isCraft)
	if not self.char then return end
	local crafts, reagents = self.char.professionCrafts, self.char.professionReagents
	local changed
	if C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic and not isCraft then
		changed = ReadTradeSkillUI(crafts, reagents)
	else
		changed = ReadLegacy(crafts, reagents, isCraft)
	end
	if changed then
		self:Refresh(true, true)
	end
end

--- Drop items of professions the character no longer has (Bagshui Character:PruneProfessionItems).
function ns:PruneProfessionItems()
	-- C_SkillInfo skips the children of collapsed headers; only GetProfessions() reliably lists every profession
	local list = self:GetSkills()
	if not self.char or list.count == 0 or not GetProfessions then return end

	local known = {}
	for id, name in pairs(list.names) do
		local category = list.category[id]
		if category == nil or category == ns.SKILL_CATEGORY.PROFESSION or category == ns.SKILL_CATEGORY.SECONDARY then
			known[name] = true
		end
	end
	for name in pairs(list.byName) do known[name] = true end  -- lowercase names too

	local changed = false
	for _, items in ipairs({ self.char.professionCrafts, self.char.professionReagents }) do
		for itemID, professions in pairs(items) do
			for profession in pairs(professions) do
				if not known[profession] and not known[strlower(profession)] then
					professions[profession] = nil
					changed = true
				end
			end
			if next(professions) == nil then
				items[itemID] = nil
				changed = true
			end
		end
	end
	if changed then
		self:Refresh(true, true)
	end
end


--[[ Events ]]--

local pendingRead, pendingIsCraft
local function ScheduleRead(isCraft)
	pendingIsCraft = isCraft
	if pendingRead then return end
	pendingRead = true
	-- Bagshui waits a moment so the game returns recipe data
	C_Timer.After(0.75, function()
		pendingRead = nil
		ns:UpdateProfessionItems(pendingIsCraft)
	end)
end

local events = CreateFrame('Frame')
for _, event in ipairs({ 'TRADE_SKILL_SHOW', 'TRADE_SKILL_CLOSE', 'TRADE_SKILL_LIST_UPDATE', 'TRADE_SKILL_DATA_SOURCE_CHANGED',
                         'CRAFT_SHOW', 'SKILL_LINES_CHANGED', 'PLAYER_ENTERING_WORLD' }) do
	pcall(events.RegisterEvent, events, event)  -- not every event exists on every client
end

local tradeSkillOpen = false
events:SetScript('OnEvent', function(_, event)
	if event == 'TRADE_SKILL_SHOW' then
		tradeSkillOpen = true
		ScheduleRead(false)
	elseif event == 'TRADE_SKILL_CLOSE' then
		tradeSkillOpen = false
	elseif event == 'CRAFT_SHOW' then
		ScheduleRead(true)
	elseif event == 'TRADE_SKILL_LIST_UPDATE' or event == 'TRADE_SKILL_DATA_SOURCE_CHANGED' then
		-- also fires when the list finishes loading or a recipe is learned while the window is open
		if tradeSkillOpen then
			ScheduleRead(false)
		end
	elseif event == 'SKILL_LINES_CHANGED' then
		ns:InvalidateSkills()
		C_Timer.After(1, function() ns:PruneProfessionItems() end)
	elseif event == 'PLAYER_ENTERING_WORLD' then
		events:UnregisterEvent('PLAYER_ENTERING_WORLD')
		C_Timer.After(2, function() ns:PruneProfessionItems() end)  -- Bagshui's delayed initial update
	end
end)
