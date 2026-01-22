local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SaveData = require(ReplicatedStorage.Modules.Common.SessionSystem.Session.Save.SaveData)
local Table = require(ReplicatedStorage.Packages.Table)

export type SessionInfo = {
	id: string,
	JoinTime: number,
	LeaveTime: number,
}

local _Data = {
	-- coins = 9999999,
}


local Data = Table.reconcile(_Data, SaveData)
export type Data = typeof(Data)
return Data