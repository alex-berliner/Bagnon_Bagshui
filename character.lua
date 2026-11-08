--[[
	Bagnon_Bagshui: character skills
	Port of the skill tracking in Bagshui Components/Character.lua (UpdateSkillsAndSpells / GetSkillLevel).

	Differences from Bagshui:
	- Skills come from C_SkillInfo and are keyed by skill line ID as well as by name, and grouped by
	  skillLineCategoryID instead of localized header names, so lookups work on any locale.
	- The list is rebuilt lazily after SKILL_LINES_CHANGED instead of on every SPELLS_CHANGED.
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
