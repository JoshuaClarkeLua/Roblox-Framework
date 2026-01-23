-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- Imports
local ClientState = require(script.Parent)
local MonetizationSystem = require(ReplicatedStorage.Modules.Common.MonetizationSystem)
local Gamepass = require(ReplicatedStorage.Modules.Common.MonetizationSystem.Config.Gamepass)
local SessionSystem = require(ReplicatedStorage.Modules.Common.SessionSystem)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local RobloxUtil = require(ReplicatedStorage.Modules.Utils.RobloxUtil)

local player = Players.LocalPlayer
local session: SessionSystem.Session
local state, scope = ClientState, ClientState.Scope

local function loadCore(): ()
	local player = Players.LocalPlayer
	local save = session.Save
	-- SAVE
	state.FirstJoinTime:set(save.Data.FirstJoinTime)
	-- settings
	local settings = Fusion.peek(state.Settings)
	for name, val in pairs(save.Data.Settings) do
		settings[name] = val
	end
	state.Settings:set(settings)

	-- Products
	local _products = {}
	for idStr, purchases in pairs(save.Data.ProductPurchases) do
		_products[tonumber(idStr)] = purchases
	end
	state.OwnedDeveloperProducts:set(_products)
	save:OnKeyChanged("ProductPurchases", function(idStr: string, purchases: number)
		local _products = Fusion.peek(state.OwnedDeveloperProducts)
		local id = tonumber(idStr)
		_products[id] = purchases
		state.OwnedDeveloperProducts:set(_products)
	end)
	-- Gamepasses
	local _passes = {}
	for _, id in pairs(Gamepass) do
		_passes[id] = MonetizationSystem:UserOwnsGamepass(player, id)
	end
	state.OwnedGamepasses:set(_passes)

	-- preferred input
	RobloxUtil.observeProperty(UserInputService, "PreferredInput", function(val: Enum.PreferredInput)
		state.PreferredInput:set(val)
	end)

	-- mouse locked
	RobloxUtil.observeAttribute(player, "MouseLocked", function(val: boolean)
		state.MouseLocked:set(val == true)
	end)
end

local function updateTime(): ()
	local lastGameTime = Fusion.peek(state.Time.Milli.Game)
	local unix = tick()
	local gameTime = time()
	local server = workspace:GetServerTimeNow()
	state.Time.Milli.Unix:set(unix)
	state.Time.Milli.Game:set(gameTime)
	state.Time.Milli.Server:set(server)

	if (gameTime - lastGameTime) >= 1 then
		state.Time.Second.Unix:set(unix)
		state.Time.Second.Game:set(gameTime)
		state.Time.Second.Server:set(server)
	end
end

local function onLocalCharacterAdded(): ()
	local char = Players.LocalPlayer.Character
	if not char then
		return
	end

end

local function loadGame(): ()

end



local function onSessionReceived(player: Player, _session: SessionSystem.Session): ()
	if player ~= Players.LocalPlayer then
		return
	end
	session = _session
	loadCore()
	loadGame()
	workspace:SetAttribute("ClientStateLoaded", true)
end

local function init(): ()
	-- Update time values
	updateTime()
	RunService.Heartbeat:Connect(updateTime)

	onLocalCharacterAdded()
	Players.LocalPlayer.CharacterAdded:Connect(onLocalCharacterAdded)
	
	-- Load Session
	SessionSystem.onSessionReceived(onSessionReceived)
end
init()