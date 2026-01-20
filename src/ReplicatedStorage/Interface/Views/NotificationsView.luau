local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local NotificationsHud = require(ReplicatedStorage.Modules.Gui.Components.NotificationsHud)
local Sound = require(ReplicatedStorage.Modules.Sound)
local GuiGroupController = require(ReplicatedStorage.Controllers.Core.GuiGroupController)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Signal = require(ReplicatedStorage.Packages.Signal)

local Remotes = ReplicatedStorage.Remotes
local player = Players.LocalPlayer
local onNotify = Signal.new()

local errorSound = Sound.new(SoundService.Effects.Notification.Error)
local successSound = Sound.new(SoundService.Effects.Notification.Success)

local module = {}
local state = {}
local scope = Fusion.scoped(Fusion)
module.state = state
state.scope = scope

function module.init(): ()
	local gui = player.PlayerGui

	NotificationsHud(scope) {
		Visible = scope:Computed(function(use, scope)
			return GuiGroupController:IsVisible("hud", use)
		end),
		onNotify = onNotify,
		playSound = function(type: "error" | "success"): ()
			if type == "error" then
				errorSound:Play()
			else
				successSound:Play()
			end
		end
	}

	Remotes.Notify.OnClientEvent:Connect(function(...)
		onNotify:Fire(...)
	end)
end

function module.notify(msg: string, type: "error" | "success"): ()
	onNotify:Fire(msg, type)
end

return module