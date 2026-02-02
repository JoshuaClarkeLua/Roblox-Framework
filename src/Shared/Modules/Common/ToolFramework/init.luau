local ToolFramework = {}
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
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
export type AbilityClient = Tool.AbilityClient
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

local function getToolClassesFolder(client: boolean?): Folder
	local folder
	if RunService:IsServer() and not client then
		folder = ServerScriptService.Modules:FindFirstChild("ToolClasses")
		if not folder or not folder:IsA("Folder") then
			error(
				`[ToolFramework]: expected 'Folder' at path 'ServerScriptService.Modules.ToolClasses', got {typeof(
					folder
				)}`
			)
		end
	else
		folder = ReplicatedStorage.Modules:FindFirstChild("ToolClasses")
		if not folder or not folder:IsA("Folder") then
			error(
				`[ToolFramework]: expected 'Folder' at path 'ReplicatedStorage.Modules.ToolClasses', got {typeof(folder)}`
			)
		end
	end
	return folder
end

local function getToolClassFolder(toolClass: string, client: boolean?): Folder
	local mainFolder = getToolClassesFolder(client)
	local folder = mainFolder:FindFirstChild(toolClass)
	if not folder then
		error(`[ToolFramework]: Tool Class '{toolClass}' does not exist at path '{mainFolder:GetFullName()}'!`)
	end
	return folder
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
	getToolClassesFolder() -- triggers an error if doesn't exist
end

function ToolFramework.initServer(): ()
	ToolNetwork.initServer()
	init()
end

function ToolFramework.initClientAsync(): ()
	ToolNetwork.initClientAsync()
	init()
end

function ToolFramework.hydrateTool(toolInstance: Tool, toolClass: string): CustomTool
	local folder = getToolClassFolder(toolClass)
	local clientFolder = getToolClassFolder(toolClass, true)

	-- Create the tool
	local tool = Tool.new(toolInstance)
	-- Get the appropriate bind function
	local bindFn = if RunService:IsServer() then tool.BindServer else tool.BindClient
	-- Bind all of the abilities from the specified ToolClass
	for _, module in ipairs(folder:GetChildren()) do
		if module:IsA("ModuleScript") then
			local bindName = module.Name
			local abilityBind = require(module)
			local clientModule = clientFolder:FindFirstChild(bindName)
			local abilityBindClient = require(clientModule) :: AbilityClient
			bindFn(tool, bindName, abilityBindClient.config, abilityBind)
		end
	end

	return tool
end

function ToolFramework.giveTool(player: Player, toolInstance: Tool, toolClass: string, equip: boolean?): CustomTool
	local backpack = player:FindFirstChild("Backpack")
	local character = player.Character
	if not backpack then
		error("giveTool() failed: Player.Backpack does not exist!")
	end
	if not character then
		error("giveTool() failed: Player.Character is nil!")
	end
	
	local parent = equip and character or backpack
	toolInstance.Parent = parent
	return ToolFramework.hydrateTool(toolInstance, toolClass)
end

function ToolFramework.getToolFromInstance(instance: Instance): CustomTool
	return Tool.fromInstance(instance)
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

function ToolFramework.defineBindClient(ability: AbilityClient): AbilityClient
	Assert.errorPrefix("Invalid AbilityClient.bind: ", Assert.isValid(ability.bind, "function"))
	return ability
end

function ToolFramework.defineBindServer(abilityServer: AbilityServer): AbilityServer
	Assert.errorPrefix("Invalid AbilityServer.onBind: ", Assert.isValid(abilityServer.onBind, "nil", "function"))
	Assert.errorPrefix("Invalid AbilityServer.use: ", Assert.isValid(abilityServer.use, "nil", "function"))
	Assert.errorPrefix("Invalid AbilityServer.hit: ", Assert.isValid(abilityServer.onBind, "nil", "function"))
	Assert.errorPrefix("Invalid AbilityServer.cancel: ", Assert.isValid(abilityServer.cancel, "nil", "function"))
	return abilityServer
end

function ToolFramework.defineBindConfig(abilityConfig: AbilityConfig): AbilityConfig
	Assert.errorPrefix("Invalid AbilityConfig.UseMaxHits: ", Assert.isValid(abilityConfig.UseMaxHits, "nil", "number"))
	Assert.errorPrefix(
		"Invalid AbilityConfig.UseCooldown: ",
		Assert.isValid(abilityConfig.UseCooldown, "nil", "number")
	)
	Assert.errorPrefix(
		"Invalid AbilityConfig.UseDuration: ",
		Assert.isValid(abilityConfig.UseDuration, "nil", "number")
	)
	Assert.errorPrefix("Invalid AbilityConfig.Range: ", Assert.isValid(abilityConfig.Range, "nil", "number"))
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
