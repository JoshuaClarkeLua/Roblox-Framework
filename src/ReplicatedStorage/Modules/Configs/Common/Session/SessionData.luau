local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefaultSessionData = require(ReplicatedStorage.Modules.Configs.Common.Session.DefaultSessionData)
local Table = require(ReplicatedStorage.Packages.Table)

local _Data = {
}

local Data = Table.reconcile(_Data, DefaultSessionData)
export type Data = typeof(Data)
return Data