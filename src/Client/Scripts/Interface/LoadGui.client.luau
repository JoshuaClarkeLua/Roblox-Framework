local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LuaUtil = require(ReplicatedStorage.Modules.Utils.LuaUtil)

local GUI_MODULES = ReplicatedStorage.Interface.Views

-- Load gui modules
for _, module in pairs(GUI_MODULES:GetChildren()) do
	if not module:IsA("ModuleScript") then
		continue
	end
	local success, gui = pcall(LuaUtil.noYield, require, module)
	if not success and gui then
		warn(`Gui module failed to load '{module:GetFullName()}': {gui}`)
	else
		local init = gui.init
		if type(init) ~= "function" then
			warn(`Gui module '{module:GetFullName()}' does not have an init function!`)
		else
			local success, err = pcall(LuaUtil.noYield, init)
			if not success and err then
				warn(`Gui module error '{module:GetFullName()}': {err}`)
			end
		end
	end
end
workspace:SetAttribute("GuiLoaded", true)