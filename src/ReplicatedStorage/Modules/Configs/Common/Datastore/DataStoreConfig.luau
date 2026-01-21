local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SaveData = require(ReplicatedStorage.Modules.Configs.Common.Datastore.SaveData)
local SaveDataDebug = require(ReplicatedStorage.Modules.Configs.Common.Datastore.SaveDataDebug)
local DebugConfig = require(ReplicatedStorage.Modules.Configs.Common.DebugConfig)
local Replica = require(ReplicatedStorage.Packages.Replica)

export type Data = SaveData.Data
export type DataReplica = Replica.Replica<{ UserId: number }, Data>

local config = {
	VERSION = 2,

	ALLOW_STUDIO_SAVE = DebugConfig.ALLOW_STUDIO_SAVE,
	DEBUG_ID = 0,
	DEBUG_ALLOWED_IDS = { 70480254 },

	DATA_TEMPLATE = {
		DEFAULT = SaveData,
		DEBUG = SaveDataDebug
	},
}

return config