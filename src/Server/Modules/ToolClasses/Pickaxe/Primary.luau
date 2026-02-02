local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ToolFramework = require(ReplicatedStorage.Modules.Common.ToolFramework)
return ToolFramework.defineBindServer({
	onBind = function()
		print('bind server')
		return {
			use = function(tool: ToolFramework.CustomTool, id, trove): ()
				if tool:HasCooldown(id) then return end
				tool:DoCooldown(id)
				tool:RegisterUse(id)
				print(tool, id, trove)
			end,
		}
	end,
})