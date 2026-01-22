local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SaveDefault = require(script.Parent.Parent.Default.SaveDefault)
local Table = require(ReplicatedStorage.Packages.Table)


local _Data = {
	__version = 1,

	Cash = 0,
	Scrap = 0,
	Bounty = 0,

	Storage = {},
}

local Data = Table.reconcile(_Data, SaveDefault)
export type Data = typeof(Data)
return Data