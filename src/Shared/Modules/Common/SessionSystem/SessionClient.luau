--!strict
--[[ Author: @JCLDEV (Roblox) - Discord: jcl. ]]
--
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assert = require(ReplicatedStorage.Modules.Utils.Assert)
local Replica = require(ReplicatedStorage.Packages.Replica)
local Signal = require(ReplicatedStorage.Packages.Signal)
local SaveReplica = require(script.Parent.Session.Save.SaveReplica)
local TempReplica = require(script.Parent.Session.Temp.TempReplica)

local SAVE_DATA: { [Player]: SaveReplica.Replica } = {}
local TEMP_DATA: { [Player]: TempReplica.Replica } = {}
local sessions: { [Player]: Session } = {}
local OnSessionReceived = Signal.new() :: Signal.Signal<Player, Session>

local SessionClient = {}

local function newSession(player: Player, save: SaveReplica.Replica, temp: TempReplica.Replica): Session
	return {
		Owner = player,
		Save = save,
		Temp = temp,
		IsActive = function(self: Session): boolean
			return self.Save:IsActive() == true and self.Temp:IsActive() == true
		end,
	}
end
export type Session = typeof(newSession(...))

local function createSession(player: Player): ()
	local save = SAVE_DATA[player]
	local temp = TEMP_DATA[player]
	if not save or not temp then
		return
	end
	local session = newSession(player, save, temp)
	sessions[player] = session
	save:OnDestroy(function()
		sessions[player] = nil
	end)
	temp:OnDestroy(function()
		sessions[player] = nil
	end)
	if Replica.InitialDataReceived then
		OnSessionReceived:Fire(player, session)
	end
end

local function onNewSaveReplica(replica: SaveReplica.Replica): ()
	local player = Players:GetPlayerByUserId(replica.Tags.UserId)
	if not player or not replica:IsActive() then
		return
	end
	SAVE_DATA[player] = replica
	replica:OnDestroy(function()
		SAVE_DATA[player] = nil
	end)
	createSession(player)
end

local function onNewTempReplica(replica: TempReplica.Replica): ()
	local player = Players:GetPlayerByUserId(replica.Tags.UserId)
	if not player or not replica:IsActive() then
		return
	end
	TEMP_DATA[player] = replica
	replica:OnDestroy(function()
		TEMP_DATA[player] = nil
	end)
	createSession(player)
end

function SessionClient.init()
	Replica:OnNewReplicaWithToken("SAVE_DATA", onNewSaveReplica)
	Replica:OnNewReplicaWithToken("TEMP_DATA", onNewTempReplica)
	
	-- Setup data received listener
	Replica:OnInitialDataReceived(function()
		for player, session in pairs(sessions) do
			OnSessionReceived:Fire(player, session)
		end
	end)
	
	-- Request initial data
	Replica:RequestData()
end

function SessionClient.getSession(player: Player): Session
	Assert.param(player, "Player")
	if not SessionClient.isLoaded(player) then
		error("Tried getting session for player that is not loaded")
	end
	return sessions[player]
end

function SessionClient.isLoaded(player: Player): boolean
	Assert.param(player, "Player")
	return sessions[player] ~= nil
end

function SessionClient.waitForSession(player: Player): Session?
	Assert.param(player, "Player")
	local session
	if SessionClient.isLoaded(player) then
		session = SessionClient.getSession(player)
	else
		local thread = coroutine.running()
		local conn = OnSessionReceived:Connect(function(p, sessionw)
			if p == player then
				coroutine.resume(thread, session)
			end
		end)
		local leaveConn = Players.PlayerRemoving:Connect(function(p: Player)
			if p == player then
				coroutine.resume(thread)
			end
		end)
		if not session then
			session = coroutine.yield()
		end
		conn:Disconnect()
		leaveConn:Disconnect()
	end
	return session
end

function SessionClient.onSessionReceived(fn: (player: Player, session: Session) -> ()): RBXScriptConnection
	if Replica.InitialDataReceived then
		for player, session in pairs(sessions) do
			task.spawn(fn, player, session)
		end
	end
	return OnSessionReceived:Connect(fn) :: any
end

return SessionClient
