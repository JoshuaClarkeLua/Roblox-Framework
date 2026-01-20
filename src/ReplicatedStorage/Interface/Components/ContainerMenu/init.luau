local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage.Modules.Gui.Components.Buttons.Button)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local NumberUtil = require(ReplicatedStorage.Utils.NumberUtil)

local SCREEN = ReplicatedStorage.Assets.Interface.ContainerMenu

return function(scope: FusionUtil.ScopeFusion)
	local player = Players.LocalPlayer
	local gui = player.PlayerGui
	return function(props: {
		Visible: Fusion.Value<boolean>,
		Cash: Fusion.Value<number>,
		Scrap: Fusion.Value<number>,
		BackpackItems: Fusion.Value<{ string }>,
		ContainerName: Fusion.Value<string>,
		ContainerItems: Fusion.Value<{ string }>,
		close: () -> (),
	})
		local screen = SCREEN:Clone()
		local yoursFrame = screen.Frame.Frame.yours
		local otherFrame = screen.Frame.Frame.other
		local hotbarFrame = yoursFrame.Hotbar

		--[[ Topbars ]]--
		do
			for _, frame in ipairs({yoursFrame, otherFrame}) do
				local topbar = frame.Topbar
				local closeButton = topbar.Close
				local titleLabel = topbar.Title
				local cashFrame = topbar:FindFirstChild("Cash", true)
				local scrapFrame = topbar:FindFirstChild("Scrap", true)

				-- Close button
				closeButton.Activated:Connect(props.close)
				Button(scope, closeButton) {}
				-- Title
				local title = frame == otherFrame and props.ContainerName or "Your Backpack"
				scope:Hydrate(titleLabel) {
					Text = title,
				}
				-- Cash & Scrap
				if cashFrame then
					scope:Hydrate(cashFrame.TextLabel) {
						Text = scope:Computed(function(use, scope)
							local cash = use(props.Cash)
							return NumberUtil.commas(cash)
						end),
					}
				end
				if scrapFrame then
					scope:Hydrate(scrapFrame.TextLabel) {
						Text = scope:Computed(function(use, scope)
							local scrap = use(props.Scrap)
							return NumberUtil.commas(scrap)
						end),
					}
				end
			end
		end

		--[[ Items ]]--
		
		return screen
	end
end