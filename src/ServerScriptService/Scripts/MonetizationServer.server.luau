local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Remotes = ReplicatedStorage.Remotes.Core
local SessionService = require(ServerScriptService.Services.Core.SessionService)
local Gamepass = require(ReplicatedStorage.Modules.Configs.Monetization.Gamepass)
local GamepassConfig = require(ReplicatedStorage.Modules.Configs.Monetization.GamepassConfig)
local Product = require(ReplicatedStorage.Modules.Configs.Monetization.Product)
local ProductConfig = require(ReplicatedStorage.Modules.Configs.Monetization.ProductConfig)
local MarketplaceService = require(ReplicatedStorage.SharedServices.Core.MarketplaceService)

local function receiptValidator(player: Player, receipt: MarketplaceService.Receipt): boolean
	return SessionService:WaitForLoad(player) ~= nil
end

local function productPurchaseHandler(player: Player, id: number): Enum.ProductPurchaseDecision
	local fn = ProductConfig[id]
	if not fn then
		error(`Product function not found for '{id}'`)
	end
	local session = SessionService:GetSession(player)
	local save = session.Save
	local count = save.Data.ProductPurchases[id] or 0
	if fn(player) == false then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	save:SetValue(`ProductPurchases.{id}`, count + 1)
	SessionService:Save(player)
	Remotes.monetization.ProductPurchased:FireClient(player, id)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function gamepassPurchaseHandler(player: Player, id: number): ()
	local session = SessionService:WaitForLoad(player)
	if not session then
		return
	end
	local fn = GamepassConfig[id]
	if fn then
		fn(player, id)
	end
end

local function init()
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

	-- Set handlers
	MarketplaceService:SetProductPurchaseHandler(productPurchaseHandler)
	MarketplaceService:SetReceiptValidator(receiptValidator)
	MarketplaceService:SetGamepassPurchaseHandler(gamepassPurchaseHandler)
	-- Add products and gamepasses
	addProducts(Product)
	addGamepasses(Gamepass)
	-- Add load task to SessionService
	SessionService:OnLoading(function(player: Player)
		-- wait for player marketplace data to load
		MarketplaceService:OnPlayerLoaded(player):await()
	end)
end

init()