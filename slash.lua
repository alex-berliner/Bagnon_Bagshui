--[[
	Bagnon_Bagshui: slash commands
	/bagshui (alias /bshui)
--]]

local ADDON, ns = ...
if ns.disabled then return end

local HELP = {
	'/bagshui - turn the Bagshui look on or off',
	'/bagshui reset - reset the bag and bank structure (groups and rows)',
	'/bagshui resetall - also forget item assignments, hidden items and custom categories',
	'/bagshui edit - toggle Edit Mode in the bags',
	'/bagshui settings - open the settings window',
	'/bagshui catalog [search] - account-wide inventory',
	'/bagshui columns <n> - maximum item columns per row in the bags',
}

local function Slash(msg)
	if not ns.db then return end
	local command, arg = strsplit(' ', strtrim(strlower(msg or '')), 2)

	if command == '' then
		ns.db.enabled = not ns.db.enabled
		ns:Print(ns.db.enabled and 'on' or 'off (Bagnon layout restored)')
		ns:ApplyEnabled()

	elseif command == 'reset' or command == 'resetall' then
		for _, id in ipairs(ns.FRAMES) do
			ns:ResetStructure(id)
		end
		if command == 'resetall' then
			wipe(ns.db.assignments)
			wipe(ns.db.hiddenItems)
			wipe(ns.db.customCategories)
		end
		ns:EnsureStructures()
		ns:Print(command == 'resetall' and 'structure, assignments and custom categories reset.' or 'structure reset.')
		ns:Refresh(true)

	elseif command == 'edit' then
		local frame = ns:GetFrame('inventory')
		if not (frame and frame:IsShown()) then
			frame = ns.Bagnon.Frames:Show('inventory')
		end
		if frame and ns:IsActive(frame) then
			ns:SetEditMode(frame, not ns:State(frame).editMode)
		end

	elseif command == 'settings' or command == 'config' then
		ns:ToggleSettings()

	elseif command == 'catalog' then
		local search = strtrim(((msg or ''):gsub('^%s*%S+', '', 1)))
		if search ~= '' then ns:OpenCatalog(search) else ns:ToggleCatalog() end

	elseif command == 'columns' and tonumber(arg) then
		ns.db.settings.windowMaxColumns = max(4, min(40, floor(tonumber(arg))))
		ns:Print('maximum columns:', ns.db.settings.windowMaxColumns)
		ns:Refresh(false)

	else
		for _, line in ipairs(HELP) do
			ns:Print(line)
		end
	end
end

SLASH_BAGNONBAGSHUI1 = '/bagshui'
SLASH_BAGNONBAGSHUI2 = '/bshui'
SlashCmdList.BAGNONBAGSHUI = Slash
