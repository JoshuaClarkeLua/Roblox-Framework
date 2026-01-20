-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- Imports
local Gamepass = require(ReplicatedStorage.Modules.Configs.Monetization.Gamepass)
local ClientState = require(ReplicatedStorage.Controllers.GameController.ClientState)
local SessionController = require(ReplicatedStorage.Controllers.SessionController)
local MarketplaceSystem = require(ReplicatedStorage.Modules.Common.MarketplaceSystem)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local observeAttribute = require(ReplicatedStorage.Utils.Function.observeAttribute)
local observeProperty = require(ReplicatedStorage.Utils.Function.observeProperty)

local player = Players.LocalPlayer
local session: SessionController.Session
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
		_passes[id] = MarketplaceSystem:UserOwnsGamepass(player, id)
	end
	state.OwnedGamepasses:set(_passes)

	-- preferred input
	observeProperty(UserInputService, "PreferredInput", function(val: Enum.PreferredInput)
		state.PreferredInput:set(val)
	end)

	-- mouse locked
	observeAttribute(player, "MouseLocked", function(val: boolean)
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

local function init(): ()
	-- Update time values
	updateTime()
	RunService.Heartbeat:Connect(updateTime)

	onLocalCharacterAdded()
	Players.LocalPlayer.CharacterAdded:Connect(onLocalCharacterAdded)
end

local function loadGame(): ()

end

init()
return function(_session: SessionController.Session)
	session = _session
	loadCore()
	loadGame()
	workspace:SetAttribute("ClientStateLoaded", true)
end