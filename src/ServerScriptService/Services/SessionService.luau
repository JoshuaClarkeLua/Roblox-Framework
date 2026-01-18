--!strict
--[[
	Author: @JCLDEV (Roblox) - Discord: jcl.

	Replica: https://joshuaclarkelua.github.io/Replica/
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local DataStoreConfig = require(ServerScriptService.Modules.PlayerData.DataStoreConfig)
local Service = require(ReplicatedStorage.Modules.Framework.Service)
local PolicyDefaults = require(ReplicatedStorage.Modules.Configs.Core.Policy.PolicyDefaults)
local ProfileStore = require(ReplicatedStorage.Packages.ProfileStore)
local Promise = require(ReplicatedStorage.Packages.Promise)
local Replica = require(ReplicatedStorage.Packages.Replica)
local SessionReplica = require(ReplicatedStorage.Modules.Configs.PlayerData.SessionReplica)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Table = require(ReplicatedStorage.Packages.Table)
local paramAssert = require(ReplicatedStorage.Utils.Util.paramAssert)

type PlayerData = DataStoreConfig.Data
type Profile = ProfileStore.Profile<PlayerData>
type ProfileStore = ProfileStore.ProfileStore<PlayerData>
export type ProfileList = { [Player]: Profile }
type Promise = typeof(Promise.new(...))
export type DataReplica = DataStoreConfig.DataReplica

local SAVE_DATA_TOKEN = Replica:RegisterToken("SAVE_DATA")
local TEMP_DATA_TOKEN = Replica:RegisterToken("TEMP_DATA")
local PROFILE_STORE: ProfileStore
local DATA_TEMPLATE = RunService:IsStudio() and DataStoreConfig.DATA_TEMPLATE.DEBUG or DataStoreConfig.DATA_TEMPLATE.DEFAULT

local sessions = {} :: { [Player]: Session }
local _loadTasks: { (player: Player, session: Session) -> () } = {}
local onLoaded: Signal.Signal<Player, Session> = Signal.new()
local onSaving: Signal.Signal<Player, Session> = Signal.new()
local onReleasing: Signal.Signal<Player, Session> = Signal.new()

local service = {}

local function newTempReplica(player: Player, profile: Profile): SessionReplica.Replica
	local tempData = {
		LastSession = profile.Data.SavedSession,
	}
	local tempTags = {
		UserId = player.UserId,
	}
	return Replica:NewReplica({
		Token = TEMP_DATA_TOKEN,
		Tags = Table.reconcile(tempTags, SessionReplica.Tags),
		Data = Table.reconcile(tempData, SessionReplica.Data),
		Filter = "Include",
	})
end

local function newSaveReplica(player: Player, profile: Profile): DataReplica
	local replica = Replica:NewReplica({
		Token = SAVE_DATA_TOKEN,
		Tags = {
			UserId = player.UserId,
			SessionCount = profile.RobloxMetaData.SessionCount,
			IsNew = profile.RobloxMetaData.SessionCount == 1,
		},
		Data = profile.Data,
		Filter = "Include",
	})
	local savedSession = {
		Id = replica.Id,
		JoinTime = workspace:GetServerTimeNow(),
		LeaveTime = workspace:GetServerTimeNow(),
	}
	replica:SetValue("SavedSession", savedSession)
	return replica
end

local function newSession(player: Player, profile: Profile)
	return {
		Profile = profile,
		Temp = newTempReplica(player, profile),
		Save = newSaveReplica(player, profile),
		IsActive = function(self: Session): boolean
			return self.Profile:IsActive()
		end,
	}
end
export type Session = typeof(newSession(...))

local function loadPoliciesAsync(player: Player): ()
	for policy, value in pairs(PolicyDefaults) do
		if typeof(value) == "table" then
			value = HttpService:JSONEncode(value)
		end
		player:SetAttribute(policy, value)
	end
	
	local success, info
	repeat
		if player.Parent ~= Players then
			return
		end
		success, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if not success then
			task.wait(3)
		end
	until success
	
	for policy, value in pairs(info) do
		if typeof(value) == "table" then
			value = HttpService:JSONEncode(value)
		end
		player:SetAttribute(policy, value)
	end
end

local function getProfileLoadParams(player: Player)
	return {
		Steal = false,
		Cancel = function(): boolean
			return not player:IsDescendantOf(Players)
		end,
	}
end

local function getUserId(player: Player): number
	return player.UserId
end

local function getProfileKey(player: Player): string
	return tostring(getUserId(player))
end

local function reconcileTypes(src, template): ()
	for k, v in template do
		local t = type(v)
		local sv = src[k]
		local tsv = type(sv)
		if tsv == "nil" then
			error(`Invalid type: Expected '{t}', got 'nil'. Did you forget to run profile:Reconcile()?`)
		end
		if t == "table" then
			if tsv ~= "table" then
				error(`Reconcile failed: Attempted data overwrite for key '{k}'`)
			end
			reconcileTypes(sv, v)
		elseif tsv ~= t then
			src[k] = v
		end
	end
end

local function loadProfile(store: ProfileStore, key: string, player: Player): Profile?
	local params = getProfileLoadParams(player)
	if RunService:IsStudio() then
		if not DataStoreConfig.ALLOW_STUDIO_SAVE then
			store = store.Mock
		end
	end
	return store:StartSessionAsync(key, params)
end

local function onSave(player: Player, session: Session, last: boolean): ()
	local lastSave = session.Save.Data.SavedSession.LeaveTime
	local now = workspace:GetServerTimeNow()
	local total = session.Save.Data.TotalPlaytime :: number
	session.Save:SetValue('SavedSession.LeaveTime', now)
	session.Save:SetValue("TotalPlaytime", total + now - lastSave)
	onSaving:Fire(player, session)
	if last == true then
		onReleasing:Fire(player, session)
	end
end

local function unloadSession(player: Player): ()
	if sessions[player] ~= nil then
		sessions[player].Profile:EndSession()
	end
end

local function loadSessionAsync(player: Player, profile: Profile)
	local session = newSession(player, profile)
	sessions[player] = session
	
	-- Increase session count
	if (profile.Data.SessionCount :: number) > 0 then
		profile.Data.SessionCount += 1
	else
		profile.Data.SessionCount = 1
		profile.Data.FirstJoinTime = workspace:GetServerTimeNow()
	end
	profile:Save()
	profile.OnSave:Connect(function()
		onSave(player, session, false)
	end)
	profile.OnLastSave:Connect(function()
		onSave(player, session, true)
	end)
	profile.OnSessionEnd:Connect(function()
		player:Kick("Profile Released")
		Table.lock(profile.Data)
		local session = sessions[player]
		if session then
			sessions[player] = nil
			session.Save:Destroy()
			session.Temp:Destroy()
		end
	end)

	-- Run load tasks (yields)
	local promises = {}
	for _, loadTask in ipairs(_loadTasks) do
		local promise = Promise.try(loadTask, player, session)
		table.insert(promises, promise)
	end
	local success = Promise.all(promises):await()
	if success and player:IsDescendantOf(Players) and profile:IsActive() then
		-- finish loading the session
		onLoaded:Fire(player, session)
		session.Save:AddToFilter(player)
		session.Temp:AddToFilter(player)
	else
		-- unload session by kicking the player
		player:Kick("Failed to load your session. Please rejoin.")
	end
end

local function onPlayerAdded(player: Player): ()
	local profileKey = getProfileKey(player)
	local profile = loadProfile(PROFILE_STORE, profileKey, player)
	if not profile or not profile:IsActive() then
		player:Kick("Failed to load your profile. Please rejoin.")
		return
	end
	-- GDPR Compliance
	profile:AddUserId(player.UserId)
	-- Reconcile data
	profile:Reconcile()
	reconcileTypes(profile.Data, DATA_TEMPLATE)
	-- Check if player left before profile loaded
	if not player:IsDescendantOf(Players) then
		profile:EndSession()
		return
	end

	-- Load player policy info
	task.spawn(loadPoliciesAsync, player)
	-- Create and load the session
	loadSessionAsync(player, profile)
end

local function onPlayerRemoving(player: Player): ()
	unloadSession(player)
end

function service:OnInit(): ()
	PROFILE_STORE = ProfileStore.New(`PlayerData-{tostring(DataStoreConfig.VERSION)}`, DATA_TEMPLATE)
end

function service:OnStart(): ()
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
end

function service:IsLoaded(player: Player): boolean
	paramAssert(player, "Player")
	local session = sessions[player]
	return session ~= nil and session.Profile:IsActive()
end

function service:GetSession(player: Player): Session
	paramAssert(player, "Player")
	if not service:IsLoaded(player) then
		error("Tried getting session for player that is not loaded")
	end
	return sessions[player]
end

function service:GetSessionId(player: Player): string
	paramAssert(player, "Player")
	local session = sessions[player]
	return session.Save.Id
end

function service:OnLoading(fn: (player: Player, session: Session) -> ()): ()
	paramAssert(fn, "function")
	if self.Started then
		error("SessionService.OnLoading cannot be called after SessionService has started")
	end
	table.insert(_loadTasks, fn)
end

function service:OnLoaded(listener: (player: Player, session: Session) -> ()): RBXScriptSignal
	paramAssert(listener, "function")
	for player, session in pairs(sessions) do
		task.spawn(listener, player, session)
	end
	return onLoaded:Connect(listener) :: any
end

function service:OnSaving(listener: (player: Player, session: Session) -> ()): RBXScriptSignal
	paramAssert(listener, "function")
	return onSaving:Connect(listener) :: any
end

function service:OnReleasing(listener: (player: Player, session: Session) -> ()): RBXScriptSignal
	paramAssert(listener, "function")
	return onReleasing:Connect(listener) :: any
end

function service:WaitForLoad(player: Player): Session?
	paramAssert(player, "Player")
	if not player:IsDescendantOf(game) then
		return
	end
	local session = sessions[player]
	if session then
		-- Return if player was loaded but left
		if not session.Profile:IsActive() then
			return
		end
		return session
	end
	local thread = coroutine.running()
	local load = onLoaded:Once(function(_player: Player, session: Session)
		if _player == player then
			coroutine.resume(thread, session)
		end
	end)
	local release = onReleasing:Once(function(_player: Player)
		if _player == player then
			coroutine.resume(thread)
		end
	end)
	local leave = player.AncestryChanged:Connect(function()
		if not player:IsDescendantOf(game) then
			coroutine.resume(thread)
		end
	end)
	local save = coroutine.yield()
	load:Disconnect()
	release:Disconnect()
	leave:Disconnect()
	return save
end

function service:GetLoadedPlayers(): { Player }
	local players = {}
	for player in pairs(sessions) do
		table.insert(players, player)
	end
	return players
end

function service:Save(player: Player): ()
	paramAssert(player, "Player")
	if not service:IsLoaded(player) then
		error("Tried saving player that is not loaded")
	end
	sessions[player].Profile:Save()
end

function service:GetPolicy(player: Player, policy: string): any
	local value = player:GetAttribute(policy)
	return if value ~= nil then value else PolicyDefaults[policy]
end

function service:GetTotalPlaytime(player: Player): number
	if not service:IsLoaded(player) then
		return 0
	end
	local session = service:GetSession(player)
	local total = session.Save.Data.TotalPlaytime
	local lastSave = session.Save.Data.SavedSession.LeaveTime
	local now = workspace:GetServerTimeNow()
	local elapsed = now - lastSave
	total += elapsed
	return total
end

return Service:new("SessionService", service)
