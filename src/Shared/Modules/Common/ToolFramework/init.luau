--[=[
	@class ToolFramework
	@tag Tool
]=]
local ToolFramework = {}

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Imports
local RobloxUtil = require(ReplicatedStorage.Modules.Utils.RobloxUtil)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)

-- Types
export type Filter = {
	Name: string?,
	Tag: string?,
	Tool: (Tool | (tool: Tool) -> boolean)?,
	Player: Player?,
	Ancestor: Instance?,
	LocalOnly: boolean?,
}
export type EventFilter = Filter & {
	event: string?,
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
	[any]: any,
	useMaxHits: number?,
	useCooldown: number?,
	useDuration: number?,
	range: number?,
}
export type AbilityBindCallback = (
	context: ToolContext,
	trove: Trove.Trove,
	inputState: Enum.UserInputState,
	inputObject: InputObject
) -> ()
export type Ability = {
	config: (tool: Tool) -> AbilityConfig,
	bind: (context: ToolContext) -> (() -> ())?,
}
export type AbilityServerCallbacks = {
	use: ((context: ToolContext, trove: any, ...any) -> ())?,
	hit: ((context: ToolContext, trove: any, hitData: any, ...any) -> ())?,
	cancel: ((context: ToolContext, trove: any) -> ())?,
}
export type AbilityServer = AbilityServerCallbacks & {
	onBind: ((context: ToolContext, bindTrove: Trove.Trove) -> AbilityServerCallbacks?)?,
}
export type AbilityModule = ModuleScript & {
	Server: ModuleScript?,
}
export type ToolContext = {
	Player: Player,
	Character: Model,
	Humanoid: Humanoid,
	Tool: Tool,
	Ability: string?,
}
export type ToolAbilityData = { [any]: any }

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
local onActivated = Signal.new() :: Signal.Signal<Player, Tool>
local onToolAdded = Signal.new() :: Signal.Signal<Player, Tool>
local onToolRemoved = Signal.new() :: Signal.Signal<Player, Tool>
local sessions = {} :: { [Player]: Session }

--ToolContext------------------------------------------
local ToolContext = {}
ToolContext.__index = ToolContext

function ToolContext.new(player: Player, character: Model, humanoid: Humanoid, tool: Tool, ability: string)
	local self = setmetatable({}, ToolContext)
	self.Player = player
	self.Character = character
	self.Humanoid = humanoid
	self.Tool = tool
	self.Ability = ability
	table.freeze(self)
	return self
end

function ToolContext:SetAbilityAttribute(attribute: string, value: any): ()
	ToolFramework.setAbilityAttribute(self.Tool, self.Ability, attribute, value)
end

function ToolContext:GetAbilityAttribute(attribute: string): any
	return ToolFramework.getAbilityAttribute(self.Tool, self.Ability, attribute)
end

function ToolContext:ClearAbilityAttributes(): ()
	ToolFramework.clearAbilityAttributes(self.Tool, self.Ability)
end



local function newSession(player: Player)
	local session = {
		toolParents = {} :: { [Instance]: () -> () },
		tools = {} :: { [Tool]: RBXScriptConnection },
		cleanup = {},
		Destroy = function(self): ()
			for _, obj in pairs(self.cleanup) do
				RobloxUtil.cleanup(obj)
			end
		end,
	}
	return session
end
export type Session = typeof(newSession(...))

local function checkFilter(player: Player, tool: Tool, filter: (Tool | Filter)?): boolean
	if not ToolFramework.playerOwnsTool(player, tool) then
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

local function handleToolAdded(player: Player, tool: Tool): ()
	local session = sessions[player]
	if not session.tools[tool] then
		local ancestryChangedConn
		local activatedConn
		local function cleanup()
			session.tools[tool] = nil
			ancestryChangedConn:Disconnect()
			activatedConn:Disconnect()
			onToolRemoved:Fire(player, tool)
		end
		ancestryChangedConn = tool.AncestryChanged:Connect(function()
			if tool.Parent ~= player.Character and tool.Parent ~= player.Backpack then
				cleanup()
			end
		end)
		activatedConn = tool.Activated:Connect(function()
			local now = workspace:GetServerTimeNow()
			onActivated:Fire(player, tool)
			tool:SetAttribute(ToolFramework.ATTRIBUTES.LAST_ACTIVATED, now)
		end)
		session.tools[tool] = cleanup
	end
	onToolAdded:Fire(player, tool)
end

local function listenForTools(player: Player, parent: Instance): ()
	local session = sessions[player]

	for _, tool in ipairs(parent:GetChildren()) do
		if tool:IsA("Tool") then
			task.spawn(handleToolAdded, player, tool)
		end
	end

	local childAddedConn
	local ancestryChangedConn
	local function cleanup()
		ancestryChangedConn:Disconnect()
		childAddedConn:Disconnect()
		session.toolParents[parent] = nil
	end
	childAddedConn = parent.ChildAdded:Connect(function(inst: Instance)
		if inst:IsA("Tool") then
			handleToolAdded(player, inst)
		end
	end)
	ancestryChangedConn = parent.AncestryChanged:Connect(function()
		if parent.Parent == nil then
			cleanup()
		end
	end)
	session.toolParents[parent] = cleanup
end

local function onPlayerAdded(player: Player): ()
	local session = newSession(player)
	sessions[player] = session

	if player:FindFirstChildWhichIsA("Backpack") then
		task.spawn(listenForTools, player, player.Backpack)
	end
	if player.Character then
		task.spawn(listenForTools, player, player.Character)
	end
	local childAddedConn = player.ChildAdded:Connect(function(inst: Instance)
		if inst:IsA("Backpack") then
			listenForTools(player, inst)
		end
	end)
	local characterAddedConn = player.CharacterAdded:Connect(function(character: Model)
		task.spawn(listenForTools, player, character)
	end)
	table.insert(session.cleanup, function()
		childAddedConn:Disconnect()
		characterAddedConn:Disconnect()
		for _, cleanup in pairs(session.toolParents) do
			cleanup()
		end
		for tool, cleanup in pairs(session.tools) do
			session.tools[tool] = nil
			cleanup()
		end
	end)
end

local function onPlayerRemoving(player: Player): ()
	local session = sessions[player]
	if session then
		sessions[player] = nil
		session:Destroy()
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

local function bindAbilitiesClient(tool: Tool): () -> ()
	if not RunService:IsClient() then
		error("bindAbilitiesClient() is client only")
	end

	local parent = tool.Parent
	local player
	if parent then
		if parent:IsA("Backpack") then
			player = parent.Parent
		elseif parent:IsA("Model") then
			player = Players:GetPlayerFromCharacter(parent)
		end
	end
	if not player then
		error("Player not found")
	end

	local abilities = ToolFramework.getAbilities(tool)

	-- Bind other abilities FIRST (need attributes to exist)
	local isDestroyed = false
	local cleanup
	for _, abilityName in ipairs(abilities) do
		local bind = ToolFramework.getAbilityBind(tool, abilityName)
		if typeof(bind) == "function" then
			task.spawn(function()
				cleanup = bind(ToolFramework.getToolContext(tool, abilityName))
				if isDestroyed == true then
					cleanup()
				end
			end)
		else
			error(`Invalid bind for ability "{abilityName}"`)
		end
	end
	

	-- cleanup
	return function()
		isDestroyed = true
		if cleanup then
			cleanup()
		end
	end
end

local function bindAbilitiesServer(tool: Tool): () -> ()
	if not RunService:IsServer() then
		error("bindAbilitiesServer() is server only")
	end
	local bindTrove = Trove.new()
	local abilities = ToolFramework.getAbilities(tool)
	

	-- Create troves for each ability (cleaned up on cancel/timeout)
	local abilityTroves = {}
	local abilityCallbacks = {}
	for _, abilityName in ipairs(abilities) do
		abilityTroves[abilityName] = bindTrove:Add(Trove.new())

		local module = ToolFramework.getAbilityModule(tool, abilityName)
		local abilityServer = require(module.Server)
		local callbacks
		if abilityServer.onBind then
			callbacks = abilityServer.onBind(ToolFramework.getToolContext(tool, abilityName), bindTrove)
			if callbacks then
				for key, value in pairs(abilityServer) do
					if key == "onBind" then continue end
					if callbacks[key] == nil then
						callbacks[key] = value
					end
				end
			end
		end
		abilityCallbacks[abilityName] = callbacks or abilityServer
	end

	-- Connect to ToolCommon events
	local function onUse(clientPlayer: Player, _, abilityName: string, ...: any): ()
		local callback = abilityCallbacks[abilityName].use
		if callback then
			callback(ToolFramework.getToolContext(tool, abilityName), abilityTroves[abilityName], ...)
		end
	end

	local function onHit(clientPlayer: Player, _, abilityName: string, hitData: HitData, ...: any): ()
		local callback = abilityCallbacks[abilityName].hit
		if callback then
			callback(ToolFramework.getToolContext(tool, abilityName), abilityTroves[abilityName], hitData, ...)
		end
	end

	local function onCancel(_, _, abilityName: string): ()
		local callback = abilityCallbacks[abilityName].cancel
		if callback then
			callback(ToolFramework.getToolContext(tool, abilityName), abilityTroves[abilityName])
		end
	end

	bindTrove:Add(ToolFramework.onToolUse(onUse, tool))
	bindTrove:Add(ToolFramework.onToolHit(onHit, tool))
	bindTrove:Add(ToolFramework.onToolCancel(onCancel, tool))

	-- Return cleanup function
	return function()
		bindTrove:Destroy()
	end
end

function ToolFramework.initServer(): ()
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
		Instance.new("RemoteEvent"), Instance.new("RemoteEvent"), Instance.new("RemoteEvent")
	useRemote.Name = "Use"
	hitRemote.Name = "Hit"
	cancelRemote.Name = "Cancel"
	useRemote.Parent = Remotes
	hitRemote.Parent = Remotes
	cancelRemote.Parent = Remotes
	Remotes.Parent = script
	init()
end

function ToolFramework.initClientAsync(): ()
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

function ToolFramework._listenForUseRemote(listener: (player: Player, ability: string) -> ()): ()
	if RunService:IsClient() then
		error("ToolFramework._listenForUseRemote() is server only")
	end
	if not initialized then
		error("ToolFramework not initialized!")
	end
	return useRemote.OnServerEvent:Connect(listener)
end

function ToolFramework._listenForHitRemote(listener: (player: Player, ability: string, hitData: HitData) -> ()): ()
	if RunService:IsClient() then
		error("ToolFramework._listenForHitRemote() is server only")
	end
	if not initialized then
		error("ToolFramework not initialized!")
	end
	return hitRemote.OnServerEvent:Connect(listener)
end

function ToolFramework._listenForCancelRemote(listener: (player: Player, tool: Tool, ability: string) -> ()): ()
	if RunService:IsClient() then
		error("ToolFramework._listenForCancelRemote() is server only")
	end
	if not initialized then
		error("ToolFramework not initialized!")
	end
	return cancelRemote.OnServerEvent:Connect(listener)
end

--[=[
	@function onToolAdded
	@within ToolFramework

	Listens for tools being added to or removed from a player's backpack or character.
	On the client, it will only listen for tools added to the local player's backpack or character.

	@param listener (player: Player, tool: Tool) -> (() -> ())? - Listener called when a tool is added. Can return a cleanup function.
	@param filter (Tool | Filter)? - Filter to use to determine if the tool should be listened for.
	@return () -> () - Cleanup function
]=]
function ToolFramework.onToolAdded(
	listener: (player: Player, tool: Tool) -> (() -> ())?,
	filter: (Tool | Filter)?
): () -> ()
	local existingTools = {} :: { [Tool]: () -> () }
	local function addTool(player: Player, tool: Tool): ()
		if existingTools[tool] then
			return
		end
		local isDestroyed = false
		local customCleanup
		local function cleanup()
			isDestroyed = true
			existingTools[tool] = nil
			if customCleanup then
				customCleanup()
			end
		end
		existingTools[tool] = cleanup
		customCleanup = listener(player, tool)
		if isDestroyed == true then
			if customCleanup then
				customCleanup()
			end
		elseif not checkFilter(player, tool, filter) then
			cleanup()
		end
	end

	local function removeTool(player: Player, tool: Tool): ()
		local toolCleanup = existingTools[tool]
		if not toolCleanup then
			return
		end
		toolCleanup()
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
	local onToolAddedConn = onToolAdded:Connect(_onToolAdded)
	local onToolRemovedConn = onToolRemoved:Connect(function(player: Player, tool: Tool)
		removeTool(player, tool)
	end)

	return function()
		onToolAddedConn:Disconnect()
		onToolRemovedConn:Disconnect()
	end
end

--[=[
	@function bindEquip
	@within ToolFramework

	Binds callback to Tool.Equipped.
	Cleanup happens when the tool is unequipped.

	@param tool Tool - Tool to bind the callback to.
	@param callback () -> () - Callback to bind to the Tool.Equipped event.
	@param unequippedCleanup (() -> ())? - Cleanup to run when the tool is unequipped.
	@return () -> () - Cleanup function.
]=]
function ToolFramework.bindEquip(tool: Tool, callback: () -> ()): RBXScriptConnection
	if not tool:IsDescendantOf(game) then
		error("Tool has invalid parent")
	end
	if ToolFramework.isEquipped(tool) then
		task.spawn(callback)
	end
	return tool.AncestryChanged:Connect(function()
		local parent = tool.Parent
		if parent and not parent:IsA("Backpack") and Players:GetPlayerFromCharacter(parent) then
			callback()
		end
	end)
end

--[=[
	@function bindUnequipped
	@within ToolFramework

	Binds a callback to Tool.Unequipped event.

	@param tool Tool - Tool to bind the callback to.
	@param callback () -> () - Callback to bind to the Tool.Unequipped event.
	@return RBXScriptConnection
]=]
function ToolFramework.bindUnequipped(tool: Tool, callback: () -> ()): RBXScriptConnection
	return tool.Unequipped:Connect(callback)
end

--[=[
	@function bindUse
	@within ToolFramework
	@server

	Listens for tools being used.
	Can only be used on the server.

	@param listener (player: Player, tool: Tool, ability: string) -> () - The function to call when a tool is used.
	@param filter Filter? - The filter to use to determine if the tool should be listened for.
	@return RBXScriptConnection
]=]
function ToolFramework.bindUse(
	listener: (player: Player, tool: Tool, ability: string) -> (),
	filter: (Tool | Filter)?
): RBXScriptConnection
	return onUse:Connect(function(player: Player, tool: Tool, ability: string)
		if checkFilter(player, tool, filter) then
			listener(player, tool, ability)
		end
	end)
end

--[=[
	@function bindHit
	@within ToolFramework
	@server

	Listens for hits on the server.
	NOTE: This does not run hit validation.

	@param listener (player: Player, tool: Tool, ability: string, hitPart: BasePart) -> () - Callback to call when a hit is registered.
	@param filter Filter? - Filter to use to determine if the tool should be listened for.
	@return RBXScriptConnection
]=]
function ToolFramework.bindHit(
	listener: (player: Player, tool: Tool, ability: string, hitData: HitData) -> (),
	filter: (Tool | Filter)?
): RBXScriptConnection
	return onHit:Connect(function(player: Player, tool: Tool, ability: string, hitData: HitData)
		if checkFilter(player, tool, filter) then
			listener(player, tool, ability, hitData)
		end
	end)
end

--[=[
	@function bindCancel
	@within ToolFramework

	Binds a callback to Tool canceled event.

	@param listener (player: Player, tool: Tool, ability: string) -> () -- Callback to call when a tool use is canceled.
	@param filter Filter? -- Filters tools to listen for.
	@return RBXScriptConnection
]=]
function ToolFramework.bindCancel(
	listener: (player: Player, tool: Tool, ability: string) -> (),
	filter: (Tool | Filter)?
): RBXScriptConnection
	return onCancel:Connect(function(player: Player, tool: Tool, ability: string)
		if checkFilter(player, tool, filter) then
			listener(player, tool, ability)
		end
	end)
end

--[=[
	@function bindActivated
	@within ToolFramework
	@client

	Binds a callback to Tool.Activated event and sets the last activated attribute.

	@param tool Tool - The tool to bind the callback to.
	@param callback (tool: Tool) -> () - The callback to bind to the Tool.Activated event.
	@return RBXScriptConnection - Cleanup connection.
]=]
function ToolFramework.bindActivated(tool: Tool, callback: (tool: Tool) -> ()): RBXScriptConnection
	return onActivated:Connect(function(player: Player, _tool: Tool)
		if _tool == tool then
			callback(tool)
		end
	end)
end

--[=[
	@function isActive
	@within ToolFramework

	Checks if the tool is active. Use this after yielding to ensure the tool can still be used.

	@param player Player - Player to check.
	@param tool Tool - Tool to check.
	@param filter Filter? - Filter to check.
	@return boolean - Whether the tool is active.
]=]
function ToolFramework.isActive(player: Player, tool: Tool, filter: Filter?): boolean
	return checkFilter(player, tool, filter)
end

--[=[
	@function getPlayerFromTool
	@within ToolFramework

	Gets the player that owns the tool (i.e. it's in the character or backpack of the player).

	@param tool Tool - Tool to get the player from.
	@return Player? - Player that is holding the tool.
]=]
function ToolFramework.getPlayerFromTool(tool: Tool): Player?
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
	@within ToolFramework

	Checks if a tool is equipped.

	@param tool Tool - Tool to check.
	@return boolean - Whether the tool is equipped.
]=]
function ToolFramework.isEquipped(tool: Tool): boolean
	if not tool.Parent or tool.Parent:IsA("Backpack") then
		return false
	end
	local char = tool.Parent
	return char and char:IsA("Model") and Players:GetPlayerFromCharacter(char)
end

--[=[
	@function getPlayerEquippedTool
	@within ToolFramework

	Gets the tool that the player has equipped.
	Returns nil if the player is not alive.

	@param player Player - Player to get the equipped tool from.
	@return Tool? - Tool that the player has equipped.
]=]
function ToolFramework.getPlayerEquippedTool(player: Player): Tool?
	local char = player.Character
	local humanoid = char and char:FindFirstChildWhichIsA("Humanoid")
	if not char or not humanoid or humanoid.Health <= 0 then
		return
	end
	return char:FindFirstChildWhichIsA("Tool")
end

--[=[
	@function playerOwnsTool
	@within ToolFramework

	Returns true if a player owns a tool.

	@param player Player - Player to check.
	@param tool Tool - Tool to check.
	@return boolean - Whether the player owns the tool.
]=]
function ToolFramework.playerOwnsTool(player: Player, tool: Tool): boolean
	if not tool.Parent then
		return false
	end
	if tool.Parent:IsA("Backpack") then
		return tool.Parent.Parent == player
	end
	return tool.Parent == player.Character
end

--[=[
	@function registerUse
	@within ToolFramework

	Registers a tool being used on the server.
	Ignores if the tool is on cooldown.

	@param ability string - Ability to register.
]=]
function ToolFramework.registerUse(ability: string): boolean
	if RunService:IsServer() then
		error("Cannot use registerUse() on the server")
	end
	if typeof(ability) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(ability))
	end
	local tool = ToolFramework.getPlayerEquippedTool(Players.LocalPlayer)
	if not tool or not ToolFramework.canUse(tool, ability) then
		return false
	end
	local t = workspace:GetServerTimeNow()
	ToolFramework.setAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.LAST_USE, t)
	ToolFramework.setAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.USE_HITS, 0)
	fireRemote(useRemote, ability)
	onUse:Fire(Players.LocalPlayer, tool, ability)
	return true
end

function ToolFramework.cancelUse(player: Player, tool: Tool, ability: string): ()
	if not ToolFramework.hasAbility(tool, ability) then
		return
	end
	local now = workspace:GetServerTimeNow()
	ToolFramework.setAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.USE_CANCELED, now)
	if RunService:IsClient() then
		fireRemote(cancelRemote, tool, ability)
	end
	onCancel:Fire(player, tool, ability)
end

--[=[
	@function registerHit
	@within ToolFramework
	@client

	Registers a hit on the server.

	@param hitPart BasePart - Part that was hit.
]=]
function ToolFramework.registerHit(ability: string, hitPart: BasePart | RaycastResult): ()
	if RunService:IsServer() then
		error("ToolFramework.registerHit() is client only")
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
	local tool = ToolFramework.getPlayerEquippedTool(Players.LocalPlayer)
	onHit:Fire(Players.LocalPlayer, tool, ability, hitData)
end

--[=[
	@function canHit
	@within ToolFramework

	Checks if the tool is currently being used.

	@param tool Tool - Tool to check.
	@param ability string - Ability to check the use for.
	@return boolean - Whether the tool is being used.
]=]
function ToolFramework.canHit(tool: Tool, ability: string): boolean
	if not ToolFramework.hasAbility(tool, ability) then
		if RunService:IsStudio() then
			warn("Tool does not have ability: " .. ability)
		end
		return false
	end
	local t = workspace:GetServerTimeNow()
	local lastUse = ToolFramework.getLastUse(tool, ability)
	if not lastUse then
		return false
	end
	local useDuration = ToolFramework.getUseDuration(tool, ability)
	local useMaxHits = ToolFramework.getUseMaxHits(tool, ability)
	local useHits = ToolFramework.getUseHits(tool, ability)
	return t - lastUse < useDuration and useHits < useMaxHits
end

function ToolFramework.canUse(tool: Tool, ability: string): boolean
	local char = tool.Parent
	if not char then
		return false
	end
	if not ToolFramework.hasAbility(tool, ability) then
		return false
	end
	return not ToolFramework.isOnCooldown(tool, ability)
end

function ToolFramework.isUsing(tool: Tool, ability: string): boolean
	if not ToolFramework.hasAbility(tool, ability) then
		return false
	end
	local t = workspace:GetServerTimeNow()
	local lastUse = ToolFramework.getLastUse(tool, ability)
	local lastCancel = ToolFramework.getLastCancel(tool, ability)
	if not lastUse or lastCancel > lastUse then
		return false
	end
	local useDuration = ToolFramework.getUseDuration(tool, ability)
	return t - lastUse < useDuration
end



function ToolFramework.hasActiveAbility(tool: Tool, ignoreAbility: string?): boolean
	local abilities = ToolFramework.getAbilities(tool)
	for _, ability in ipairs(abilities) do
		if ability ~= ignoreAbility and ToolFramework.isUsing(tool, ability) then
			return true
		end
	end
	return false
end

--[=[
	@function isOnCooldown
	@within ToolCommon

	Checks if the tool is on cooldown.

	@param tool Tool - Tool to check.
	@param ability string - Ability to check the cooldown for.
	@return boolean - Whether the tool is on cooldown.
]=]
function ToolFramework.isOnCooldown(tool: Tool, ability: string): boolean
	local t = workspace:GetServerTimeNow()
	local lastUse = ToolFramework.getLastUse(tool, ability)
	if not lastUse then
		return false
	end
	local useCooldown = ToolFramework.getUseCooldown(tool, ability)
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
function ToolFramework.checkFilter(tool: Tool, filter: (Tool | Filter)?): boolean
	local player = ToolFramework.getToolPlayer(tool)
	if not player then
		return false
	end
	return checkFilter(player, tool, filter)
end

function ToolFramework.getUseDuration(tool: Tool, ability: string): number
	local config = ToolFramework.getAbilityConfig(tool, ability)
	return config.useDuration or math.huge
end

function ToolFramework.getUseCooldown(tool: Tool, ability: string): number
	local config = ToolFramework.getAbilityConfig(tool, ability)
	return config.useCooldown or 0
end

function ToolFramework.getUseMaxHits(tool: Tool, ability: string): number
	local config = ToolFramework.getAbilityConfig(tool, ability)
	return config.useMaxHits or math.huge
end

function ToolFramework.getRange(tool: Tool, ability: string): number
	local config = ToolFramework.getAbilityConfig(tool, ability)
	return config.range or math.huge
end

function ToolFramework.getUseHits(tool: Tool, ability: string): number
	return ToolFramework.getAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.USE_HITS) or 0
end

function ToolFramework.getLastUse(tool: Tool, ability: string): number?
	return ToolFramework.getAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.LAST_USE)
end

function ToolFramework.getLastCancel(tool: Tool, ability: string): number?
	return ToolFramework.getAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.USE_CANCELED) or -math.huge
end

function ToolFramework.getLastActivated(tool: Tool, ability: string): number
	return ToolFramework.getAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.LAST_ACTIVATED) or 0
end

--[=[
	@function addAbilities
	
	Adds abilities to a tool's Abilities folder.

	@param tool Tool -- Tool to add abilities to.
	@param abilities { AbilityModule } -- Ability modules to add.
]=]
function ToolFramework.addAbilities(tool: Tool, abilities: { [string]: AbilityModule }): ()
	local abilitiesFolder = tool:FindFirstChild("Abilities")
	if not abilitiesFolder then
		abilitiesFolder = Instance.new("Folder")
		abilitiesFolder.Name = "Abilities"
	end
	for ability, module in pairs(abilities) do
		local objectValue = Instance.new("ObjectValue")
		objectValue.Name = ability
		objectValue.Value = module
		objectValue.Parent = abilitiesFolder
	end
	abilitiesFolder.Parent = tool
end

function ToolFramework.getAbilities(tool: Tool): { string }
	local abilitiesFolder = tool:FindFirstChild("Abilities")
	if not abilitiesFolder then
		return {}
	end
	local abilities = {}
	for _, objectValue in ipairs(abilitiesFolder:GetChildren()) do
		table.insert(abilities, objectValue.Name)
	end
	return abilities
end

function ToolFramework.getAbilityObject(tool: Tool, ability: string): ObjectValue
	local abilitiesFolder = tool:FindFirstChild("Abilities")
	if not abilitiesFolder then
		error("Ability folder not found")
	end
	local abilityFolder = abilitiesFolder:FindFirstChild(ability)
	if not abilityFolder then
		error(`Ability not found: '{ability}'`)
	end
	return abilityFolder
end

function ToolFramework.getAbilityModule(tool: Tool, ability: string): ModuleScript
	local module = ToolFramework.getAbilityObject(tool, ability).Value
	if not module:IsA("ModuleScript") then
		error(`Invalid Ability Value: '{ability}'.Value is not a ModuleScript`)
	end
	return module
end

function ToolFramework.getAbilityConfig(tool: Tool, ability: string): AbilityConfig
	local abilityFolder = tool:FindFirstChild("Abilities")
	local objectValue = abilityFolder and abilityFolder:FindFirstChild(ability)
	if not objectValue then
		error(`Invalid Ability Name: '{ability}' does not exist in the tool's Abilities folder`)
	end
	local module = objectValue.Value
	if typeof(module) ~= "Instance" or not module:IsA("ModuleScript") then
		error(`Invalid Ability Value: '{ability}'.Value is not a ModuleScript`)
	end
	return require(module).config
end

function ToolFramework.getAbilityBind(tool: Tool, ability: string): (context: ToolContext) -> (() -> ())?
	local module = ToolFramework.getAbilityModule(tool, ability)
	return require(module).bind
end

function ToolFramework.getAbilityAttribute(tool: Tool, ability: string, attribute: string): any
	-- return tool:GetAttribute(`ability_{ability}_{attribute}`)
	local object = ToolFramework.getAbilityObject(tool, ability)
	return object:GetAttribute(attribute)
end

function ToolFramework.setAbilityAttribute(tool: Tool, ability: string, attribute: string, value: any): ()
	-- tool:SetAttribute(`ability_{ability}_{attribute}`, value)
	local object = ToolFramework.getAbilityObject(tool, ability)
	object:SetAttribute(attribute, value)
end

function ToolFramework.clearAbilityAttributes(tool: Tool, ability: string): ()
	local object = ToolFramework.getAbilityObject(tool, ability)
	for key in pairs(object:GetAttributes()) do
		object:SetAttribute(key, nil)
	end
end

function ToolFramework.observeAbilityAttribute(
	tool: Tool,
	ability: string,
	attribute: string,
	observer: (value: any) -> ()
): RBXScriptConnection
	task.spawn(observer, ToolFramework.getAbilityAttribute(tool, ability, attribute))
	return tool:GetAttributeChangedSignal(`ability_{ability}_{attribute}`):Connect(function()
		observer(ToolFramework.getAbilityAttribute(tool, ability, attribute))
	end)
end

function ToolFramework.hasAbility(tool: Tool, ability: string): boolean
	return pcall(ToolFramework.getAbilityModule, tool, ability) == true
end

function ToolFramework.bindAbilities(tool: Tool): () -> ()
	if RunService:IsClient() then
		return bindAbilitiesClient(tool)
	end
	return bindAbilitiesServer(tool)
end


-- local function bindClient(): ()
-- 	if typeof(bind) == "table" and bind.config and (bind.callback or bind.onBind) then
-- 		local bindConfig = bind.config
-- 		if bind.onBind then
-- 			bind.callback = bind.onBind(ToolFramework.getToolContext(tool, abilityName), bindTrove)
-- 		end
-- 		local callbackTrove = bindTrove:Add(Trove.new())
-- 		callbackTroves[abilityName] = callbackTrove
-- 		ContextActionService:BindAction(bindConfig.name, function(_, inputState, inputObject)
-- 			-- Ignore if game processed the input (e.g., typing in chat)
-- 			if inputObject and inputObject.UserInputState ~= Enum.UserInputState.None then
-- 				if game:GetService("UserInputService"):GetFocusedTextBox() then
-- 					return
-- 				end
-- 			end
-- 			bind.callback(ToolFramework.getToolContext(tool, abilityName), callbackTrove, inputState, inputObject)
-- 		end, true, table.unpack(bindConfig.controls))
-- 		bindTrove:Add(function()
-- 			ContextActionService:UnbindAction(bindConfig.name)
-- 		end)
-- 	end
-- 	bindTrove:Add(UserInputService.InputEnded:Connect(function(input: InputObject, gameProcessed: boolean)
-- 		-- Ignore if game processed the input (e.g., typing in chat)
-- 		if gameProcessed then
-- 			return
-- 		end
-- 
-- 		for _, abilityName in ipairs(abilities) do
-- 			local bind = ToolFramework.getAbilityBind(tool, abilityName)
-- 			if typeof(bind) == "table" and bind.config and bind.callback then
-- 				local callbackTrove = callbackTroves[abilityName]
-- 				local bindControls = bind.config.controls
-- 				if table.find(bindControls, input.KeyCode) ~= nil then
-- 					task.spawn(
-- 						bind.callback,
-- 						ToolFramework.getToolContext(tool, abilityName),
-- 						callbackTrove,
-- 						input.UserInputState,
-- 						input
-- 					)
-- 				end
-- 			end
-- 		end
-- 	end))
-- end

ToolFramework.ATTRIBUTES = {}
ToolFramework.ATTRIBUTES.LAST_USE = "last_use"
ToolFramework.ATTRIBUTES.LAST_ACTIVATED = "last_activated"
ToolFramework.ATTRIBUTES.USE_HITS = "use_hits"
ToolFramework.ATTRIBUTES.USE_CANCELED = "use_canceled"
ToolFramework.Events = {
	OnUse = onUse,
	OnHit = onHit,
	OnCancel = onCancel,
}
return ToolFramework
