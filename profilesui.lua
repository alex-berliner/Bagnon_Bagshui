--[[
	Bagnon_Bagshui: Profiles manager
	Port of Bagshui Components/Profiles.Ui.lua and the profile settings in Config/Settings.lua:
	- Manager: New / Duplicate / Rename / Replace (Structure or Design from another profile) / Delete,
	  Share and Import, and "Use for Bags/Bank" buttons for this character.
	- Settings window: Structure and Design profile pickers per window (Shift+click picks both), and the
	  default profiles for new characters with their "Copy" switches.
--]]

local ADDON, ns = ...
if ns.disabled then return end

local UI, L = ns.UI, ns.L
local GRAY = '|cff808080'

local function WindowName(frameId)
	return frameId == 'bank' and L.Bank or L.Bags
end


--[[ Manager ]]--

local Manager

local function ProfileTooltip(tip, id)
	local profile = ns:GetProfile(id)
	tip:AddLine(profile.name, 1, 1, 1)
	if ns:IsBuiltinProfile(id) then
		tip:AddLine('Built-in template. New characters get a copy of the default profile.', 0.7, 0.7, 0.7, true)
	end
	local rows, groups = 0, 0
	for _, row in ipairs(profile.structure.layout or {}) do
		rows = rows + 1
		groups = groups + #row
	end
	tip:AddDoubleLine(L.Structure, format('%d rows, %d groups', rows, groups), 1, 0.82, 0, 0.9, 0.9, 0.9)
	local d = profile.design
	tip:AddDoubleLine('Design', format('%d columns, item size %d', d.windowMaxColumns or 0, d.itemSize or 0), 1, 0.82, 0, 0.9, 0.9, 0.9)
	local uses = ns:ProfileUses(id)
	tip:AddLine(' ')
	if #uses > 0 then
		tip:AddLine('Profile uses:', 1, 0.82, 0)
		for _, use in ipairs(uses) do tip:AddLine(use, 0.9, 0.9, 0.9, true) end
	else
		tip:AddLine('Not used', 0.6, 0.6, 0.6)
	end
end

local function Entries()
	local entries = {}
	local mine = {}
	for _, frameId in ipairs(ns.FRAMES) do
		for _, ptype in ipairs(ns.PROFILE_TYPES) do
			mine[ns.char.profiles[frameId][ptype] or ''] = true
		end
	end
	for i, id in ipairs(ns:ProfileIds(true)) do
		local builtin = ns:IsBuiltinProfile(id)
		local used = #ns:ProfileUses(id) > 0
		tinsert(entries, {
			id = id,
			cols = { ns:ProfileName(id) .. (mine[id] and ' |cffffd100*|r' or ''), builtin and 'Built-in' or 'Custom', used and 'Yes' or '' },
			sort = { builtin and '' or strlower(ns:ProfileName(id)), builtin and 0 or 1, used and 1 or 0 },
			color = builtin and { 0.7, 0.7, 0.7 } or nil,
			tooltip = function(tip) ProfileTooltip(tip, id) end,
		})
	end
	return entries
end

local function ReplaceMenu(owner, target)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:SetTag('BAGNON_BAGSHUI_PROFILE_REPLACE')
		root:CreateTitle(format('Replace in "%s"', ns:ProfileName(target)))
		for _, ptype in ipairs(ns.PROFILE_TYPES) do
			local sub = root:CreateButton(ptype == 'Structure' and L.Structure or 'Design')
			for _, source in ipairs(ns:ProfileIds(true)) do
				if source ~= target then
					sub:CreateButton(ns:ProfileName(source), function()
						ns:Confirm(format('Replace the %s of "%s" with that of "%s"?|nThis can\'t be undone.', ptype, ns:ProfileName(target), ns:ProfileName(source)), function()
							ns:CopyProfilePart(source, target, ptype)
							Manager:Update(target)
						end, 'Replace')
					end)
				end
			end
		end
	end)
end

local function NewProfile(sourceId, suggested)
	ns:PromptText('Profile name', suggested or '', function(name)
		local id = ns:CloneProfile(sourceId, name)
		if id then Manager:Update(id) end
	end)
end

local function BuildManager()
	Manager = UI:Manager({
		key = 'Profiles', title = 'Bagshui Profiles', width = 480, height = 420, footerHeight = 52,
		columns = {
			{ title = 'Name', width = 0.72 },
			{ title = 'Source', width = 0.16 },
			{ title = 'Used', width = 0.12 },
		},
		entries = Entries,
		onDoubleClick = function(entry)
			if not ns:IsBuiltinProfile(entry.id) then
				ns:PromptText(L.Rename .. ' profile', ns:ProfileName(entry.id), function(name)
					ns:RenameProfile(entry.id, name)
					Manager:Update(entry.id)
				end)
			end
		end,
		buttons = {
			{ icon = 'Add', title = 'New', tip = 'Create a profile from the Bagshui template.', onClick = function() NewProfile('Bagshui', 'New Profile') end },
			{ icon = 'Duplicate', title = 'Duplicate', enabled = function(e) return e end,
			  onClick = function(e) NewProfile(e.id, format('%s (Copy)', ns:ProfileName(e.id))) end },
			{ icon = 'Edit', title = L.Rename, enabled = function(e) return e and not ns:IsBuiltinProfile(e.id) end,
			  onClick = function(e)
				ns:PromptText(L.Rename .. ' profile', ns:ProfileName(e.id), function(name)
					ns:RenameProfile(e.id, name)
					Manager:Update(e.id)
				end)
			  end },
			{ icon = 'Replace', title = 'Replace', tip = 'Copy the Structure or Design of another profile into this one.',
			  enabled = function(e) return e and not ns:IsBuiltinProfile(e.id) end,
			  onClick = function(e, button) ReplaceMenu(button, e.id) end },
			{ icon = 'Delete', title = L.Delete, enabled = function(e) return e and not ns:IsBuiltinProfile(e.id) end,
			  onClick = function(e)
				local uses = ns:ProfileUses(e.id)
				ns:Confirm(format('Delete the profile "%s"?%s|nThis can\'t be undone.', ns:ProfileName(e.id),
					#uses > 0 and ('|nIt is used by: ' .. table.concat(uses, '; ')) or ''), function()
					ns:DeleteProfile(e.id)
					ns:EnsureStructures()
					Manager:Update()
				end, L.Delete)
			  end },
			{ icon = 'Share', title = 'Share', tip = 'Export this profile, with the custom categories and sort orders it uses.', gap = true,
			  enabled = function(e) return e and not ns:IsBuiltinProfile(e.id) end,
			  onClick = function(e) ns:OpenShare('Profile', e.id) end },
			{ icon = 'Import', title = 'Import', onClick = function() ns:OpenImport() end },
		},
	})
	Manager.list.sortColumn = 1

	local footer = Manager.footer
	Manager.useButtons = {}
	local last
	for _, frameId in ipairs(ns.FRAMES) do
		local button = UI:Button(footer, 'Use for ' .. WindowName(frameId), 140, function()
			local entry = Manager.list:Selected()
			if entry and not ns:IsBuiltinProfile(entry.id) then
				ns:UseProfile(frameId, IsShiftKeyDown() and 'Structure' or (IsControlKeyDown() and 'Design') or nil, entry.id)
				Manager:Update(entry.id)
			end
		end, 'Use for ' .. WindowName(frameId), 'This character\'s ' .. WindowName(frameId) .. ' use the selected profile for Structure and Design.|nShift+click: Structure only. Ctrl+click: Design only.')
		button:SetPoint('TOPLEFT', last or footer, last and 'TOPRIGHT' or 'TOPLEFT', last and UI.SPACING or 0, -2)
		Manager.useButtons[frameId] = button
		last = button
	end
	Manager.current = UI:Text(footer, '', 'GameFontDisableSmall')
	Manager.current:SetPoint('TOPLEFT', 0, -28)
	Manager.current:SetPoint('RIGHT', footer, 'RIGHT', 0, 0)
	Manager.current:SetWordWrap(true)

	Manager.cfg.onUpdate = function(window)
		local entry = window.list:Selected()
		for _, button in pairs(window.useButtons) do
			button:SetEnabled(entry and not ns:IsBuiltinProfile(entry.id) or false)
		end
		local parts = {}
		for _, frameId in ipairs(ns.FRAMES) do
			local s, d = ns.char.profiles[frameId].Structure, ns.char.profiles[frameId].Design
			tinsert(parts, format('%s: %s / %s', WindowName(frameId), ns:ProfileName(s), ns:ProfileName(d)))
		end
		window.current:SetText('* This character (Structure / Design): ' .. table.concat(parts, '; '))
	end
	ns.ProfileManager = Manager
end

function ns:OpenProfiles(selectId)
	if not Manager then BuildManager() end
	Manager:Show()
	Manager:Raise()
	Manager:Update(selectId)
end

function ns:OnProfilesChanged()
	if Manager and Manager:IsShown() then Manager:Update() end
	if self.Settings and self.Settings.window and self.Settings.window:IsShown() then self.Settings:Refresh() end
end


--[[ Settings window entries ]]--

local function ProfileMenu(ptype)
	return function(root, frameId, set)
		for _, id in ipairs(ns:ProfileIds()) do
			root:CreateRadio(ns:ProfileName(id), function() return ns.char.profiles[frameId][ptype] == id end, function()
				ns:UseProfile(frameId, IsShiftKeyDown() and nil or ptype, id)
			end)
		end
		root:CreateDivider()
		root:CreateTitle(GRAY .. 'Shift+click to use for Structure and Design.|r')
		root:CreateButton(L.Manage .. '…', function() ns:OpenProfiles(ns.char.profiles[frameId][ptype]) end)
	end
end

ns:AddSetting('structure', {
	type = 'dropdown', label = 'Structure Profile', first = true, apply = 'none',
	tip = 'Profile to use for Structure (how this window is organized: groups, rows and their categories).',
	text = function(frameId) return ns:ProfileName(ns:ActiveProfileId(frameId, 'Structure')) end,
	menu = ProfileMenu('Structure'),
})
ns:AddSetting('sizing', {
	type = 'dropdown', label = 'Design Profile', first = true, apply = 'none',
	tip = 'Profile to use for Design (how this window looks: sizes, colors and view options).',
	text = function(frameId) return ns:ProfileName(ns:ActiveProfileId(frameId, 'Design')) end,
	menu = ProfileMenu('Design'),
})

for _, ptype in ipairs(ns.PROFILE_TYPES) do
	ns:AddSetting('general', {
		type = 'dropdown', label = 'Default ' .. ptype .. ' Profile', apply = 'none',
		tip = 'Profile to use for new characters.',
		text = function() return ns:ProfileName(ns.db.defaultProfile[ptype]) end,
		menu = function(root)
			for _, id in ipairs(ns:ProfileIds(true)) do
				root:CreateRadio(ns:ProfileName(id), function() return ns.db.defaultProfile[ptype] == id end, function()
					ns.db.defaultProfile[ptype] = id
					if ns:IsBuiltinProfile(id) then ns.db.createNewProfile[ptype] = true end
					ns.Settings:Refresh()
				end)
			end
		end,
	})
	ns:AddSetting('general', {
		type = 'check', label = 'Copy ' .. ptype .. ' for new characters', apply = 'none',
		tip = 'Give each new character its own copy of the default profile instead of sharing it.',
		get = function() return ns.db.createNewProfile[ptype] end,
		set = function(_, v) ns.db.createNewProfile[ptype] = v end,
		enabled = function() return not ns:IsBuiltinProfile(ns.db.defaultProfile[ptype]) end,
	})
end

ns:AddSetting('general', {
	type = 'button', label = L.Profiles .. '…', tip = 'Create, copy, rename, delete and share profiles.', apply = 'none',
	set = function() ns:OpenProfiles() end,
})
