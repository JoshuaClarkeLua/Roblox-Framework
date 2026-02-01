local ToolFramework = {}
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Assert = require(ReplicatedStorage.Modules.Utils.Assert)
local RobloxUtil = require(ReplicatedStorage.Modules.Utils.RobloxUtil)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Tool = require(script.Tool)
local ToolCommon = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolCommon)
local ToolNetwork = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolNetwork)
local Trove = require(ReplicatedStorage.Packages.Trove)

-- Types
export type CustomTool = Tool.CustomTool
export type Ability = Tool.Ability
export type AbilityServer = Tool.AbilityServer
export type AbilityConfig = Tool.AbilityConfig
export type AbilityBindCallback = (
	tool: CustomTool,
	abilityId: string,
	trove: Trove.Trove,
	inputState: Enum.UserInputState,
	inputObject: InputObject
) -> ()
export type SimpleBindConfig = {
	Controls: { Enum.KeyCode },
	AbilityButtonConfig: {
		Text: string?,
		Image: string?,
		Position: UDim2?,
		Size: UDim2?,
	}?,
}

-- Signals
local onToolAdded = Signal.new() :: Signal.Signal<Player, Tool>
local onToolRemoved = Signal.new() :: Signal.Signal<Player, Tool>

-- Variables
local initialized = false
local sessions = {} :: { [Player]: Session }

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

local function handleToolAdded(player: Player, tool: Tool): ()
	local session = sessions[player]
	if not session.tools[tool] then
		local ancestryChangedConn
		local function cleanup()
			session.tools[tool] = nil
			ancestryChangedConn:Disconnect()
			onToolRemoved:Fire(player, tool)
		end
		ancestryChangedConn = tool.AncestryChanged:Connect(function()
			if tool.Parent ~= player.Character and tool.Parent ~= player.Backpack then
				cleanup()
			end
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

local function init(): ()
	if initialized then
		return
	end
	initialized = true
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

function ToolFramework.initServer(): ()
	ToolNetwork.initServer()
	init()
end

function ToolFramework.initClientAsync(): ()
	ToolNetwork.initClientAsync()
	init()
end

function ToolFramework.makeTool(tool: Tool): CustomTool
	return Tool.new(tool)
end

function ToolFramework.giveTool(player: Player, tool: Tool, equip: boolean?): CustomTool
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

function ToolFramework.getTool(tool: Tool): CustomTool
	return Tool.fromInstance(tool)
end

--[=[
	@function onToolAdded
	@within ToolCommon

	Listens for tools being added to or removed from a player's backpack or character.
	On the client, it will only listen for tools added to the local player's backpack or character.

	@param listener (player: Player, tool: Tool) -> (() -> ())? - Listener called when a tool is added. Can return a cleanup function.
	@param filter (Tool | Filter)? - Filter to use to determine if the tool should be listened for.
	@return () -> () - Cleanup function
]=]
function ToolFramework.onToolAdded(
	listener: (player: Player, tool: Tool) -> (() -> ())?,
	filter: (Tool | ToolCommon.Filter)?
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
		elseif not ToolCommon.checkFilter(player, tool, filter) then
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
		if ToolCommon.checkFilter(player, tool, filter) then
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

function ToolFramework.defineAbility(ability: Ability): Ability
	Assert.errorPrefix("Invalid Ability.bind: ", Assert.isValid(ability.bind, "function"))
	return ability
end

function ToolFramework.defineAbilityServer(abilityServer: AbilityServer): AbilityServer
	Assert.errorPrefix("Invalid AbilityServer.onBind: ", Assert.isValid(abilityServer.onBind, "nil", "function"))
	Assert.errorPrefix("Invalid AbilityServer.use: ", Assert.isValid(abilityServer.use, "nil", "function"))
	Assert.errorPrefix("Invalid AbilityServer.hit: ", Assert.isValid(abilityServer.onBind, "nil", "function"))
	Assert.errorPrefix("Invalid AbilityServer.cancel: ", Assert.isValid(abilityServer.cancel, "nil", "function"))
	return abilityServer
end

function ToolFramework.defineAbilityConfig(abilityConfig: AbilityConfig): AbilityConfig
	Assert.errorPrefix(
		"Invalid AbilityConfig.UseMaxHits: ",
		Assert.isValid(abilityConfig.UseMaxHits, "nil", "function")
	)
	Assert.errorPrefix(
		"Invalid AbilityConfig.UseCooldown: ",
		Assert.isValid(abilityConfig.UseCooldown, "nil", "function")
	)
	Assert.errorPrefix(
		"Invalid AbilityConfig.UseDuration: ",
		Assert.isValid(abilityConfig.UseDuration, "nil", "function")
	)
	Assert.errorPrefix("Invalid AbilityConfig.Range: ", Assert.isValid(abilityConfig.Range, "nil", "function"))
	return abilityConfig
end

function ToolFramework.makeSimpleAbilityBind(
	tool: Tool,
	abilityId: string,
	onBind: (tool: CustomTool, bindTrove: Trove.Trove) -> AbilityBindCallback,
	config: SimpleBindConfig?
): () -> ()
	if not RunService:IsClient() then
		error("makeSimpleAbilityBind() is client-only!")
	end
	local _config = config or {}
	local bindTrove = Trove.new()
	local callbackTrove = bindTrove:Add(Trove.new())
	local callback = onBind(Tool.fromInstance(tool), bindTrove)
	ContextActionService:BindAction(abilityId, function(_, inputState, inputObject)
		-- Ignore if game processed the input (e.g., typing in chat)
		if inputObject and inputObject.UserInputState ~= Enum.UserInputState.None then
			if game:GetService("UserInputService"):GetFocusedTextBox() then
				return
			end
		end
		callback(Tool.fromInstance(tool), abilityId, callbackTrove, inputState, inputObject)
	end, true, table.unpack(_config.Controls))
	bindTrove:Connect(UserInputService.InputEnded, function(input: InputObject, gameProcessed: boolean)
		-- Ignore if game processed the input (e.g., typing in chat)
		if gameProcessed then
			return
		end

		local bindControls = _config.Controls
		if table.find(bindControls, input.KeyCode) ~= nil then
			task.spawn(callback, Tool.fromInstance(tool), abilityId, callbackTrove, input.UserInputState, input)
		end
	end)
	return function()
		bindTrove:Destroy()
		ContextActionService:UnbindAction(abilityId)
	end
end

function ToolFramework.isValid(player: Player, tool: Tool, filter: ToolCommon.Filter): boolean
	return ToolCommon.checkFilter(player, tool, filter)
end

--[=[
	@function bindEquipped
	@within ToolFramework

	Binds callback to Tool.Equipped.

	@param tool Tool - Tool to bind the callback to.
	@param callback () -> () - Callback to bind to the Tool.Equipped event.
	@return RBXScriptConnection
]=]
function ToolFramework.bindEquipped(tool: Tool, callback: () -> ()): RBXScriptConnection
	if not tool:IsDescendantOf(game) then
		error("Tool has invalid parent")
	end
	if ToolCommon.isEquipped(tool) then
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

return ToolFramework
