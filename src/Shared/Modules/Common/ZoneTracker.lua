local HttpService = game:GetService("HttpService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Assert = require(ReplicatedStorage.Modules.Utils.Assert)

type PlayerData = { [Zone]: { [BasePart]: boolean } }
export type Zone = number | string

local ZONE_COLLISION_GROUP = "Zone"
local NON_COLLIDE = {}
PhysicsService:RegisterCollisionGroup(ZONE_COLLISION_GROUP)
local FILTER = OverlapParams.new()
FILTER.CollisionGroup = ZONE_COLLISION_GROUP

local ZoneTracker = {}
ZoneTracker.__index = ZoneTracker

local function _new(track: thread, playerAdded: RBXScriptSignal?, playerRemoving: RBXScriptSignal?)
	return setmetatable({
		_destroyed = false,
		_playerAdded = playerAdded,
		_playerRemoving = playerRemoving,
		_track = track,
		_zones = {} :: { [BasePart]: Zone },
		_players = {} :: { [Player]: PlayerData },

		_OnEnter = Signal.new() :: Signal.Signal<Player, Zone, BasePart>,
		_OnExit = Signal.new() :: Signal.Signal<Player, Zone>,
	}, ZoneTracker)
end
export type ZoneTracker = typeof(_new(...))

local function initTrackThread(self: ZoneTracker, updateSpeed: number): ()
	while not self._destroyed do
		-- Remove old collision groups
		for group in pairs(NON_COLLIDE) do
			if not PhysicsService:IsCollisionGroupRegistered(group) then
				NON_COLLIDE[group] = nil
			end
		end
		-- Disable collisions on new collision groups
		for _, group in ipairs(PhysicsService:GetRegisteredCollisionGroups()) do
			if group.name ~= ZONE_COLLISION_GROUP and NON_COLLIDE[group.name] == nil then
				PhysicsService:CollisionGroupSetCollidable(ZONE_COLLISION_GROUP, group.name, false)
			end
		end
		-- Check for player zone changes
		for player, old in pairs(self._players) do
			local char = player.Character
			if not char then continue end
			local cf, size = char:GetBoundingBox()
			local parts = workspace:GetPartBoundsInBox(cf, size, FILTER)
			local new = {}
			for _, part in ipairs(parts) do
				local zone = self._zones[part]
				if zone then
					if new[zone] then
						new[zone][part] = true
					else
						new[zone] = { [part] = true }
						if old[zone] then
							old[zone] = nil
						else
							self._OnEnter:FireDeferred(player, zone, part)
						end
					end
				end
			end
			self._players[player] = new
			for zone in pairs(old) do
				self._OnExit:FireDeferred(player, zone)
			end
		end
		task.wait(updateSpeed)
	end
end

function ZoneTracker.new(trackOnJoin: boolean?, updateSpeed: number?): ZoneTracker
	Assert.param(trackOnJoin, "boolean" , "nil")(updateSpeed, "number", "nil")
	local self: ZoneTracker
	local playerAdded, playerRemoving
	if trackOnJoin == true then
		playerAdded = Players.PlayerAdded:Connect(function(player)
			self:TrackPlayer(player)
		end)
		playerRemoving = Players.PlayerRemoving:Connect(function(player)
			self:UntrackPlayer(player)
		end)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(self.TrackPlayer, self, player)
		end
	end
	local track = task.defer(function()
		initTrackThread(self, updateSpeed or .05)
	end)
	self = _new(track, playerAdded, playerRemoving)
	return self
end

function ZoneTracker:Destroy(): ()
	self._destroyed = true
	if coroutine.status(self._track) == "suspended" then
		coroutine.close(self._track)
	end
	if self._playerAdded then
		self._playerAdded:Disconnect()
	end
	if self._playerRemoving then
		self._playerRemoving:Disconnect()
	end
	for player in pairs(self._players) do
		self:UntrackPlayer(player)
	end
end

function ZoneTracker:Add(part: BasePart, zone: Zone?): Zone
	Assert.param(part, "BasePart")(zone, "nil", "string", "number")
	if self._zones[part] then
		return self._zones[part]
	end
	local _zone = zone or HttpService:GenerateGUID(false)
	part:SetAttribute("__CollisionGroup", part.CollisionGroup)
	part.CollisionGroup = ZONE_COLLISION_GROUP
	self._zones[part] = _zone
	return _zone
end

function ZoneTracker:AddAll(parts: { BasePart }, zone: Zone?): ()
	Assert.param(parts, "table")(zone, "nil", "string", "number")
	for _, part in ipairs(parts) do
		self:Add(part, zone)
	end
end

function ZoneTracker:Remove(part: BasePart): ()
	Assert.param(part, "BasePart")
	local zone = self._zones[part]
	if zone then
		self._zones[part] = nil
		for player, data in pairs(self._players) do
			local zoneParts = data[zone]
			if zoneParts and zoneParts[part] then
				zoneParts[part] = nil
				if next(zoneParts) == nil then
					data[zone] = nil
					self._OnExit:Fire(player, zone)
				end
			end
		end
	end
	local collisionGroup = part:GetAttribute("__CollisionGroup")
	if collisionGroup then
		part:SetAttribute("__CollisionGroup", nil)
		part.CollisionGroup = collisionGroup
	end
end

function ZoneTracker:RemoveAll(parts: { BasePart }): ()
	Assert.param(parts, "table")
	for part in pairs(parts) do
		ZoneTracker:Remove(part)
	end
end

function ZoneTracker:RemoveZone(zone: Zone): ()
	Assert.param(zone, "string", "number")
	for part, _zone in pairs(self._zones) do
		if _zone == zone then
			self._zones[part] = nil 
		end
	end
	for player, data in pairs(self._players) do
		if data[zone] then
			data[zone] = nil
			self._OnExit:Fire(player, zone)
		end
	end
end

function ZoneTracker:TrackPlayer(player: Player): ()
	Assert.param(player, "Player")
	self._players[player] = {}
end

function ZoneTracker:UntrackPlayer(player: Player): ()
	Assert.param(player, "Player")
	local data = self._players[player]
	if data then
		self._players[player] = nil
		-- Fire OnExit for all zones
		for zone, parts in pairs(data) do
			self._OnExit:Fire(player, zone)
		end
	end
end

function ZoneTracker:GetPlayerZones(player: Player): { Zone }
	Assert.param(player, "Player")
	local zones = {}
	local data = self._players[player]
	if data then
		for zone in pairs(data) do
			table.insert(zones, zone)
		end
	end
	return zones
end

function ZoneTracker:GetPlayerZoneParts(player: Player, zone: Zone): { [BasePart]: unknown }
	Assert.param(player, "Player")(zone, "string", "number")
	local data = self._players[player]
	return data and data[zone] or {}
end

function ZoneTracker:OnEnter(listener: (player: Player, zone: Zone, part: BasePart) -> ()): () -> ()
	return self._OnEnter:Connect(listener)
end

function ZoneTracker:OnExit(listener: (player: Player, zone: Zone) -> ()): () -> ()
	return self._OnExit:Connect(listener)
end

return ZoneTracker