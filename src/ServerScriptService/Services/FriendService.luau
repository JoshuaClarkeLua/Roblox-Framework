local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Service = require(ReplicatedStorage.Modules.Common.Framework.Service)

local service = {}
local players = {} :: { [Player]: { [Player]: unknown }}

local function addFriend(player: Player, friend: Player): ()
	if friend == player then
		return
	end
	local friends = players[player]
	if not friends or friends.list[friend] then
		return
	end
	friends.numFriends += 1
	friends.list[friend] = true
	player:SetAttribute("FriendsInGame", friends.numFriends)
end

local function removeFriend(player: Player, friend: Player): ()
	if friend == player then
		return
	end
	local friends = players[player]
	if not friends or not friends.list[friend] then
		return
	end
	friends.numFriends = math.max(0, friends.numFriends - 1)
	friends.list[friend] = nil
	player:SetAttribute("FriendsInGame", friends.numFriends)
end

local function onPlayerAdded(player: Player): ()
	local friends = {
		numFriends = 0,
		list = {},
	}
	friends.loadTask = task.spawn(function()
		for _, other in ipairs(Players:GetPlayers()) do
			if other == player then
				continue
			end
			local success, isFriend
			local i = 0
			repeat
				i += 1
				success, isFriend = pcall(player.IsFriendsWith, player, other.UserId)
				if not success then
					task.wait(1)
				end
			until success or i > 3
			if success and isFriend and not friends.list[other] then
				friends.numFriends += 1
				friends.list[other] = true
				addFriend(other, player)
			end
		end
		friends.loadTask = nil
		player:SetAttribute("FriendsInGame", friends.numFriends)
	end)
	
	players[player] = friends
end

local function onPlayerRemoving(player: Player): ()
	local friends = players[player]
	if friends then
		players[player] = nil
		if friends.loadTask then
			pcall(coroutine.close, friends.loadTask)
		end
		for friend in pairs(friends.list) do
			removeFriend(friend, player)
		end
	end
end

function service.OnInit(self: Service): ()
	
end

function service.OnStart(self: Service): ()
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

export type Service = typeof(Service:new(..., service))
return Service:new("FriendService", service)