local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuiGroupController = require(ReplicatedStorage.Controllers.Core.GuiGroupController)
local ClientState = require(ReplicatedStorage.Controllers.GameController.ClientState)
local LeftHud = require(ReplicatedStorage.Modules.Gui.Components.Hud.LeftHud)
local MenuBackground = require(ReplicatedStorage.Modules.Gui.Components.MenuBackground)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local observeAttribute = require(ReplicatedStorage.Utils.Util.observeAttribute)

local player = Players.LocalPlayer

local module = {}
local state = {}
local scope = Fusion.scoped(Fusion)
module.state = state
state.scope = scope

function module.init(): ()

	LeftHud(scope) {
		Visible = scope:Computed(function(use, scope)
			return GuiGroupController:IsVisible("hud", use)
		end),
		VaultScrap = ClientState.Scrap,
		VaultCash = ClientState.Cash,
		BackpackScrap = ClientState.BackpackScrap,
		openWeaponsMarket = function()
			GuiGroupController:Set("MarketMenu")
		end,
	}

	MenuBackground(scope) {
		Visible = scope:Computed(function(use, scope)
			return not GuiGroupController:IsVisible("hud", use)
		end),
		close = function()
			local current = scope.peek(GuiGroupController:GetCurrentGroupState())
			if current ~= "hud" then
				GuiGroupController:Hide(current)
			end
		end,
	}
end

return module