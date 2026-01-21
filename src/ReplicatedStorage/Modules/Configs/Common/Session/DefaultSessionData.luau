local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefaultSaveData = require(ReplicatedStorage.Modules.Configs.Common.Datastore.DefaultSaveData)

local SessionData = {
	LastSession = nil :: DefaultSaveData.SessionInfo?,
}
export type Data = typeof(SessionData)
return SessionData