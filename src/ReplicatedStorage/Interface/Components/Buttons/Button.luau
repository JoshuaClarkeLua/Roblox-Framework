--[=[
	@class Button

	Customization:
	- UIStrokeHighlight: UIStroke -- Highlight stroke when hovering over button.
]=]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local ButtonBase = require(ReplicatedStorage.Utils.FusionUtil.Button.ButtonBase)

export type ButtonProps = {
	Selected: Fusion.Value<boolean>,
} & ButtonBase.ButtonProps

return function(scope: FusionUtil.ScopeFusion, button: GuiButton)
	local player = Players.LocalPlayer
	local gui = player.PlayerGui
	return function(props: ButtonProps)
		local animatedFrame = props.animatedFrame or button

		local hover = scope:Value(false)
		ButtonBase(scope, button) {
			autoAnimate = false,
			hover = hover,
		}

		--[[ BackgroundColor3 ]]--
		do
			local colorOn, colorOff = animatedFrame:GetAttribute("ColorOn"), animatedFrame:GetAttribute("ColorOff")
			if colorOn and colorOff then
				scope:Hydrate(animatedFrame) {
					BackgroundColor3 = scope:Computed(function(use, scope)
						local on = use(hover) or use(props.Selected)
						return on and colorOn or colorOff
					end),
				}
			end
		end

		--[[ UIStrokeHighlight ]]--
		do
			local uiStrokeHighlight = button:FindFirstChild("UIStrokeHighlight", true)
			if uiStrokeHighlight and uiStrokeHighlight:IsA("UIStroke") then
				local colorOn = uiStrokeHighlight:GetAttribute("ColorOn")
				local colorOff = uiStrokeHighlight:GetAttribute("ColorOff")
				if colorOn and colorOff then
					scope:Hydrate(uiStrokeHighlight) {
						Color = scope:Computed(function(use, scope)
							local on = use(hover) or use(props.Selected)
							return on and colorOn or colorOff
						end),
					}
				else
					scope:Hydrate(uiStrokeHighlight) {
						Enabled = scope:Computed(function(use, scope)
							return use(hover) or use(props.Selected)
						end),
					}
				end
			end
		end

	end
end