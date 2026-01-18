local service = {}
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameCommon = require(ReplicatedStorage.Modules.Common.GameCommon)
local ItemCommon = require(ReplicatedStorage.Modules.Common.ItemCommon)
local SessionService = require(ServerScriptService.Services.Core.SessionService)
local Service = require(ReplicatedStorage.Modules.Framework.Service)

local function loadPlayer(player: Player, session: SessionService.Session): ()
	if not SessionService:IsLoaded(player) then
		return
	end
	
end

function service:OnInit()
	SessionService:OnLoaded(loadPlayer)
end

function service:OnStart()
	
end

function service:GetCurrency(player: Player, currencyType: GameCommon.Currency): number
	if not SessionService:IsLoaded(player) then
		return 0
	end
	local session = SessionService:GetSession(player)
	if currencyType == "scrap" then
		return session.Save.Data.Scrap :: number
	elseif currencyType == "cash" then
		return session.Save.Data.Cash :: number
	end
	error("Invalid currency type: " .. currencyType)
end

function service:SetCurrency(player: Player, currencyType: GameCommon.Currency, value: number): ()
	if not SessionService:IsLoaded(player) then
		return
	end
	local session = SessionService:GetSession(player)
	if currencyType == "scrap" then
		session.Save:SetValue("Scrap", value)
	elseif currencyType == "cash" then
		session.Save:SetValue("Cash", value)
	else
		error("Invalid currency type: " .. currencyType)
	end
end

function service:AddCurrency(player: Player, currencyType: GameCommon.Currency, amount: number): ()
	local currentAmount = self:GetCurrency(player, currencyType)
	local newAmount = currentAmount + amount
	self:SetCurrency(player, currencyType, newAmount)
end

function service:SetBounty(player: Player, value: number): ()
	if not SessionService:IsLoaded(player) then
		return
	end
	local session = SessionService:GetSession(player)
	session.Save:SetValue("Bounty", value)
end

function service:GetBounty(player: Player): number
	if not SessionService:IsLoaded(player) then
		return 0
	end
	local session = SessionService:GetSession(player)
	return session.Save.Data.Bounty :: number
end

function service:AddBounty(player: Player, amount: number): ()
	local currentAmount = self:GetBounty(player)
	local newAmount = currentAmount + amount
	self:SetBounty(player, newAmount)
end

function service:BuyItem(player: Player, itemId: string): ()
	local itemInstance = ItemCommon.getItemFromId(itemId)
	if not itemInstance then
		return
	end
	local config = ItemCommon.getConfiguration(itemInstance)
	local currencyType = ItemCommon.getCurrencyType(config)
	local price = ItemCommon.getPrice(config)
	local amount = self:GetCurrency(player, currencyType)
	if amount < price then
		return
	end
	self:AddCurrency(player, currencyType, -price)
	local clone = itemInstance:Clone()
	clone.Parent = player.Backpack
end

function service:SellItem(player: Player, itemId: string): ()
	local itemInstance = ItemCommon.getItemFromId(itemId)
	if not itemInstance then
		return
	end
	local config = ItemCommon.getConfiguration(itemInstance)
	local currencyType = ItemCommon.getCurrencyType(config)
	local price = ItemCommon.getPrice(config)
	local sellPrice = ItemCommon.getSellPrice(price, currencyType)
	self:AddCurrency(player, currencyType, sellPrice)
end

return Service:new("GameService", service)
