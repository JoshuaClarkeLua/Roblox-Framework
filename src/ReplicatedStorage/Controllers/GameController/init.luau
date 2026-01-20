local controller = {}

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

-- Imports
local Controller = require(ReplicatedStorage.Modules.Common.Framework.Controller)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local ClientState = require(ReplicatedStorage.Controllers.GameController.ClientState)
local loadClientState = require(ReplicatedStorage.Controllers.GameController.loadClientState)
local SessionController = require(ReplicatedStorage.Controllers.SessionController)

local function updateSettings(): ()
	local function setVolume(group: SoundGroup, val: boolean): ()
		if not group:GetAttribute("__Volume") then
			group:SetAttribute("__Volume", group.Volume)
		end
		group.Volume = val and (group:GetAttribute("__Volume") :: number) or 0
	end

	for key, val in pairs(Fusion.peek(ClientState.Settings)) do
		if key == "music" then
			setVolume(SoundService.Music, val)
		elseif key == "sfx" then
			setVolume(SoundService.SFX, val)
		end
	end
end

local function onSessionReceived(player: Player, session: SessionController.Session): ()
	if player ~= Players.LocalPlayer then
		return
	end

	loadClientState(session)
	updateSettings()
end

function controller:OnInit()
	-- Load Session
	SessionController:OnSessionReceived(onSessionReceived)
end

function controller:OnStart()
end

function controller:BuyItem(itemId: string): ()
	ReplicatedStorage.Remotes.Market.Buy:FireServer(itemId)
end

function controller:SellItem(itemInstance: Instance): ()
	ReplicatedStorage.Remotes.Market.Sell:FireServer(itemInstance)
end

return Controller:new("GameController", controller)
