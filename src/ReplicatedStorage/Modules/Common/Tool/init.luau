--[=[
	@class ToolCommon
	@tag Tool
]=]
local ToolCommon = {}

-- Services
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Imports
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)

-- Types
export type Filter = {
	name: (string | (name: string) -> boolean)?,
	tool: (Tool | (tool: Tool) -> boolean)?,
	player: Player?,
	ancestor: Instance?,
	clientAllPlayers: boolean?,
}
export type HitData = {
	Instance: BasePart,
	Normal: Vector3?,
	Material: Enum.Material?,
	Position: Vector3?,
}
export type DamageInfo = {
	Tool: Tool,
}
export type AbilityConfig = {
	maxRange: number?,
	useDuration: number?,
	useCooldown: number?,
	useMaxHits: number?,
}

--VARIABLES------------------------------------------
local initialized = false
-- Remotes
local Remotes: Folder
local useRemote: RemoteEvent
local hitRemote: RemoteEvent
local cancelRemote: RemoteEvent
-- Signals
local onUse = Signal.new() :: Signal.Signal<Player, Tool, string>
local onHit = Signal.new() :: Signal.Signal<Player, Tool, string, HitData>
local onCancel = Signal.new() :: Signal.Signal<Player, Tool, string>
local onToolAdded = Signal.new() :: Signal.Signal<Player, Tool>
local onToolRemoved = Signal.new() :: Signal.Signal<Player, Tool>
local sessions = {} :: { [Player]: Session }

local function newSession(player: Player)
	local trove = Trove.new()
	local session = {
		trove = trove,
		toolParents = {} :: { [Instance]: Trove.Trove },
		tools = {} :: { [Tool]: RBXScriptConnection },
	}
	return session
end
export type Session = typeof(newSession(...))

local function checkFilter(player: Player, tool: Tool, filter: (Tool | Filter)?): boolean
	if not ToolCommon.playerOwnsTool(player, tool) then
		return false
	end
	if
		RunService:IsClient()
		and player ~= Players.LocalPlayer
		and (typeof(filter) ~= "table" or (not filter.clientAllPlayers and not filter.player))
	then
		return false
	end
	if not filter then
		return true
	elseif typeof(filter) == "Instance" and filter:IsA("Tool") then
		return tool == filter
	elseif typeof(filter) == "table" then
		if filter.tool then
			if type(filter.tool) == "function" then
				if not filter.tool(tool) then
					return false
				end
			elseif filter.tool ~= tool then
				return false
			end
		end
		if filter.player and player ~= filter.player then
			return false
		end
		if filter.ancestor and not tool:IsDescendantOf(filter.ancestor) then
			return false
		end
		if
			filter.name
			and (
				(type(filter.name) == "function" and not filter.name(tool.Name))
				or (type(filter.name) == "string" and filter.name ~= tool.Name)
			)
		then
			return false
		end
	else
		error("Invalid filter type")
	end
	return true
end

local function handleToolAdded(player: Player, tool: Tool): ()
	local session = sessions[player]
	if not session.tools[tool] then
		local conn
		conn = tool.AncestryChanged:Connect(function()
			if tool.Parent ~= player.Character and tool.Parent ~= player.Backpack then
				conn:Disconnect()
				session.tools[tool] = nil
				onToolRemoved:Fire(player, tool)
			end
		end)
		session.tools[tool] = conn
	end
	onToolAdded:Fire(player, tool)
end

local function listenForTools(player: Player, parent: Instance): ()
	local session = sessions[player]
	local trove = Trove.new()

	for _, tool in ipairs(parent:GetChildren()) do
		if tool:IsA("Tool") then
			task.spawn(handleToolAdded, player, tool)
		end
	end
	trove:Connect(parent.ChildAdded, function(inst: Instance)
		if inst:IsA("Tool") then
			handleToolAdded(player, inst)
		end
	end)
	trove:Connect(parent.AncestryChanged, function()
		if parent.Parent == nil then
			trove:Destroy()
		end
	end)
	trove:Add(function()
		session.toolParents[parent] = nil
	end)
	session.toolParents[parent] = trove
end

local function onPlayerAdded(player: Player): ()
	local session = newSession(player)
	sessions[player] = session

	if player.Backpack then
		task.spawn(listenForTools, player, player.Backpack)
	end
	if player.Character then
		task.spawn(listenForTools, player, player.Character)
	end
	session.trove:Connect(player.ChildAdded, function(inst: Instance)
		if inst:IsA("Backpack") then
			listenForTools(player, inst)
		end
	end)
	session.trove:Connect(player.CharacterAdded, function(character: Model)
		task.spawn(listenForTools, player, character)
	end)
	session.trove:Add(function()
		for _, trove in pairs(session.toolParents) do
			trove:Destroy()
		end
		for _, conn in pairs(session.tools) do
			conn:Disconnect()
			session.tools[conn] = nil
		end
	end)
end

local function onPlayerRemoving(player: Player): ()
	local session = sessions[player]
	if session then
		sessions[player] = nil
		session.trove:Destroy()
	end
end

local function fireRemote(remote: RemoteEvent?, ...): ()
	if RunService:IsServer() then
		error("fireRemote() is client-only!")
	end
	if not remote then
		return
	end
	remote:FireServer(...)
end

local function init(): ()
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

function ToolCommon.initServer(): ()
	if not RunService:IsServer() then
		error("initServer() is server-only!")
	end
	if initialized then
		return
	end
	initialized = true

	Remotes = Instance.new("Folder")
	Remotes.Name = "Remotes"
	useRemote, hitRemote, cancelRemote =
		Instance.new("RemoteEvent"),
		Instance.new("RemoteEvent"),
		Instance.new("RemoteEvent")
	useRemote.Name = "Use"
	hitRemote.Name = "Hit"
	cancelRemote.Name = "Cancel"
	useRemote.Parent = Remotes
	hitRemote.Parent = Remotes
	cancelRemote.Parent = Remotes
	Remotes.Parent = script
	init()
end

function ToolCommon.initClientAsync(): ()
	if not RunService:IsClient() then
		error("initClientAsync() is client-only!")
	end
	if initialized then
		return
	end
	initialized = true
	
	Remotes = script:WaitForChild("Remotes")
	useRemote, hitRemote, cancelRemote =
		Remotes:WaitForChild("Use") :: RemoteEvent,
		Remotes:WaitForChild("Hit") :: RemoteEvent,
		Remotes:WaitForChild("Cancel") :: RemoteEvent
	init()
end

--[=[
	@function onToolAdded
	@within ToolCommon

	Listens for tools being added to or removed from a player's backpack or character.
	On the client, it will only listen for tools added to the local player's backpack or character.

	@param listener (player: Player, tool: Tool, cleanupTrove: Trove.Trove) -> () - Function to call when a tool is added. cleanupTrove is destroyed when the filter is no longer met.
	@param filter Filter? - Filter to use to determine if the tool should be listened for.
	@return Trove - Cleanup trove.
]=]
function ToolCommon.onToolAdded(
	listener: (player: Player, tool: Tool, cleanupTrove: Trove.Trove) -> (),
	filter: Filter?
): Trove.Trove
	local trove = Trove.new()
	local existingTools = {} :: { [Tool]: Trove.Trove }
	local function addTool(player: Player, tool: Tool): ()
		if existingTools[tool] then
			return
		end
		local toolTrove = Trove.new()
		existingTools[tool] = toolTrove
		listener(player, tool, toolTrove)
		if not checkFilter(player, tool, filter) then
			existingTools[tool] = nil
			toolTrove:Destroy()
		end
	end

	local function removeTool(player: Player, tool: Tool): ()
		local toolTrove = existingTools[tool]
		if not toolTrove then
			return
		end
		existingTools[tool] = nil
		toolTrove:Destroy()
	end

	local function _onToolAdded(player: Player, tool: Tool)
		if checkFilter(player, tool, filter) then
			addTool(player, tool)
		else
			removeTool(player, tool)
		end
	end

	for player, session in pairs(sessions) do
		for tool in pairs(session.tools) do
			task.spawn(_onToolAdded, player, tool)
		end
	end
	trove:Connect(onToolAdded, _onToolAdded)
	trove:Connect(onToolRemoved, function(player: Player, tool: Tool)
		removeTool(player, tool)
	end)

	return trove
end

--[=[
	@function getPlayerFromTool
	@within ToolCommon

	Gets the player that owns the tool (i.e. it's in the character or backpack of the player).

	@param tool Tool - Tool to get the player from.
	@return Player? - Player that is holding the tool.
]=]
function ToolCommon.getPlayerFromTool(tool: Tool): Player?
	local parent = tool.Parent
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

--[=[
	@function bindEquip
	@within ToolCommon

	Binds callback to Tool.Equipped.
	Cleanup happens when the tool is unequipped.

	@param tool Tool - Tool to bind the callback to.
	@param callback () -> () - Callback to bind to the Tool.Equipped event.
	@param cleanup (() -> () | Trove.Trove)? - Cleanup to run when the tool is unequipped.
	@return () -> () - Cleanup function.
]=]
function ToolCommon.bindEquip(tool: Tool, callback: () -> (), unequippedCleanup: (() -> () | Trove.Trove)?): () -> ()
	if not tool:IsDescendantOf(game) then
		error("Tool has invalid parent")
	end
	if ToolCommon.isEquipped(tool) then
		task.spawn(callback)
	end
	local equipConn = tool.AncestryChanged:Connect(function()
		local parent = tool.Parent
		if parent and not parent:IsA("Backpack") and Players:GetPlayerFromCharacter(parent) then
			callback()
		end
	end)
	local unequipConn = tool.Unequipped:Connect(function()
		if type(unequippedCleanup) == "function" then
			unequippedCleanup()
		elseif unequippedCleanup then
			unequippedCleanup:Destroy()
		end
	end)
	return function()
		equipConn:Disconnect()
		unequipConn:Disconnect()
	end
end

--[=[
	@function bindActivated
	@within ToolCommon
	@client

	Binds a callback to Tool.Activated event and sets the last activated attribute.

	@param tool Tool - The tool to bind the callback to.
	@param callback (tool: Tool) -> () - The callback to bind to the Tool.Activated event.
	@return RBXScriptConnection - Cleanup connection.
]=]
function ToolCommon.bindActivated(tool: Tool, callback: (tool: Tool) -> ()): RBXScriptConnection
	if RunService:IsServer() then
		error("Cannot use bindActivated() on the server")
	end
	return tool.Activated:Connect(function()
		local t = workspace:GetServerTimeNow()
		callback(tool)
		tool:SetAttribute(ToolCommon.ATTRIBUTES.LAST_ACTIVATED, t)
	end)
end

--[=[
	@function onToolUse
	@within ToolCommon
	@server

	Listens for tools being used.
	Can only be used on the server.

	@param listener (player: Player, tool: Tool, ability: string) -> () - The function to call when a tool is used.
	@param filter Filter? - The filter to use to determine if the tool should be listened for.
	@return RBXScriptConnection - Cleanup connection.
]=]
function ToolCommon.onToolUse(
	listener: (player: Player, tool: Tool, ability: string) -> (),
	filter: (Tool | Filter)?
): RBXScriptConnection
	return onUse:Connect(function(player: Player, tool: Tool, ability: string)
		if checkFilter(player, tool, filter) then
			listener(player, tool, ability)
		end
	end)
end

function ToolCommon.onToolCancel(
	listener: (player: Player, tool: Tool, ability: string) -> (),
	filter: (Tool | Filter)?
): RBXScriptConnection
	if RunService:IsClient() then
		error("Cannot use onToolCancel() on the client")
	end
	return onCancel:Connect(function(player: Player, tool: Tool, ability: string)
		if checkFilter(player, tool, filter) then
			listener(player, tool, ability)
		end
	end)
end

--[=[
	@function registerUse
	@within ToolCommon

	Registers a tool being used on the server.
	Ignores if the tool is on cooldown.

	@param ability string - Ability to register.
]=]
function ToolCommon.registerUse(ability: string): boolean
	if RunService:IsServer() then
		error("Cannot use registerUse() on the server")
	end
	if typeof(ability) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(ability))
	end
	local tool = ToolCommon.getPlayerEquippedTool(Players.LocalPlayer)
	if not tool or not ToolCommon.canUse(tool, ability) then
		return false
	end
	local t = workspace:GetServerTimeNow()
	ToolCommon.setAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.LAST_USE, t)
	ToolCommon.setAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.USE_HITS, 0)
	fireRemote(useRemote, ability)
	onUse:Fire(Players.LocalPlayer, tool, ability)
	return true
end

function ToolCommon.cancelUse(player: Player, tool: Tool, ability: string): ()
	if not ToolCommon.hasAbility(tool, ability) then
		return
	end
	local now = workspace:GetServerTimeNow()
	ToolCommon.setAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.USE_CANCELED, now)
	if RunService:IsClient() then
		fireRemote(cancelRemote, tool, ability)
	end
	onCancel:Fire(player, tool, ability)
end

--[=[
	@function onToolHit
	@within ToolCommon
	@server

	Listens for hits on the server.
	NOTE: This does not run hit validation.

	@param listener (player: Player, tool: Tool, ability: string, hitPart: BasePart) -> () - Callback to call when a hit is registered.
	@param filter Filter? - Filter to use to determine if the tool should be listened for.
	@return RBXScriptConnection - Event connection
]=]
function ToolCommon.onToolHit(
	listener: (player: Player, tool: Tool, ability: string, hitData: HitData) -> (),
	filter: (Tool | Filter)?
): RBXScriptConnection
	if RunService:IsClient() then
		error("ToolCommon.onToolHit() is server only")
	end
	return onHit:Connect(function(player: Player, tool: Tool, ability: string, hitData: HitData)
		if checkFilter(player, tool, filter) then
			listener(player, tool, ability, hitData)
		end
	end)
end

--[=[
	@function registerHit
	@within ToolCommon
	@client

	Registers a hit on the server.

	@param hitPart BasePart - Part that was hit.
]=]
function ToolCommon.registerHit(ability: string, hitPart: BasePart | RaycastResult): ()
	if RunService:IsServer() then
		error("ToolCommon.registerHit() is client only")
	end
	local hitData
	if typeof(hitPart) == "Instance" then
		hitData = {
			Instance = hitPart,
		}
	elseif typeof(hitPart) == "RaycastResult" then
		hitData = {
			Instance = hitPart.Instance,
			Normal = hitPart.Normal,
			Material = hitPart.Material,
			Position = hitPart.Position,
		}
	end
	fireRemote(hitRemote, ability, hitData)
	local tool = ToolCommon.getPlayerEquippedTool(Players.LocalPlayer)
	onHit:Fire(Players.LocalPlayer, tool, ability, hitData)
end

--[=[
	@function canHit
	@within ToolCommon

	Checks if the tool is currently being used.

	@param tool Tool - Tool to check.
	@param ability string - Ability to check the use for.
	@return boolean - Whether the tool is being used.
]=]
function ToolCommon.canHit(tool: Tool, ability: string): boolean
	if not ToolCommon.hasAbility(tool, ability) then
		if RunService:IsStudio() then
			warn("Tool does not have ability: " .. ability)
		end
		return false
	end
	local t = workspace:GetServerTimeNow()
	local lastUse = ToolCommon.getLastUse(tool, ability)
	if not lastUse then
		return false
	end
	local useDuration = ToolCommon.getUseDuration(tool, ability)
	local useMaxHits = ToolCommon.getUseMaxHits(tool, ability)
	local useHits = ToolCommon.getUseHits(tool, ability)
	return t - lastUse < useDuration and useHits < useMaxHits
end

function ToolCommon.canUse(tool: Tool, ability: string): boolean
	local char = tool.Parent
	if not char then
		return false
	end
	if not ToolCommon.hasAbility(tool, ability) then
		return false
	end
	return not ToolCommon.isOnCooldown(tool, ability)
end

function ToolCommon.isUsing(tool: Tool, ability: string): boolean
	if not ToolCommon.hasAbility(tool, ability) then
		return false
	end
	local t = workspace:GetServerTimeNow()
	local lastUse = ToolCommon.getLastUse(tool, ability)
	local lastCancel = ToolCommon.getLastCancel(tool, ability)
	if not lastUse or lastCancel > lastUse then
		return false
	end
	local useDuration = ToolCommon.getUseDuration(tool, ability)
	return t - lastUse < useDuration
end

--[=[
	@function isOnCooldown
	@within ToolCommon

	Checks if the tool is on cooldown.

	@param tool Tool - Tool to check.
	@param ability string - Ability to check the cooldown for.
	@return boolean - Whether the tool is on cooldown.
]=]
function ToolCommon.isOnCooldown(tool: Tool, ability: string): boolean
	local t = workspace:GetServerTimeNow()
	local lastUse = ToolCommon.getLastUse(tool, ability)
	if not lastUse then
		return false
	end
	local useCooldown = ToolCommon.getUseCooldown(tool, ability)
	return t - lastUse < useCooldown
end

--[=[
	@function checkFilter
	@within ToolCommon

	Checks if the filter is met for a tool.

	@param tool Tool - Tool to check.
	@param filter (Tool | Filter)? - Filter to check.
	@return boolean
]=]
function ToolCommon.checkFilter(tool: Tool, filter: (Tool | Filter)?): boolean
	local player = ToolCommon.getPlayerFromTool(tool)
	if not player then
		return false
	end
	return checkFilter(player, tool, filter)
end

function ToolCommon.getUseDuration(tool: Tool, ability: string): number
	return ToolCommon.getAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.USE_DURATION) or math.huge
end

function ToolCommon.getUseCooldown(tool: Tool, ability: string): number
	return ToolCommon.getAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.USE_COOLDOWN) or 0
end

function ToolCommon.getUseMaxHits(tool: Tool, ability: string): number
	return ToolCommon.getAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.USE_MAX_HITS) or math.huge
end

function ToolCommon.getUseHits(tool: Tool, ability: string): number
	return ToolCommon.getAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.USE_HITS) or 0
end

function ToolCommon.getLastUse(tool: Tool, ability: string): number?
	return ToolCommon.getAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.LAST_USE)
end

function ToolCommon.getLastCancel(tool: Tool, ability: string): number?
	return ToolCommon.getAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.USE_CANCELED) or -math.huge
end

function ToolCommon.getLastActivated(tool: Tool, ability: string): number
	return ToolCommon.getAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.LAST_ACTIVATED) or 0
end

function ToolCommon.setAbilityConfig(tool: Tool, ability: string, config: AbilityConfig?): ()
	if config then
		local configStr = HttpService:JSONEncode(config)
		tool:SetAttribute(`ability_{ability}`, configStr)
	end
end

function ToolCommon.setAbilityConfigs(tool: Tool, abilities: { [string]: AbilityConfig }): ()
	for name in pairs(tool:GetAttributes()) do
		if name:find("ability_") then
			tool:SetAttribute(name, nil)
		end
	end
	for id, config in pairs(abilities) do
		ToolCommon.setAbilityConfig(tool, id, config)
	end
end

function ToolCommon.getAbilityConfig(tool: Tool, ability: string): AbilityConfig
	local configStr = tool:GetAttribute(`ability_{ability}`)
	if not configStr then
		error(`Ability does not exist: '{ability}'`)
	end
	return HttpService:JSONDecode(configStr)
end

function ToolCommon.getAbilityAttribute(tool: Tool, ability: string, attribute: string): any
	local config = ToolCommon.getAbilityConfig(tool, ability)
	return config[attribute]
end

function ToolCommon.setAbilityAttribute(tool: Tool, ability: string, attribute: string, value: any): ()
	local config = ToolCommon.getAbilityConfig(tool, ability)
	config[attribute] = value
	ToolCommon.setAbilityConfig(tool, ability, config)
end

function ToolCommon.observeAbilityAttribute(
	tool: Tool,
	ability: string,
	attribute: string,
	observer: (value: any) -> ()
): RBXScriptConnection
	local last = ToolCommon.getAbilityAttribute(tool, ability, attribute)
	task.spawn(observer, last)
	return tool:GetAttributeChangedSignal(`ability_{ability}`):Connect(function()
		local config = ToolCommon.getAbilityConfig(tool, ability)
		if config[attribute] ~= last then
			last = config[attribute]
			task.spawn(observer, last)
		end
	end)
end

function ToolCommon.hasAbility(tool: Tool, ability: string): boolean
	return tool:GetAttribute(`ability_{ability}`) ~= nil
end

function ToolCommon._listenForUseRemote(listener: (player: Player, ability: string) -> ()): ()
	if RunService:IsClient() then
		error("ToolCommon._listenForUseRemote() is server only")
	end
	if not initialized then
		error("ToolCommon not initialized!")
	end
	return useRemote.OnServerEvent:Connect(listener)
end

function ToolCommon._listenForHitRemote(listener: (player: Player, ability: string, hitData: HitData) -> ()): ()
	if RunService:IsClient() then
		error("ToolCommon._listenForHitRemote() is server only")
	end
	if not initialized then
		error("ToolCommon not initialized!")
	end
	return hitRemote.OnServerEvent:Connect(listener)
end

function ToolCommon._listenForCancelRemote(listener: (player: Player, tool: Tool, ability: string) -> ()): ()
	if RunService:IsClient() then
		error("ToolCommon._listenForCancelRemote() is server only")
	end
	if not initialized then
		error("ToolCommon not initialized!")
	end
	return cancelRemote.OnServerEvent:Connect(listener)
end

ToolCommon.ATTRIBUTES = {}
ToolCommon.ATTRIBUTES.LAST_USE = "lastUse"
ToolCommon.ATTRIBUTES.LAST_ACTIVATED = "lastActivated"
ToolCommon.ATTRIBUTES.USE_HITS = "useHits"
ToolCommon.ATTRIBUTES.USE_CANCELED = "useCanceled"
ToolCommon.ATTRIBUTES.USE_DURATION = "useDuration"
ToolCommon.ATTRIBUTES.USE_COOLDOWN = "useCooldown"
ToolCommon.ATTRIBUTES.USE_MAX_HITS = "useMaxHits"
ToolCommon.ATTRIBUTES.BIND = "bind"
ToolCommon.Events = {
	OnUse = onUse,
	OnHit = onHit,
	OnCancel = onCancel,
}
return ToolCommon
