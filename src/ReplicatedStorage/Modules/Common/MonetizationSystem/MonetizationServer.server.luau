local ServerScriptService = game:GetService("ServerScriptService")

local SessionService = require(ServerScriptService.Services.SessionService)
local Gamepass = require(script.Parent.Config.Gamepass)
local Product = require(script.Parent.Config.Product)
local system = require(script.Parent)

local function receiptValidator(player: Player, receipt: system.Receipt): boolean
	return SessionService:WaitForLoad(player) ~= nil
end

local function onProductPurchaseProcessed(player: Player, id: number): ()
	local session = SessionService:GetSession(player)
	local save = session.Save
	local count = save.Data.ProductPurchases[id] or 0
	save:SetValue(`ProductPurchases.{id}`, count + 1)
	SessionService:Save(player)
end

local function addProducts(products): ()
	for _, id in pairs(products) do
		if typeof(id) == "number" then
			system:AddProduct(id)
		else
			addProducts(id)
		end
	end
end
local function addGamepasses(gamepasses): ()
	for _, id in pairs(Gamepass) do
		if typeof(id) == "number" then
			system:AddGamepass(id)
		else
			addGamepasses(id)
		end
	end
end

-- Set handlers
system:SetReceiptValidator(receiptValidator)
system.onProductPurchaseProcessed:Connect(onProductPurchaseProcessed)
-- Add products and gamepasses
addProducts(Product)
addGamepasses(Gamepass)
-- Add load task to SessionService
SessionService:OnLoading(function(player: Player)
	-- wait for player marketplace data to load
	system:OnPlayerLoaded(player):await()
end)
-- Initialize the system
task.defer(system.init)