local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonetizationEvents = require(ReplicatedStorage.Modules.Monetization.MonetizationEvents)
local Gamepass = require(ReplicatedStorage.Modules.Configs.Monetization.Gamepass)
local GamepassConfig = require(ReplicatedStorage.Modules.Configs.Monetization.GamepassConfig)
local Product = require(ReplicatedStorage.Modules.Configs.Monetization.Product)
local ProductConfig = require(ReplicatedStorage.Modules.Configs.Monetization.ProductConfig)
local MarketplaceService = require(ReplicatedStorage.SharedServices.Core.MarketplaceService)

local function productPurchaseFinishedHandler(player: Player, id: number, purchased: boolean): ()
	local fn = ProductConfig[id]
	if not fn then
		return
	end
	fn(player)
end

local function gamepassPurchaseHandler(player: Player, id: number): ()
	local fn = GamepassConfig[id]
	if not fn then
		return
	end
	MonetizationEvents.purchase_successful:Fire(id, Enum.InfoType.GamePass)
	fn(player)
end

local function productPurchaseHandler(player: Player, id: number): ()
	MonetizationEvents.purchase_successful:Fire(id, Enum.InfoType.Product)
end

local function onPromptStarted(player: Player): ()
	MonetizationEvents.purchase_prompt_started:Fire()
end

local function onPromptFinished(player: Player): ()
	MonetizationEvents.purchase_prompt_finished:Fire()
end

return function()
	local function addProducts(products): ()
		for _, id in pairs(products) do
			if typeof(id) == "number" then
				MarketplaceService:AddProduct(id)
			else
				addProducts(id)
			end
		end
	end
	local function addGamepasses(gamepasses): ()
		for _, id in pairs(Gamepass) do
			if typeof(id) == "number" then
				MarketplaceService:AddGamepass(id)
			else
				addGamepasses(id)
			end
		end
	end

	-- Add products and gamepasses
	addProducts(Product)
	addGamepasses(Gamepass)
	-- Set handlers
	MarketplaceService:SetProductPurchaseFinishedHandler(productPurchaseFinishedHandler)
	MarketplaceService:SetGamepassPurchaseHandler(gamepassPurchaseHandler)
	MarketplaceService:SetPromptStartedHandler(onPromptStarted)
	MarketplaceService:SetPromptFinishedHandler(onPromptFinished)

	ReplicatedStorage.Remotes.Core.monetization.ProductPurchased.OnClientEvent:Connect(productPurchaseHandler)
end
