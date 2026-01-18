local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local ButtonBase = require(ReplicatedStorage.Utils.FusionUtil.Button.ButtonBase)

local TWEEN = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

return function(scope: FusionUtil.ScopeFusion, button: GuiButton)
	local player = Players.LocalPlayer
	local gui = player.PlayerGui
	return function(props: {
		AnimatedFrame: GuiObject?,
	})
		local hover = scope:Value(false)
		ButtonBase(scope, button) {
			autoAnimate = false,
			hover = hover,
		}
		
		local animatedFrame = props.AnimatedFrame or button:FindFirstChildWhichIsA("Frame")
		local originalPos = animatedFrame.Position
		local position = scope:Tween(scope:Computed(function(use, scope)
			local hover = use(hover)
			if hover then
				return UDim2.fromScale(originalPos.X.Scale + .1, originalPos.Y.Scale)
			end
			return originalPos
		end), TWEEN)

		if animatedFrame then
			scope:Hydrate(animatedFrame) {
				Position = position,
			}
		end
	end
end