local ToolFramework = {}

local Tool = require(script.Tool)

function ToolFramework.giveTool(player: Player, tool: Tool, equip: boolean?): Tool.CustomTool
	local backpack = player:FindFirstChild("Backpack")
	local character = player.Character
	if not backpack then
		error("giveTool() failed: Player.Backpack does not exist!")
	end
	if not character then
		error("giveTool() failed: Player.Character is nil!")
	end

	tool.Parent = equip and character or backpack
	return Tool.new(tool)
end

return ToolFramework