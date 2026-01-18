local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)

local SCREEN = ReplicatedStorage.Assets.Interface.MarketMenu
local STAT_FRAME = SCREEN.Frame.Frame.Info.Stats.Frame.Stats.StatFrame
STAT_FRAME.Parent = nil

return function(scope: FusionUtil.ScopeFusion)
	local player = Players.LocalPlayer
	local gui = player.PlayerGui
	return function(props: {
		Name: Fusion.Value<string>,
		Value: Fusion.Value<string | number>,
		Percentage: Fusion.Value<number?>,
	})
		local frame = STAT_FRAME:Clone()
		local main = frame.Frame
		local indicator = frame.Indicator
		local nameLabel = main:FindFirstChild("Name")
		local valueLabel = main:FindFirstChild("Value")

		scope:Hydrate(nameLabel) {
			Text = props.Name,
		}
		scope:Hydrate(valueLabel) {
			Text = props.Value,
		}
		scope:Hydrate(indicator) {
			Size = scope:Computed(function(use, scope)
				local percentage = use(props.Percentage) or 0
				return UDim2.fromScale(percentage, 1)
			end),
		}

		return frame
	end
end