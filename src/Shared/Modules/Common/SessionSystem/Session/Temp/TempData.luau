local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SessionDefault = require(script.Parent.Parent.Default.SessionDefault)
local Table = require(ReplicatedStorage.Packages.Table)

local _Data = {
}

local Data = Table.reconcile(_Data, SessionDefault)
export type Data = typeof(Data)
return Data