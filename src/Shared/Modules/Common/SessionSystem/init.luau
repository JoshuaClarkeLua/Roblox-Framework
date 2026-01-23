local SessionSystem = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SessionClient = require(ReplicatedStorage.Modules.Common.SessionSystem.SessionClient)
local SessionServer = if RunService:IsServer() then require(ReplicatedStorage.Modules.Common.SessionSystem.SessionServer) else nil

export type Session = SessionClient.Session

function SessionSystem.initServer(): ()
	if not RunService:IsServer() then
		error("SessionSystem.initServer() is server-only!")
	end
	SessionServer.init()
end

function SessionSystem.initClient(): ()
	if not RunService:IsClient() then
		error("SessionSystem.initClient() is client-only!")
	end
	SessionClient.init()
end

--SHARED------------------------------------------
function SessionSystem.getSession(player: Player): Session
	if RunService:IsServer() then
		return SessionServer.getSession(player)
	end
	return SessionClient.getSession(player)
end

function SessionSystem.getSessionId(player: Player): string
	local session = SessionSystem.getSession(player)
	return session.Save.Id
end

function SessionSystem.isLoaded(player: Player): boolean
	if RunService:IsServer() then
		return SessionServer.isLoaded(player)
	end
	return SessionClient.isLoaded(player)
end

function SessionSystem.waitForSession(player: Player): Session?
	if RunService:IsServer() then
		return SessionServer.waitForSession(player)
	end
	return SessionClient.waitForSession(player)
end

function SessionSystem.getTotalPlaytime(player: Player): number
	if not SessionSystem.isLoaded(player) then
		return 0
	end
	local session = SessionSystem.getSession(player)
	local total = session.Save.Data.TotalPlaytime
	local lastSave = session.Save.Data.SavedSession.LeaveTime
	local now = workspace:GetServerTimeNow()
	local elapsed = now - lastSave
	total += elapsed
	return total
end

--SERVER------------------------------------------

function SessionSystem.onLoading(fn: (player: Player, session: Session) -> ()): ()
	if not RunService:IsServer() then
		error("SessionSystem.onLoading() is server-only!")
	end
	SessionServer.onLoading(fn)
end

function SessionSystem.onLoaded(fn: (player: Player, session: Session) -> ()): RBXScriptConnection
	if not RunService:IsServer() then
		error("SessionSystem.onLoaded() is server-only!")
	end
	return SessionServer.onLoaded(fn)
end

function SessionSystem.onSaving(fn: (player: Player, session: Session) -> ()): RBXScriptConnection
	if not RunService:IsServer() then
		error("SessionSystem.onSaving() is server-only!")
	end
	return SessionServer.onSaving(fn)
end

function SessionSystem.onReleasing(fn: (player: Player, session: Session) -> ()): RBXScriptConnection
	if not RunService:IsServer() then
		error("SessionSystem.onReleasing() is server-only!")
	end
	return SessionServer.onReleasing(fn)
end

function SessionSystem.getLoadedPlayers(): { Player }
	if not RunService:IsServer() then
		error("SessionSystem.getLoadedPlayers() is server-only!")
	end
	return SessionServer.getLoadedPlayers()
end

function SessionSystem.save(player: Player): ()
	if not RunService:IsServer() then
		error("SessionSystem.save() is server-only!")
	end
	return SessionServer.save(player)
end

--CLIENT------------------------------------------
function SessionSystem.onSessionReceived(fn: (player: Player, session: Session) -> ()): RBXScriptConnection
	if not RunService:IsClient() then
		error("SessionSystem.onSessionReceived() is client-only!")
	end
	return SessionClient.onSessionReceived(fn)
end

return SessionSystem