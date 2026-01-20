local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefaultSaveData = require(ReplicatedStorage.Modules.Configs.Datastore.DefaultSaveData)

local SessionData = {
	LastSession = nil :: DefaultSaveData.SessionInfo?,
}
export type Data = typeof(SessionData)
return SessionData