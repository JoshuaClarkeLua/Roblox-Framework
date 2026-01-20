local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local ButtonBase = require(ReplicatedStorage.Utils.FusionUtil.Button.ButtonBase)

export type Item = {
	[any]: any,
	Name: string,
	Type: string,
	Image: string,
	Price: number,
	CurrencyImage: string,
}

local SCREEN = ReplicatedStorage.Assets.Interface.MarketMenu
local ITEM_FRAME = SCREEN.Frame.Frame.Items.List.ScrollingFrame.ItemFrame
ITEM_FRAME.Parent = nil

return function(scope: FusionUtil.ScopeFusion)
	return function(props: {
		Visible: Fusion.Value<boolean>,
		Item: Fusion.Value<Item>,
		Selected: Fusion.Value<boolean>,
		select: () -> (),
	})
		local frame = ITEM_FRAME:Clone()
		local main = frame.TextButton.Frame
		local titleFrame = main.Title
		local priceFrame = main.Price
		local iconFrame = main.Icon

		local hover = scope:Value(false)

		ButtonBase(scope, frame.TextButton) {
			autoAnimate = false,
			hover = hover,
		}
		frame.TextButton.Activated:Connect(props.select)
		
		-- name
		scope:Hydrate(titleFrame:FindFirstChild("Name")) {
			Text = scope:Computed(function(use, scope)
				return use(props.Item).Name
			end),
		}
		scope:Hydrate(titleFrame.Type) {
			Text = scope:Computed(function(use, scope)
				return use(props.Item).Type
			end),
		}
		-- price
		scope:Hydrate(priceFrame.TextLabel) {
			Text = scope:Computed(function(use, scope)
				return use(props.Item).Price
			end),
		}
		scope:Hydrate(priceFrame.ImageLabel) {
			Image = scope:Computed(function(use, scope)
				return use(props.Item).CurrencyImage
			end),
		}
		-- icon
		scope:Hydrate(iconFrame.ImageLabel) {
			Image = scope:Computed(function(use, scope)
				return use(props.Item).Image
			end),
		}

		-- Style
		scope:Hydrate(main.SelectedUIStroke) {
			Enabled = scope:Computed(function(use, scope)
				return use(props.Selected) or use(hover)
			end),
		}

		return frame
	end
end
