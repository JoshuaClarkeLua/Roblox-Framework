local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ToolFramework = require(ReplicatedStorage.Modules.Common.ToolFramework)
return ToolFramework.defineAbilityServer({
	use = function(tool, id, trove): ()
		print(tool, id, trove)
	end,
})