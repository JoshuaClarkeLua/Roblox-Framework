local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedService = require(ReplicatedStorage.Modules.Framework.SharedService)

export type BadgeInfo = {
	Name: string,
	Description: string,
	IconImageId: number,
	IsEnabled: boolean,
}

local service = {}
local giveCache: { [Player]: { [number]: boolean } } = {}

local function cache(player: Player, badgeId: number, has: boolean): ()
	local cache = giveCache[player]
	if cache then
		cache[badgeId] = has
	end
end

local function getCache(player: Player, badgeId: number): boolean?
	local cache = giveCache[player]
	if not cache then
		return
	end
	return cache[badgeId]
end

local function onPlayerAdded(player: Player): ()
	giveCache[player] = {}
end

local function onPlayerRemoving(player: Player): ()
	giveCache[player] = nil
end

function service:OnInit(): ()
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

function service:GiveAsync(player: Player, badgeId: number): ()
	if not player:IsDescendantOf(game) then
		return
	end
	if service:HasAsync(player, badgeId) then
		return
	end
	-- Fetch badge information
	local badgeInfo = service:GetInfoAsync(badgeId)
	if badgeInfo and badgeInfo.IsEnabled then
		-- Award badge
		local awarded, errorMessage = pcall(BadgeService.AwardBadge, BadgeService, player.UserId, badgeId)
		if awarded then
			cache(player, badgeId, true)
		else
			warn("Error while awarding badge:", errorMessage)
		end
	end
end

function service:HasAsync(player: Player, badgeId: number): boolean
	if not player:IsDescendantOf(game) then
		return false
	end
	local has = getCache(player, badgeId)
	if has ~= nil then
		return has
	end
	-- Check if the player has the badge
	local success, hasBadge = pcall(BadgeService.UserHasBadgeAsync, BadgeService, player.UserId, badgeId)
	-- If there's an error, issue a warning and exit the function
	if success then
		cache(player, badgeId, hasBadge)
	else
		warn("Error while checking if player has badge")
	end
	return success and hasBadge
end

function service:GetInfoAsync(badgeId: number): BadgeInfo?
	local success, result = pcall(BadgeService.GetBadgeInfoAsync, BadgeService, badgeId)
	if not success then
		warn("Error while fetching badge info:", result)
		return
	end
	return result
end

return SharedService:new("BadgeService", service)
