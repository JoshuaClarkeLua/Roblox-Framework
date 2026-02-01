--[=[
	@class ToolCommon
	@tag Tool
]=]
local ToolCommon = {}

-- Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- Types
export type Filter = {
	Name: string?,
	Tag: string?,
	Tool: (Tool | (tool: Tool) -> boolean)?,
	Player: Player?,
	Ancestor: Instance?,
	LocalOnly: boolean?,
}

--[=[
	@function getToolPlayer
	@within ToolCommon

	Gets the player that owns the tool (i.e. it's in the character or backpack of the player).

	@param tool Tool - Tool to get the player from.
	@return Player? - Player that is holding the tool.
]=]
function ToolCommon.getToolPlayer(tool: Tool): Player?
	local parent = tool.Parent
	if not parent then return end
	if parent:IsA("Backpack") then
		return parent.Parent
	elseif parent:IsA("Model") then
		return Players:GetPlayerFromCharacter(parent)
	end
	return nil
end

--[=[
	@function isEquipped
	@within ToolCommon

	Checks if a tool is equipped.

	@param tool Tool - Tool to check.
	@return boolean - Whether the tool is equipped.
]=]
function ToolCommon.isEquipped(tool: Tool): boolean
	if not tool.Parent or tool.Parent:IsA("Backpack") then
		return false
	end
	local char = tool.Parent
	return char and char:IsA("Model") and Players:GetPlayerFromCharacter(char)
end

function ToolCommon.isEquippedByPlayer(tool: Tool, player: Player): boolean
	if ToolCommon.getToolPlayer(tool) ~= player then
		return false
	end
	return ToolCommon.isEquipped(tool)
end

--[=[
	@function getPlayerEquippedTool
	@within ToolCommon

	Gets the tool that the player has equipped.
	Returns nil if the player is not alive.

	@param player Player - Player to get the equipped tool from.
	@return Tool? - Tool that the player has equipped.
]=]
function ToolCommon.getPlayerEquippedTool(player: Player): Tool?
	local char = player.Character
	local humanoid = char and char:FindFirstChildWhichIsA("Humanoid")
	if not char or not humanoid or humanoid.Health <= 0 then
		return
	end
	return char:FindFirstChildWhichIsA("Tool")
end

--[=[
	@function playerOwnsTool
	@within ToolCommon

	Returns true if a player owns a tool.

	@param player Player - Player to check.
	@param tool Tool - Tool to check.
	@return boolean - Whether the player owns the tool.
]=]
function ToolCommon.playerOwnsTool(player: Player, tool: Tool): boolean
	if not tool.Parent then
		return false
	end
	if tool.Parent:IsA("Backpack") then
		return tool.Parent.Parent == player
	end
	return tool.Parent == player.Character
end

function ToolCommon.checkFilter(player: Player, tool: Tool, filter: (Tool | Filter)?): boolean
	if not ToolCommon.playerOwnsTool(player, tool) then
		return false
	end
	if
		RunService:IsClient()
		and player ~= Players.LocalPlayer
		and (typeof(filter) ~= "table" or (filter.LocalOnly ~= false and not filter.player))
	then
		return false
	end
	if not filter then
		return true
	elseif typeof(filter) == "Instance" and filter:IsA("Tool") then
		return tool == filter
	elseif typeof(filter) == "table" then
		if filter.Tool then
			if type(filter.Tool) == "function" then
				if not filter.Tool(tool) then
					return false
				end
			elseif filter.Tool ~= tool then
				return false
			end
		end
		if filter.Player and player ~= filter.Player then
			return false
		end
		if filter.Ancestor and not tool:IsDescendantOf(filter.Ancestor) then
			return false
		end
		if filter.Tag and not tool:HasTag(filter.Tag) then
			return false
		end
		if filter.Name and filter.Name ~= tool.Name then
			return false
		end
	else
		error("Invalid filter type")
	end
	return true
end

return ToolCommon
