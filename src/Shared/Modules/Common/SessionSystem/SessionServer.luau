--!strict
--[[
	Author: @JCLDEV (Roblox) - Discord: jcl.

	Replica: https://joshuaclarkelua.github.io/Replica/
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DataStoreConfig = require(script.Parent.DataStore.DataStoreConfig)
local TempReplica = require(script.Parent.Session.Temp.TempReplica)
local ProfileStore = require(ReplicatedStorage.Packages.ProfileStore)
local Replica = require(ReplicatedStorage.Packages.Replica)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Table = require(ReplicatedStorage.Packages.Table)
local Assert = require(ReplicatedStorage.Modules.Utils.Assert)

type PlayerData = DataStoreConfig.Data
type Profile = ProfileStore.Profile<PlayerData>
type ProfileStore = ProfileStore.ProfileStore<PlayerData>
export type ProfileList = { [Player]: Profile }
export type DataReplica = DataStoreConfig.DataReplica

local SAVE_DATA_TOKEN = Replica:RegisterToken("SAVE_DATA")
local TEMP_DATA_TOKEN = Replica:RegisterToken("TEMP_DATA")
local PROFILE_STORE: ProfileStore
local DATA_TEMPLATE = RunService:IsStudio() and DataStoreConfig.DATA_TEMPLATE.DEBUG or DataStoreConfig.DATA_TEMPLATE.DEFAULT

local sessions = {} :: { [Player]: Session }
local initialized = false
local started = false
local _loadTasks: { (player: Player, session: Session) -> () } = {}
local onLoaded: Signal.Signal<Player, Session> = Signal.new()
local onSaving: Signal.Signal<Player, Session> = Signal.new()
local onReleasing: Signal.Signal<Player, Session> = Signal.new()

local SessionServer = {}

local function newTempReplica(player: Player, profile: Profile): TempReplica.Replica
	local tempData = {
		LastSession = profile.Data.SavedSession,
	}
	local tempTags = {
		UserId = player.UserId,
	}
	return Replica:NewReplica({
		Token = TEMP_DATA_TOKEN,
		Tags = Table.reconcile(tempTags, TempReplica.Tags),
		Data = Table.reconcile(tempData, TempReplica.Data),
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
		Owner = player,
		Profile = profile,
		Temp = newTempReplica(player, profile),
		Save = newSaveReplica(player, profile),
		IsActive = function(self: Session): boolean
			return self.Profile:IsActive()
		end,
	}
end
export type Session = typeof(newSession(...))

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
	do
		local thread = coroutine.running()
		local _tasks, _tasksFinished = 0, 0
		for _, loadTask in ipairs(_loadTasks) do
			_tasks += 1
			task.defer(function()
				local success = pcall(loadTask, player, session)
				_tasksFinished += 1
				if success then
					if _tasksFinished == _tasks then
						coroutine.resume(thread, true)
					end
				else
					coroutine.resume(thread, false)
				end
			end)
		end
	end
	local success = coroutine.yield()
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

	-- Create and load the session
	loadSessionAsync(player, profile)
end

local function onPlayerRemoving(player: Player): ()
	unloadSession(player)
end

function SessionServer.init(): ()
	if initialized then
		return
	end
	initialized = true
	PROFILE_STORE = ProfileStore.New(`PlayerData-{tostring(DataStoreConfig.VERSION)}`, DATA_TEMPLATE)
	
	-- Delay start to allow initial listeners to be connected
	task.delay(0.1, function()
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(onPlayerAdded, player)
		end
		Players.PlayerAdded:Connect(onPlayerAdded)
		Players.PlayerRemoving:Connect(onPlayerRemoving)

		started = true
	end)
end

function SessionServer.isLoaded(player: Player): boolean
	Assert.param(player, "Player")
	local session = sessions[player]
	return session ~= nil and session.Profile:IsActive()
end

function SessionServer.getSession(player: Player): Session
	Assert.param(player, "Player")
	if not SessionServer.isLoaded(player) then
		error("Tried getting session for player that is not loaded")
	end
	return sessions[player]
end

function SessionServer.onLoading(fn: (player: Player, session: Session) -> ()): ()
	Assert.param(fn, "function")
	if started then
		error("SessionServer.onLoading() cannot be called after SessionServer has started")
	end
	table.insert(_loadTasks, fn)
end

function SessionServer.onLoaded(listener: (player: Player, session: Session) -> ()): RBXScriptConnection
	Assert.param(listener, "function")
	for player, session in pairs(sessions) do
		task.spawn(listener, player, session)
	end
	return onLoaded:Connect(listener) :: any
end

function SessionServer.onSaving(listener: (player: Player, session: Session) -> ()): RBXScriptConnection
	Assert.param(listener, "function")
	return onSaving:Connect(listener) :: any
end

function SessionServer.onReleasing(listener: (player: Player, session: Session) -> ()): RBXScriptConnection
	Assert.param(listener, "function")
	return onReleasing:Connect(listener) :: any
end

function SessionServer.waitForSession(player: Player): Session?
	Assert.param(player, "Player")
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

function SessionServer.getLoadedPlayers(): { Player }
	local players = {}
	for player in pairs(sessions) do
		table.insert(players, player)
	end
	return players
end

function SessionServer.save(player: Player): ()
	Assert.param(player, "Player")
	if not SessionServer.isLoaded(player) then
		error("Tried saving player that is not loaded")
	end
	sessions[player].Profile:Save()
end

return SessionServer
