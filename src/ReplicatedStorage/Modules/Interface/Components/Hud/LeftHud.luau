local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudSideButton1 = require(ReplicatedStorage.Modules.Gui.Components.Hud.HudSideButton1)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local NumberUtil = require(ReplicatedStorage.Utils.NumberUtil)

local SCREEN = ReplicatedStorage.Assets.Interface.LeftHud

return function(scope: FusionUtil.ScopeFusion)
	local player = Players.LocalPlayer
	local gui = player.PlayerGui
	return function(props: {
		Visible: Fusion.Value<boolean>,
		VaultScrap: Fusion.Value<number>,
		VaultCash: Fusion.Value<number>,
		BackpackScrap: Fusion.Value<number>,
		openWeaponsMarket: () -> (),
	})
		local screen = SCREEN:Clone()
		local weaponsMenuButton = screen.Frame.WeaponMenu

		scope:Hydrate(screen) {
			Parent = gui,
			Enabled = true,
		}

		scope:Hydrate(screen.Frame) {
			Visible = props.Visible,
		}

		scope:Hydrate(screen.Frame.Vault.Amount.Scrap.Amount) {
			Text = scope:Computed(function(use, scope)
				local n = use(props.VaultScrap)
				return NumberUtil.abbreviate(n)
			end),
		}
		scope:Hydrate(screen.Frame.Vault.Amount.Cash.Amount) {
			Text = scope:Computed(function(use, scope)
				local n = use(props.VaultCash)
				return NumberUtil.abbreviate(n)
			end),
		}

		scope:Hydrate(screen.Frame.Backpack.Scrap.Amount) {
			Text = scope:Computed(function(use, scope)
				local n = use(props.BackpackScrap)
				return NumberUtil.abbreviate(n)
			end),
		}

		weaponsMenuButton.Activated:Connect(props.openWeaponsMarket)
		HudSideButton1(scope, weaponsMenuButton) {
			AnimatedFrame = weaponsMenuButton.Frame
		}

		return screen
	end
end