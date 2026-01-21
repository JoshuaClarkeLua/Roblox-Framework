local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefaultSaveData = require(ReplicatedStorage.Modules.Configs.Common.Datastore.DefaultSaveData)
local Table = require(ReplicatedStorage.Packages.Table)


local _Data = {
	__version = 1,

	Cash = 0,
	Scrap = 0,
	Bounty = 0,

	Storage = {},
}

local Data = Table.reconcile(_Data, DefaultSaveData)
export type Data = typeof(Data)
return Data