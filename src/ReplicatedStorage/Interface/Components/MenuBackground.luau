local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)

local SCREEN = ReplicatedStorage.Assets.Interface.MenuBackground

return function(scope: FusionUtil.ScopeFusion)
	local player = Players.LocalPlayer
	local gui = player.PlayerGui
	return function(props: {
		Visible: Fusion.Value<boolean>,	
		close: () -> (),
	})
		local screen = SCREEN:Clone()

		scope:Hydrate(screen) {
			Parent = gui,
			Enabled = props.Visible,
		}

		screen.TextButton.Activated:Connect(props.close)

		scope:New("BlurEffect") {
			Parent = Lighting,
			Size = 56,
			Enabled = props.Visible,
		}

		return screen
	end
end