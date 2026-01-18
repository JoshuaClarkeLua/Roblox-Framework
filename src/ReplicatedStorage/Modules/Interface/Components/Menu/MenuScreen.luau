local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sound = require(ReplicatedStorage.Modules.Sound)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)

local OPEN_SFX = "rbxassetid://139744680677569"

local openSound = Sound.new(OPEN_SFX, {
	Volume = 1,
	SoundGroup = "SFX",
})

return function(scope: FusionUtil.ScopeFusion, object: ScreenGui)
	local player = Players.LocalPlayer
	local gui = player.PlayerGui
	return function(props: {
		Visible: Fusion.Value<boolean>,
	})
		scope:Hydrate(object) {
			Parent = gui,
			Enabled = true,
		}
	
		local frame = object:FindFirstChildWhichIsA("Frame")
		if frame then
			scope:Hydrate(frame) {
				Visible = props.Visible,
			}
		end

		scope:Observer(props.Visible):onChange(function()
			local visible = scope.peek(props.Visible)
			if visible then
				openSound:Play()
			end
		end)
	end
end