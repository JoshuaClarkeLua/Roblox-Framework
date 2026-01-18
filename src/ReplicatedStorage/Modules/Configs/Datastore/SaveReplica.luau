local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SaveData = require(script.Parent.SaveData)
local Replica = require(ReplicatedStorage.Packages.Replica)

local SaveReplica = {
	Tags = {
		UserId = 0, -- Player.UserId
	},
	Data = {} :: SaveData.Data,
}
export type Replica = Replica.Replica<typeof(SaveReplica.Tags), typeof(SaveReplica.Data)>

return SaveReplica