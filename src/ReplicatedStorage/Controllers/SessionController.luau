--!strict
--[[ Author: @JCLDEV (Roblox) - Discord: jcl. ]]
--
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RobloxUtil = require(ReplicatedStorage.Utils.RobloxUtil)
local Assert = require(ReplicatedStorage.Utils.Assert)
local Controller = require(ReplicatedStorage.Modules.Common.Framework.Controller)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Interface.Modules.FusionUtil)
local PolicyDefaults = require(ReplicatedStorage.Modules.Configs.Common.Policy.PolicyDefaults)
local Replica = require(ReplicatedStorage.Packages.Replica)
local SaveReplica = require(ReplicatedStorage.Modules.Configs.Common.Datastore.SaveReplica)
local SessionReplica = require(ReplicatedStorage.Modules.Configs.Common.Session.SessionReplica)
local Signal = require(ReplicatedStorage.Packages.Signal)

local SAVE_DATA: { [Player]: SaveReplica.Replica } = {}
local TEMP_DATA: { [Player]: SessionReplica.Replica } = {}
local SESSIONS: { [Player]: Session } = {}
local OnSessionReceived = Signal.new() :: Signal.Signal<Player, Session>

local controller = {}
local state = { scope = Fusion.scoped(Fusion) }
local scope = state.scope
state.policies = scope:Value(table.clone(PolicyDefaults))

local function isStarted(): boolean
	return (controller :: any).Started == true
end

local function newSession(player: Player, save: SaveReplica.Replica, temp: SessionReplica.Replica): Session
	return {
		Owner = player,
		Save = save,
		Temp = temp,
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
	SESSIONS[player] = session
	save:OnDestroy(function()
		SESSIONS[player] = nil
	end)
	temp:OnDestroy(function()
		SESSIONS[player] = nil
	end)
	if isStarted() then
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

local function onNewTempReplica(replica: SessionReplica.Replica): ()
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

function controller:OnInit()
	for policy in pairs(PolicyDefaults) do
		RobloxUtil.observeAttribute(Players.LocalPlayer, policy, function(value)
			local policies = scope.peek(state.policies)
			policies[policy] = if value ~= nil then value else PolicyDefaults[policy]
			state.policies:set(policies)
		end)
	end

	Replica:OnNewReplicaWithToken("SAVE_DATA", onNewSaveReplica)
	Replica:OnNewReplicaWithToken("TEMP_DATA", onNewTempReplica)
end

function controller:OnStart()
	for player, session in pairs(SESSIONS) do
		OnSessionReceived:Fire(player, session)
	end
end

function controller:GetSession(player: Player): Session
	Assert.param(player, "Player")
	if not controller:IsLoaded(player) then
		error("Tried getting session for player that is not loaded")
	end
	return SESSIONS[player]
end

function controller:IsLoaded(player: Player): boolean
	Assert.param(player, "Player")
	return isStarted() and SESSIONS[player] ~= nil
end

function controller:OnSessionReceived(listener: (player: Player, session: Session) -> ()): RBXScriptConnection
	Assert.param(listener, "function")
	if isStarted() then
		for player, session in pairs(SESSIONS) do
			listener(player, session)
		end
	end
	return OnSessionReceived:Connect(listener) :: any
end

function controller:WaitForSession(player: Player): Session?
	Assert.param(player, "Player")
	local session
	if controller:IsLoaded(player) then
		session = controller:GetSession(player)
	else
		local thread = coroutine.running()
		local conn = OnSessionReceived:Connect(function(p, s)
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

function controller:GetPolicy(policy: string, use: Fusion.Use?): any
	local policies = FusionUtil.get(state.policies, use)
	return policies[policy]
end

return Controller:new("SessionController", controller)
