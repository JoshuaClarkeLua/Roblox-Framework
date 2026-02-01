--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ToolFramework = require(ReplicatedStorage.Modules.Common.ToolFramework)
local Trove = require(ReplicatedStorage.Packages.Trove)
return ToolFramework.defineAbility({
	getConfig = function()
		return {
			UseMaxHits = 1,
			UseCooldown = 1,
			UseDuration = 2,
			Range = 10,
		}
	end,

	bind = function(tool: ToolFramework.CustomTool, id: string)
		return ToolFramework.makeSimpleAbilityBind(tool.Tool, id, function()
			return function(
				tool: ToolFramework.CustomTool,
				id: string,
				trove: Trove.Trove,
				inputState: Enum.UserInputState,
				inputObject: InputObject
			)
				-- if not tool:CanUse(id) then return end
				tool:RegisterUse(id)
				print('used mine ability')
			end
		end, {
			Controls = { Enum.KeyCode.E },
		})
	end,
})
