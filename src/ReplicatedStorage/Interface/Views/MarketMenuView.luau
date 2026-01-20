local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local GuiGroupController = require(ReplicatedStorage.Controllers.Core.GuiGroupController)
local GameController = require(ReplicatedStorage.Controllers.GameController)
local ClientState = require(ReplicatedStorage.Controllers.GameController.ClientState)
local GameCommon = require(ReplicatedStorage.Modules.Common.GameCommon)
local ItemCommon = require(ReplicatedStorage.Modules.Common.ItemCommon)
local WeaponCommon = require(ReplicatedStorage.Modules.Common.WeaponCommon)
local MarketMenu = require(ReplicatedStorage.Modules.Gui.Components.MarketMenu)
local Fusion = require(ReplicatedStorage.Packages.Fusion)

local player = Players.LocalPlayer

local module = {}
local state = {}
local scope = Fusion.scoped(Fusion)
module.state = state
state.scope = scope

function module.init(): ()
	local shopItems = {}
	for _, tool in ipairs(ReplicatedStorage.Assets.Weapons:GetChildren()) do
		if tool:IsA("Tool") then
			local config = ItemCommon.getWeaponDisplayConfiguration(tool)
			if config and config.Price > 0 then
				table.insert(shopItems, config)
			end
		end
	end

	local backpackItems = scope:ForPairs(ClientState.BackpackItems, function(use, scope, inst, slotIndex)
		local config = ItemCommon.getWeaponDisplayConfiguration(inst)
		local sellPrice = ItemCommon.getSellPrice(config.Price, ItemCommon.getCurrencyType(config))
		config.Price = sellPrice
		config.Instance = inst
		if not config then return slotIndex, nil end
		return slotIndex, config
	end)

	MarketMenu(scope) {
		Visible = scope:Computed(function(use, scope)
			return GuiGroupController:IsVisible("MarketMenu", use)
		end),
		Cash = ClientState.Cash,
		Scrap = scope:Computed(function(use, scope)
			return use(ClientState.Scrap) + use(ClientState.BackpackScrap)
		end),
		BuyItems = shopItems,
		SellItems = backpackItems,
		buy = function(index: number)
			local config = scope.peek(shopItems)[index]
			if not config then return end
			GameController:BuyItem(config.Id)
		end,
		sell = function(index: number)
			local config = scope.peek(backpackItems)[index]
			if not config then return end
			local instance = config.Instance
			GameController:SellItem(instance)
		end,
		close = function()
			GuiGroupController:Hide("MarketMenu")
		end,
	}
end

function module.open(): ()
	GuiGroupController:Set("MarketMenu")
end

return module