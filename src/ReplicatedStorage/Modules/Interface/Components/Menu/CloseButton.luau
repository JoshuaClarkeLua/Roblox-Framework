local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local ButtonBase = require(ReplicatedStorage.Utils.FusionUtil.Button.ButtonBase)


return function(scope: FusionUtil.ScopeFusion, object: GuiButton)
	return function()
		local child = object:FindFirstChildWhichIsA("GuiObject")
		ButtonBase(scope, object) {
			hoverRotate = 90,
			hoverScale = 1.15,
			animatedFrame = child,
		}
	end
end