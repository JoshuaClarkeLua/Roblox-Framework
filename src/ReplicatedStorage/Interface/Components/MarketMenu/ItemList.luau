local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemFrame = require(ReplicatedStorage.Modules.Gui.Components.MarketMenu.ItemFrame)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)

local SCREEN = ReplicatedStorage.Assets.Interface.MarketMenu
local ITEM_LIST = SCREEN.Frame.Frame.Items.List.ScrollingFrame
ITEM_LIST.Parent = nil

return function(scope: FusionUtil.ScopeFusion)
	return function(props: {
		Visible: Fusion.Value<boolean>,
		Items: Fusion.Value<{ ItemFrame.Item }>,
		SelectedIndex: Fusion.Value<number?>,
		onSelect: (index: number) -> (),
	})
		local frame = ITEM_LIST:Clone()
		local items = {}

		scope:Hydrate(frame) {
			Visible = props.Visible,
		}
		
		scope:Hydrate(frame) {
			[Fusion.Children] = scope:ForPairs(scope:Computed(function(use, scope)
				local visible = use(props.Visible)
				if not visible then return items end
				items = use(props.Items)
				return items
			end), function(use, scope, index, item)
				local frame = ItemFrame(scope) {
					Visible = true,
					Item = item,
					Selected = scope:Computed(function(use, scope)
						return use(props.SelectedIndex) == index
					end),
					select = function()
						props.onSelect(index)
					end,
				}
				frame.LayoutOrder = index

				return index, frame
			end)
		}
		return frame
	end
end