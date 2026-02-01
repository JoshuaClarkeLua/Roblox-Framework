local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ToolCommon = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolCommon)
local ToolNetwork = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolNetwork)
local ToolBind = {}

type Filter = ToolCommon.Filter
type HitData = ToolNetwork.HitData

--[=[
	@function bindUse
	@within ToolBind
	@server

	Listens for tools being used.
	Can only be used on the server.

	@param listener (player: Player, tool: Tool, ability: string) -> () - The function to call when a tool is used.
	@param filter Filter? - The filter to use to determine if the tool should be listened for.
	@return RBXScriptConnection
]=]
function ToolBind.bindUse(
	listener: (player: Player, tool: Tool, ability: string) -> (),
	filter: (Tool | Filter)?
): RBXScriptConnection
	return ToolNetwork.Events.OnUse:Connect(function(player: Player, tool: Tool, ability: string)
		if ToolCommon.checkFilter(player, tool, filter) then
			listener(player, tool, ability)
		end
	end)
end

--[=[
	@function bindHit
	@within ToolBind
	@server

	Listens for hits on the server.
	NOTE: This does not run hit validation.

	@param listener (player: Player, tool: Tool, ability: string, hitPart: BasePart) -> () - Callback to call when a hit is registered.
	@param filter Filter? - Filter to use to determine if the tool should be listened for.
	@return RBXScriptConnection
]=]
function ToolBind.bindHit(
	listener: (player: Player, tool: Tool, ability: string, hitData: HitData) -> (),
	filter: (Tool | Filter)?
): RBXScriptConnection
	return ToolNetwork.Events.OnHit:Connect(function(player: Player, tool: Tool, ability: string, hitData: HitData)
		if ToolCommon.checkFilter(player, tool, filter) then
			listener(player, tool, ability, hitData)
		end
	end)
end

--[=[
	@function bindCancel
	@within ToolBind

	Binds a callback to Tool canceled event.

	@param listener (player: Player, tool: Tool, ability: string) -> () -- Callback to call when a tool use is canceled.
	@param filter Filter? -- Filters tools to listen for.
	@return RBXScriptConnection
]=]
function ToolBind.bindCancel(
	listener: (player: Player, tool: Tool, ability: string) -> (),
	filter: (Tool | Filter)?
): RBXScriptConnection
	return ToolNetwork.Events.OnCancel:Connect(function(player: Player, tool: Tool, ability: string)
		if ToolCommon.checkFilter(player, tool, filter) then
			listener(player, tool, ability)
		end
	end)
end

return ToolBind