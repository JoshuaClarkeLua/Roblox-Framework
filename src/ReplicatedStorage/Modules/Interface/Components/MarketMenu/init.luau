local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage.Modules.Gui.Components.Buttons.Button)
local ItemFrame = require(ReplicatedStorage.Modules.Gui.Components.MarketMenu.ItemFrame)
local ItemList = require(ReplicatedStorage.Modules.Gui.Components.MarketMenu.ItemList)
local StatFrame = require(ReplicatedStorage.Modules.Gui.Components.MarketMenu.StatFrame)
local CloseButton = require(ReplicatedStorage.Modules.Gui.Components.Menu.CloseButton)
local MenuScreen = require(ReplicatedStorage.Modules.Gui.Components.Menu.MenuScreen)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local ButtonBase = require(ReplicatedStorage.Utils.FusionUtil.Button.ButtonBase)
local NumberUtil = require(ReplicatedStorage.Utils.NumberUtil)

export type ItemStats = {
	[number]: {
		Name: string,
		Value: string | number,
		Percentage: number?, -- default: 0
	},
}

export type Item = {
	Id: string,
	Description: string,
	LargeImage: string?,
	Stats: ItemStats,
} & ItemFrame.Item

local SCREEN = ReplicatedStorage.Assets.Interface.MarketMenu

return function(scope: FusionUtil.ScopeFusion)
	return function(props: {
		Visible: Fusion.Value<boolean>,
		Cash: Fusion.Value<number>,
		Scrap: Fusion.Value<number>,
		BuyItems: Fusion.Value<{ Item }>,
		SellItems: Fusion.Value<{ Item }>,
		buy: (index: number) -> (),
		sell: (index: number) -> (),
		close: () -> (),
	})
		local screen = SCREEN:Clone()
		local main = screen.Frame.Frame
		local closeBtn = main.Topbar.Close
		local itemsFrame = main.Items
		local itemListFrame = itemsFrame.List
		local transactionTypeFrame = itemsFrame.Transaction

		local selectedCategory = scope:Value("gun")
		local selectedTransaction = scope:Value("buy")
		local selectedIndex = scope:Value(1) :: Fusion.Value<number?>
		local itemList = scope:Computed(function(use, scope)
			local transactionType = use(selectedTransaction)
			if transactionType == "buy" then
				return use(props.BuyItems)
			elseif transactionType == "sell" then
				return use(props.SellItems)
			end
			return {}
		end)

		local function selectTransactionType(type: "buy" | "sell"): ()
			selectedIndex:set(1)
			selectedTransaction:set(type)
		end

		MenuScreen(scope, screen) {
			Visible = props.Visible,
		}

		CloseButton(scope, closeBtn) {}
		closeBtn.Activated:Connect(props.close)

		transactionTypeFrame.Buy.Activated:Connect(function()
			selectTransactionType("buy")
		end)
		Button(scope, transactionTypeFrame.Buy) {
			Selected = scope:Computed(function(use, scope)
				return use(selectedTransaction) == "buy"
			end),
		}
		transactionTypeFrame.Sell.Activated:Connect(function()
			selectTransactionType("sell")
		end)
		Button(scope, transactionTypeFrame.Sell) {
			Selected = scope:Computed(function(use, scope)
				return use(selectedTransaction) == "sell"
			end),
		}

		--[[ TopBar ]]--
		do
			local topbar = main.Topbar
			local cashFrame = topbar.Stats.Cash
			local scrapFrame = topbar.Stats.Scrap
			scope:Hydrate(cashFrame.TextLabel) {
				Text = scope:Computed(function(use, scope)
					local cash = use(props.Cash)
					return NumberUtil.commas(cash)
				end),
			}
			scope:Hydrate(scrapFrame.TextLabel) {
				Text = scope:Computed(function(use, scope)
					local scrap = use(props.Scrap)
					return NumberUtil.commas(scrap)
				end),
			}
		end

		--[[ Item Lists ]]--
		do
			local list = ItemList(scope) {
				Visible = scope:Computed(function(use, scope)
					return use(selectedTransaction) == "buy"
				end),
				Items = props.BuyItems,
				SelectedIndex = selectedIndex,
				onSelect = function(index: number)
					selectedIndex:set(index)
				end,
			}
			list.Parent = itemListFrame

			local sellList = ItemList(scope) {
				Visible = scope:Computed(function(use, scope)
					return use(selectedTransaction) == "sell"
				end),
				Items = props.SellItems,
				SelectedIndex = selectedIndex,
				onSelect = function(index: number)
					selectedIndex:set(index)
				end,
			}
			sellList.Parent = itemListFrame
		end

		--[[ Info Frame ]]--
		do
			local infoFrame = main.Info
			local displayFrame = infoFrame.Display
			local statsFrame = infoFrame.Stats.Frame

			local itemStats = scope:Computed(function(use, scope)
				local index = use(selectedIndex)
				local item = use(itemList)[index]
				return item and item.OrderedStats or {}
			end	)

			-- Display Frame
			scope:Hydrate(displayFrame.Icon.ImageLabel) {
				Image = scope:Computed(function(use, scope)
					local index = use(selectedIndex)
					local item = use(itemList)[index]
					return item and item.LargeImage or ""
				end),
			}
			scope:Hydrate(displayFrame.Description.TextLabel) {
				Text = scope:Computed(function(use, scope)
					local index = use(selectedIndex)
					local item = use(itemList)[index]
					return item and item.Description or ""
				end),
			}

			-- Stats Frame
			-- disable stock frame for now
			for _, inst in ipairs(statsFrame.Stock:GetChildren()) do
				if inst:IsA("GuiObject") then
					inst.Visible = false
				end
			end
			scope:Hydrate(statsFrame.Stats) {
				[Fusion.Children] = scope:ForPairs(itemStats, function(use, scope, index, stat)
					local frame = StatFrame(scope) {
						Name = stat.Name,
						Value = stat.Value,
						Percentage = stat.Percentage,
					}
					frame.LayoutOrder = index
					return index, frame
				end),
			}
			-- Purchase/Sell Button
			local purchaseButton = statsFrame.TransactionButton.Purchase
			local sellButton = statsFrame.TransactionButton.Sell
			purchaseButton.Activated:Connect(function()
				local index = scope.peek(selectedIndex)
				props.buy(index)
			end)
			Button(scope, purchaseButton) {}
			scope:Hydrate(purchaseButton) {
				Visible = scope:Computed(function(use, scope)
					return use(selectedTransaction) == "buy"
				end),
			}
			sellButton.Activated:Connect(function()
				local index = scope.peek(selectedIndex)
				props.sell(index)
			end)
			Button(scope, sellButton) {}
			scope:Hydrate(sellButton) {
				Visible = scope:Computed(function(use, scope)
					return use(selectedTransaction) == "sell"
				end),
			}
		end

		return screen
	end
end