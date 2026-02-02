local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ToolFramework = require(ReplicatedStorage.Modules.Common.ToolFramework)

local function onToolAdded(player: Player, tool: Tool): ()
	ToolFramework.hydrateTool(tool, "Pickaxe")
end

ToolFramework.onToolAdded(onToolAdded, {
	Tag = "Pickaxe",
})