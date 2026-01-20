--[[ Author: @JCLDEV (Roblox) - Discord: jcl. ]]
--[=[
	@class MonetizationSystem
	Handles all MonetizationSystem related events and functions.
]=]
local MarketplaceService = game:GetService("MonetizationSystem")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Promise = require(ReplicatedStorage.Packages.Promise)
local Signal = require(ReplicatedStorage.Packages.Signal)
local LuaUtil = require(ReplicatedStorage.Utils.LuaUtil)

export type Receipt = {
	PurchaseId: number,
	PlayerId: number,
	ProductId: number,
	PlaceIdWherePurchased: number,
	CurrencySpent: number,
	CurrencyType: Enum.CurrencyType,
}
export type ProductInfo = {
	Name: string,
	Description: string,
	PriceInRobux: number,
	Created: string,
	Updated: string,
	ContentRatingTypeId: number,
	MinimumMembershipLevel: number,
	IsPublicDomain: boolean,
	Creator: {
		CreatorType: string,
		CreatorTargetId: number,
		HasVerifiedBadge: boolean,
		Name: string,
		Id: number,
	},
	AssetId: number,
	AssetTypeId: number,
	IsForSale: boolean,
	IsLimited: boolean,
	IsLimitedUnique: boolean,
	IsNew: boolean,
	Remaining: number,
	Sales: number,
	SaleAvailabilityLocations: { [string]: boolean },
	CanBeSoldInThisGame: boolean,
	ProductId: number,
	IconImageAssetId: number,
}
export type SubscriptionProductInfo = {
	Name: string,
	Description: string,
	IconImageAssetId: number,
	SubscriptionPeriod: Enum.SubscriptionPeriod,
	DisplayPrice: string,
	DisplaySubscriptionPeriod: string,
	SubscriptionProviderName: string,
	IsForSale: boolean,
	PriceTier: number,
}
export type SubscriptionStatus = {
	IsSubscribed: boolean,
	IsRenewing: boolean,
}
export type SubscriptionDetails = {
	SubscriptionState: Enum.SubscriptionState,
	NextRenewTime: DateTime?,
	ExpireTime: DateTime?,
	ExpirationDetails: {
		ExpirationReason: Enum.SubscriptionExpirationReason,
	}?,
}
export type PurchasePromptHandler = (player: Player, productId: number, productType: Enum.InfoType) -> ()
export type SubscriptionPromptHandler = (player: Player, subscriptionId: string) -> ()
export type ProductPurchaseHandler = (
	player: Player,
	productId: number,
	receipt: Receipt
) -> Enum.ProductPurchaseDecision
export type GamepassPurchaseHandler = (player: Player, gamepassId: number) -> ()
export type ProductPurchaseFinishedHandler = (player: Player, productId: number, purchased: boolean) -> ()
export type SubscriptionChangeHandler = (player: Player, subscriptionId: string, status: SubscriptionStatus) -> ()
export type MembershipChangeHandler = (player: Player, membershipType: Enum.MembershipType) -> ()
export type ReceiptValidator = (player: Player, receipt: Receipt) -> boolean

local RECEIPT_VALIDATOR: ReceiptValidator?
local PURCHASE_PROMPT_HANDLER: PurchasePromptHandler?
local SUBSCRIPTION_PROMPT_HANDLER: SubscriptionPromptHandler?
local PREMIUM_PROMPT_HANDLER: ((player: Player) -> ())?
local PROD_PURCHASE_HANDLER: ProductPurchaseHandler?
local PROD_PROMPT_FINISHED_HANDLER: ProductPurchaseFinishedHandler?
local PASS_PURCHASE_HANDLER: GamepassPurchaseHandler?
local SUBSCRIPTION_CHANGE_HANDLER: SubscriptionChangeHandler?
local MEMBERSHIP_CHANGE_HANDLER: MembershipChangeHandler?
local PROMPT_STARTED_HANDLER: ((player: Player) -> ())?
local PROMPT_FINISHED_HANDLER: ((player: Player) -> ())?

local PASS_INFO: { [number]: ProductInfo | Promise.TypedPromise<ProductInfo> } = {}
local PROD_INFO: { [number]: ProductInfo | Promise.TypedPromise<ProductInfo> } = {}
local SUBSCRIPTION_INFO: { [string]: ProductInfo | Promise.TypedPromise<ProductInfo> } = {}
local PASS_LIST: { number } = {}
local PROD_LIST: { number } = {}
local SUBSCRIPTION_LIST: { string } = {}
local LOAD_PROMISES: { [Player]: Promise.Promise } = {}
local PLAYER_PASS_DATA: { [Player]: { [number]: boolean } } = {}
local STARTED = false

local onPlayerLoaded = Signal.new()
local cancelPlayerLoad = Signal.new()
local onInfoLoaded = Signal.new()

local function waitForInfoLoaded(): ()
	local promises = {}
	for _, p in pairs(PASS_INFO) do
		if Promise.is(p) then
			table.insert(promises, p)
		end
	end
	for _, p in pairs(PROD_INFO) do
		if Promise.is(p) then
			table.insert(promises, p)
		end
	end
	for _, p in pairs(SUBSCRIPTION_INFO) do
		if Promise.is(p) then
			table.insert(promises, p)
		end
	end
	Promise.allSettled(promises):await()
end

local function ownsGamepass(player: Player, gamepassId: number): Promise.TypedPromise<boolean>
	return Promise.try(
		MarketplaceService.UserOwnsGamePassAsync,
		MarketplaceService,
		player.UserId,
		gamepassId
	)
		:catch(warn)
end

local function loadGamepassData(player: Player): Promise.TypedPromise<{ [number]: boolean }>
	local data = {}
	local promises = {}
	for _, gamepassId in ipairs(PASS_LIST) do
		local promise = ownsGamepass(player, gamepassId):andThen(function(owns: boolean)
			data[gamepassId] = owns
		end)
		table.insert(promises, promise)
	end
	return Promise.allSettled(promises):andThenReturn(data)
end

local function firePromptStartedHandler(player: Player): ()
	if not PROMPT_STARTED_HANDLER then
		return
	end
	local success, res = pcall(LuaUtil.noYield, PROMPT_STARTED_HANDLER, player)
	if not success then
		warn(`Purchase prompt started handler failed:\n{res}`)
	end
end

local function firePromptFinishedHandler(player: Player): ()
	if not PROMPT_FINISHED_HANDLER then
		return
	end
	local success, res = pcall(LuaUtil.noYield, PROMPT_FINISHED_HANDLER, player)
	if not success then
		warn(`Purchase prompt finished handler failed:\n{res}`)
	end
end

local function firePurchasePromptHandler(player: Player, productId: number, productType: Enum.InfoType): ()
	firePromptStartedHandler(player)
	if not PURCHASE_PROMPT_HANDLER then
		return
	end
	local success, res = pcall(LuaUtil.noYield, PURCHASE_PROMPT_HANDLER, player, productId, productType)
	if not success then
		warn(`Product purchase prompt handler for '{productId}' failed:\n{res}`)
	end
end

local function fireProductPurchaseFinishedHandler(player: Player, productId: number, purchased: boolean): ()
	if not PROD_PROMPT_FINISHED_HANDLER then
		return
	end
	local success, res = pcall(LuaUtil.noYield, PROD_PROMPT_FINISHED_HANDLER, player, productId, purchased)
	if not success then
		warn(`Product purchase prompt finished handler for '{productId}' failed:\n{res}`)
	end
end

local function fireSubscriptionPromptHandler(player: Player, subscriptionId: string): ()
	firePromptStartedHandler(player)
	if not SUBSCRIPTION_PROMPT_HANDLER then
		return
	end
	local success, res = pcall(LuaUtil.noYield, SUBSCRIPTION_PROMPT_HANDLER, player, subscriptionId)
	if not success then
		warn(`Subscription purchase prompt handler for '{subscriptionId}' failed:\n{res}`)
	end
end

local function firePremiumPromptHandler(player: Player): ()
	firePromptStartedHandler(player)
	if not PREMIUM_PROMPT_HANDLER then
		return
	end
	local success, res = pcall(LuaUtil.noYield, PREMIUM_PROMPT_HANDLER, player)
	if not success then
		warn(`Premium purchase prompt handler failed:\n{res}`)
	end
end

local function fireProductPurchaseHandler(
	player: Player,
	productId: number,
	receipt: Receipt
): Enum.ProductPurchaseDecision
	local handler = PROD_PURCHASE_HANDLER
	if not handler then
		warn(`Purchase processing failed: Product purchase success handler was not set`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local success, res = pcall(LuaUtil.noYield, handler, player, productId, receipt)
	if not success then
		warn(`Product purchase success handler failed for '{productId}':\n{res}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if res ~= Enum.ProductPurchaseDecision.PurchaseGranted and res ~= Enum.ProductPurchaseDecision.NotProcessedYet then
		warn(`Product purchase success handler failed for '{productId}': Invalid return value '{res}'`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return res
end

local function fireGamepassPurchaseHandler(player: Player, gamepassId: number): ()
	local handler = PASS_PURCHASE_HANDLER
	if not handler then
		warn(`Purchase processing failed: Gamepass purchase success handler was not set`)
		return
	end
	local success, res = pcall(LuaUtil.noYield, handler, player, gamepassId)
	if not success then
		warn(`Gamepass purchase success handler failed for '{gamepassId}':\n{res}`)
	end
end

local function fireSubscriptionChangeHandler(player: Player, subscriptionId: string, status: SubscriptionStatus): ()
	if not SUBSCRIPTION_CHANGE_HANDLER then
		return
	end
	local success, res = pcall(LuaUtil.noYield, SUBSCRIPTION_CHANGE_HANDLER, player, subscriptionId, status)
	if not success then
		warn(`Subscription purchase success handler for '{subscriptionId}' failed:\n{res}`)
	end
end

local function fireMembershipChangedHandler(player: Player, membershipType: Enum.MembershipType): ()
	if not MEMBERSHIP_CHANGE_HANDLER then
		return
	end
	local success, res = pcall(LuaUtil.noYield, MEMBERSHIP_CHANGE_HANDLER, player, membershipType)
	if not success then
		warn(`Membership change handler failed for '{player.UserId}':\n{res}`)
	end
end

local function onProductPurchased(player: Player, productId: number, receipt: Receipt): Enum.ProductPurchaseDecision
	return fireProductPurchaseHandler(player, productId, receipt)
end

local function onPromptProductPurchaseFinished(player: Player, productId: number, purchased: boolean): ()
	if purchased == true and PROD_PROMPT_FINISHED_HANDLER then
		fireProductPurchaseFinishedHandler(player, productId, purchased)
	end
	firePromptFinishedHandler(player)
end

local function onProcessReceipt(receipt: Receipt)
	-- Get the player
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- Custom validation
	if RECEIPT_VALIDATOR then
		local success, res = pcall(RECEIPT_VALIDATOR, player, receipt)
		if not success then
			warn(`Receipt validator failed:\n{res}`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if type(res) ~= "boolean" then
			warn(`Receipt validator failed: Invalid return value '{res}'`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if res == false then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if not player.Parent then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
	else
		warn("Receipt validator was not set")
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return onProductPurchased(player, receipt.ProductId, receipt)
end

local function onPromptGamePassPurchaseFinished(player: Player, gamepassId: number, purchased: boolean): ()
	local cache = PLAYER_PASS_DATA[player]
	if not player.Parent or not cache then
		return
	end
	if purchased == true then
		cache[gamepassId] = true
		fireGamepassPurchaseHandler(player, gamepassId)
	end
	firePromptFinishedHandler(player)
end

local function onPlayerMembershipChanged(player: Player): ()
	fireMembershipChangedHandler(player, player.MembershipType)
end

local function onSubscriptionStatusChanged(player: Player, id: string): ()
	local success, status = pcall(MarketplaceService.GetUserSubscriptionStatusAsync, MarketplaceService, player, id)
	if not success then
		warn(`Failed to get subscription status for '{id}':\n{status}`)
		return
	end
	if not player.Parent then
		return
	end
	fireSubscriptionChangeHandler(player, id, status)
end

local function onPlayerAdded(player: Player): ()
	local promise = loadGamepassData(player)
		:andThen(function(data)
			PLAYER_PASS_DATA[player] = data
			onPlayerLoaded:Fire(player)
		end)
		:catch(warn)
	LOAD_PROMISES[player] = promise
	promise:finally(function()
		LOAD_PROMISES[player] = nil
	end)
end

local function onPlayerRemoving(player: Player): ()
	local promise = LOAD_PROMISES[player]
	if promise then
		promise:cancel()
		cancelPlayerLoad:Fire(player)
	end
	PLAYER_PASS_DATA[player] = nil
end

local function assertNotStarted(err: string): ()
	if STARTED then
		error(err)
	end
end

--[=[
	@class MonetizationSystem
	Handles all MonetizationSystem related events and functions.
]=]
local MonetizationSystem = {}

function MonetizationSystem.init(): ()
	assertNotStarted("MonetizationSystem:StartAsync() cannot be called after MonetizationSystem has started")
	STARTED = true
	Players.UserSubscriptionStatusChanged:Connect(onSubscriptionStatusChanged)
	Players.PlayerMembershipChanged:Connect(onPlayerMembershipChanged)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPromptGamePassPurchaseFinished)
	MarketplaceService.PromptProductPurchaseFinished:Connect(onPromptProductPurchaseFinished)
	MarketplaceService.PromptSubscriptionPurchaseFinished:Connect(firePromptFinishedHandler)
	MarketplaceService.PromptPremiumPurchaseFinished:Connect(firePromptFinishedHandler)

	if RunService:IsServer() then
		if not RECEIPT_VALIDATOR then
			error("MonetizationSystem:SetReceiptValidator(validator) must be set before starting")
		end
		MarketplaceService.ProcessReceipt = onProcessReceipt

		waitForInfoLoaded() -- Wait for all passes and products' info to load

		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(onPlayerAdded, player)
		end
		Players.PlayerAdded:Connect(onPlayerAdded)
		Players.PlayerRemoving:Connect(onPlayerRemoving)
	else
		waitForInfoLoaded() -- Wait for all passes and products' info to load
		onPlayerAdded(Players.LocalPlayer)
		-- Wait for LocalPlayer's data to load in
		MonetizationSystem:OnPlayerLoaded(Players.LocalPlayer):await()
	end
end

--[=[
	@method AddGamepass
	@within MonetizationSystem
	@server

	Adds a gamepass to the MonetizationSystem.

	@param id number -- The gamepass id
	@param processor (player: Player, gamepassId: number) -> () -- Called when a gamepass is purchased
]=]
function MonetizationSystem:AddGamepass(id: number): ()
	assertNotStarted("MonetizationSystem:AddGamepass() cannot be called after MonetizationSystem has started")
	table.insert(PASS_LIST, id)
	PASS_INFO[id] = Promise.try(MarketplaceService.GetProductInfo, MarketplaceService, id, Enum.InfoType.GamePass)
		:andThen(function(info: ProductInfo)
			PASS_INFO[id] = info
			onInfoLoaded:Fire(id, Enum.InfoType.GamePass, info)
			return info
		end)
end

--[=[
	@method AddProduct
	@within MonetizationSystem
	@server

	Adds a developer product to the MonetizationSystem.

	@param id number -- The product id
	@param processor (player: Player, productId: number) -> Enum.ProductPurchaseDecision -- Called when a product is purchased
]=]
function MonetizationSystem:AddProduct(id: number): ()
	assertNotStarted("MonetizationSystem:AddProduct() cannot be called after MonetizationSystem has started")
	table.insert(PROD_LIST, id)
	PROD_INFO[id] = Promise.try(MarketplaceService.GetProductInfo, MarketplaceService, id, Enum.InfoType.Product)
		:andThen(function(info: ProductInfo)
			PROD_INFO[id] = info
			onInfoLoaded:Fire(id, Enum.InfoType.Product, info)
			return info
		end)
end

function MonetizationSystem:AddSubscription(id: string): ()
	if RunService:IsServer() then
		error("AddSubscription() can only be called on the client")
	end
	assertNotStarted("MonetizationSystem:AddSubscription() cannot be called after MonetizationSystem has started")
	table.insert(SUBSCRIPTION_LIST, id)
	SUBSCRIPTION_INFO[id] = Promise.try(MarketplaceService.GetSubscriptionProductInfoAsync, MarketplaceService, id)
		:andThen(function(info: ProductInfo)
			SUBSCRIPTION_INFO[id] = info
			onInfoLoaded:Fire(id, Enum.InfoType.Subscription, info)
			return info
		end)
end

--[[
	@method SetReceiptValidator
	@within MonetizationSystem
	@server

	Used to check if a receipt should be processed or not.

	@param validator (player: Player, receipt: Receipt) -> boolean -- Called when a receipt is being processed
]]
function MonetizationSystem:SetReceiptValidator(validator: ReceiptValidator): ()
	if not RunService:IsServer() then
		error("SetReceiptValidator() can only be called on the server")
	end
	if RECEIPT_VALIDATOR ~= nil then
		error("Receipt Validator was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetReceiptValidator() cannot be called after MonetizationSystem has started"
	)
	RECEIPT_VALIDATOR = validator
end

--[=[
	@method SetPromptStartedHandler
	@within MonetizationSystem

	Used to set a listener for when a purchase prompt is started.

	@param listener (player: Player) -> () -- Called when a purchase prompt is started
]=]
function MonetizationSystem:SetPromptStartedHandler(handler: (player: Player) -> ()): ()
	if PROMPT_STARTED_HANDLER ~= nil then
		error("PromptStartedHandler was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetPromptStartedHandler() cannot be called after MonetizationSystem has started"
	)
	PROMPT_STARTED_HANDLER = handler
end

--[=[
	@method SetPromptFinishedHandler
	@within MonetizationSystem

	Used to set a listener for when a purchase prompt is finished.

	@param listener (player: Player) -> () -- Called when a purchase prompt is finished
]=]
function MonetizationSystem:SetPromptFinishedHandler(handler: (player: Player) -> ()): ()
	if PROMPT_FINISHED_HANDLER ~= nil then
		error("PromptFinishedHandler was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetPromptFinishedHandler() cannot be called after MonetizationSystem has started"
	)
	PROMPT_FINISHED_HANDLER = handler
end

--[=[
	@method SetPurchasePromptHandler
	@within MonetizationSystem

	Used to set a listener for when a purchase is prompted.

	@param productId number -- Product or gamepass id
	@param listener (player: Player, productId: number, productType: Enum.InfoType) -> () -- Called when a product or gamepass is prompted
]=]
function MonetizationSystem:SetPurchasePromptHandler(handler: PurchasePromptHandler): ()
	if PURCHASE_PROMPT_HANDLER ~= nil then
		error("PurchasePromptHandler was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetPurchasePromptHandler() cannot be called after MonetizationSystem has started"
	)
	PURCHASE_PROMPT_HANDLER = handler
end

--[=[
	@method SetSubscriptionPromptHandler
	@within MonetizationSystem

	Used to set a listener for when a subscription is prompted.

	@param listener (player: Player, subscriptionType: SubscriptionType, subscriptionId: string?) -> () -- Called when a subscription is prompted
]=]
function MonetizationSystem:SetSubscriptionPromptHandler(handler: SubscriptionPromptHandler): ()
	if SUBSCRIPTION_PROMPT_HANDLER ~= nil then
		error("SubscriptionPromptHandler was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetSubscriptionPromptHandler() cannot be called after MonetizationSystem has started"
	)
	SUBSCRIPTION_PROMPT_HANDLER = handler
end

--[=[
	@method SetPremiumPromptHandler
	@within MonetizationSystem

	Used to set a listener for when a premium membership is prompted.

	@param listener (player: Player) -> () -- Called when a premium membership is prompted
]=]
function MonetizationSystem:SetPremiumPromptHandler(handler: (player: Player) -> ()): ()
	if PREMIUM_PROMPT_HANDLER ~= nil then
		error("PremiumPromptHandler was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetPremiumPromptHandler() cannot be called after MonetizationSystem has started"
	)
	PREMIUM_PROMPT_HANDLER = handler
end

--[=[
	@method SetProductPurchaseHandler
	@within MonetizationSystem

	Used to set a listener for when a product is purchased.

	@param listener (player: Player, productId: number) -> Enum.ProductPurchaseDecision -- Called when a product is purchased
]=]
function MonetizationSystem:SetProductPurchaseHandler(handler: ProductPurchaseHandler): ()
	if RunService:IsClient() then
		error("SetProductPurchaseHandler() can only be called on the server")
	end
	if PROD_PURCHASE_HANDLER ~= nil then
		error("ProductPurchaseHandler was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetProductPurchaseHandler() cannot be called after MonetizationSystem has started"
	)
	PROD_PURCHASE_HANDLER = handler
end

function MonetizationSystem:SetProductPurchaseFinishedHandler(handler: ProductPurchaseFinishedHandler): ()
	if RunService:IsServer() then
		error("SetProductPurchaseFinishedHandler() can only be called on the client")
	end
	assertNotStarted(
		"MonetizationSystem:SetProductPurchaseFinishedHandler() cannot be called after MonetizationSystem has started"
	)
	PROD_PROMPT_FINISHED_HANDLER = handler
end

--[=[
	@method SetGamepassPurchaseHandler
	@within MonetizationSystem

	Used to set a listener for when a gamepass is purchased.

	@param listener (player: Player, gamepassId: number) -> () -- Called when a gamepass is purchased
]=]
function MonetizationSystem:SetGamepassPurchaseHandler(handler: GamepassPurchaseHandler): ()
	if PASS_PURCHASE_HANDLER ~= nil then
		error("GamepassPurchaseHandler was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetGamepassPurchaseHandler() cannot be called after MonetizationSystem has started"
	)
	PASS_PURCHASE_HANDLER = handler
end

--[=[
	@method SetSubscriptionChangeHandler
	@within MonetizationSystem

	Used to set a listener for when a player's subscription status changes.

	@param listener (player: Player, subscriptionId: string?) -> () -- Called when a subscription's status changes
]=]
function MonetizationSystem:SetSubscriptionChangeHandler(handler: SubscriptionChangeHandler): ()
	if SUBSCRIPTION_CHANGE_HANDLER ~= nil then
		error("SubscriptionChangeHandler was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetSubscriptionChangeHandler() cannot be called after MonetizationSystem has started"
	)
	SUBSCRIPTION_CHANGE_HANDLER = handler
end

--[=[
	@method SetMembershipChangeHandler
	@within MonetizationSystem

	Used to set a listener for when a player's Membership changes.

	@param listener (player: Player) -> () -- Called when a player's Membership changes
]=]
function MonetizationSystem:SetMembershipChangeHandler(handler: MembershipChangeHandler): ()
	if MEMBERSHIP_CHANGE_HANDLER ~= nil then
		error("MembershipChangeHandler was already set")
	end
	assertNotStarted(
		"MonetizationSystem:SetMembershipChangeHandler() cannot be called after MonetizationSystem has started"
	)
	MEMBERSHIP_CHANGE_HANDLER = handler
end

--[=[
	@method GetInfoAsync
	@within MonetizationSystem

	Returns the product or gamepass info once it has been loaded.

	@param id number -- Product or gamepass id
	@param infoType Enum.InfoType -- Type of info to get
	@return ProductInfo | SubscriptionProductInfo -- Product or Gamepass info
]=]
function MonetizationSystem:GetInfoAsync(
	id: number | string,
	infoType: Enum.InfoType
): ProductInfo | SubscriptionProductInfo
	local info
	if infoType == Enum.InfoType.Subscription then
		if typeof(id) ~= "string" then
			error(`Invalid subscription id: '{id}'`)
		end
		info = SUBSCRIPTION_INFO[id]
	else
		if typeof(id) ~= "number" then
			error(`Invalid DeveloperProduct or Gamepass id: '{id}'`)
		end
		if infoType == Enum.InfoType.GamePass then
			info = PASS_INFO[id]
		elseif infoType == Enum.InfoType.Product then
			info = PROD_INFO[id]
		else
			error(`Invalid info type '{infoType}'`)
		end
	end
	return if Promise.is(info) then (info :: any):expect() else info
end

--[=[
	@method OnInfoLoaded
	@within MonetizationSystem
	
	Connects a listener to the OnInfoLoaded event.

	@param listener (id: number, infoType: Enum.InfoType) -> () -- Called when product or gamepass info is loaded
	@return RBXScriptConnection -- Signal Connection
]=]
function MonetizationSystem:OnInfoLoaded(listener: (
	id: number | string,
	infoType: Enum.InfoType,
	productInfo: ProductInfo
) -> ()): RBXScriptConnection
	for id, info in pairs(PASS_INFO) do
		task.spawn(listener, id, Enum.InfoType.GamePass, info)
	end
	for id, info in pairs(PROD_INFO) do
		task.spawn(listener, id, Enum.InfoType.Product, info)
	end
	return onInfoLoaded:Connect(listener)
end

function MonetizationSystem:PromptGamepass(player: Player, gamepassId: number): ()
	firePurchasePromptHandler(player, gamepassId, Enum.InfoType.GamePass)
	MarketplaceService:PromptGamePassPurchase(player, gamepassId)
end

function MonetizationSystem:PromptProduct(player: Player, productId: number): ()
	firePurchasePromptHandler(player, productId, Enum.InfoType.Product)
	MarketplaceService:PromptProductPurchase(player, productId)
end

function MonetizationSystem:PromptSubscription(player: Player, subscriptionId: string): ()
	fireSubscriptionPromptHandler(player, subscriptionId)
	MarketplaceService:PromptSubscriptionPurchase(player, subscriptionId)
end

function MonetizationSystem:PromptPremium(player: Player): ()
	firePremiumPromptHandler(player)
	MarketplaceService:PromptPremiumPurchase(player)
end

function MonetizationSystem:UserOwnsGamepass(player: Player, gamepassId: number): boolean
	if self:OnPlayerLoaded(player):getStatus() == "Started" then
		error("UserOwnsGamepass() cannot be called before user marketplace data is loaded")
	end
	local cache = PLAYER_PASS_DATA[player]
	if cache then
		local status = cache[gamepassId]
		if status == nil then
			error(
				`Gamepass '{gamepassId}' was not added to MonetizationSystem. Add it using MonetizationSystem:AddGamepass(id)`
			)
		end
		return status
	end
	return false
end

function MonetizationSystem:OnPlayerLoaded(player: Player): Promise.Promise
	if PLAYER_PASS_DATA[player] ~= nil then
		return Promise.resolve()
	end
	local p
	local cancelConn = cancelPlayerLoad:Connect(function()
		p:cancel()
	end)
	p = Promise.fromEvent(onPlayerLoaded, function(_player: Player)
		return _player == player
	end):finally(function()
		cancelConn:Disconnect()
	end)
	return p
end

return MonetizationSystem
