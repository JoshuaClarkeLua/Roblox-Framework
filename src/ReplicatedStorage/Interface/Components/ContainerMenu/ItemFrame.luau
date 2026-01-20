local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage.Modules.Gui.Components.Buttons.Button)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)

local SCREEN = ReplicatedStorage.Assets.Interface.ContainerMenu
local ITEM_FRAME = SCREEN.Frame.Frame.yours.Hotbar.ItemFrame

export type Item = {
	[any]: any,
	Name: string,
	Image: string,
}

return function(scope: FusionUtil.ScopeFusion)
	local player = Players.LocalPlayer
	local gui = player.PlayerGui
	return function(props: {
		Visible: Fusion.Value<boolean>,
		Item: Fusion.Value<Item>,
		SlotNumber: number?,
		select: () -> (),
	})
		local frame = ITEM_FRAME:Clone()
		local main = frame.TextButton
		local iconLabel = main:FindFirstChild("Icon")
		local slotNumberLabel = main:FindFirstChild("Number")

		main.Activated:Connect(props.select)
		Button(scope, main) {}

		scope:Hydrate(iconLabel) {
			Image = scope:Computed(function(use, scope)
				local item = use(props.Item)
				if not item then return "" end
				return item.Image
			end),
		}

		if props.SlotNumber ~= nil then
			slotNumberLabel.Text = tostring(props.SlotNumber)
		else
			slotNumberLabel.Visible = false	
		end
		
		return frame
	end
end