local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SessionData = require(script.Parent.SessionData)
local Replica = require(ReplicatedStorage.Packages.Replica)

local SessionReplica = {
	Tags = {
		UserId = 0, -- Player.UserId
	},
	Data = SessionData :: SessionData.Data,
}
export type Replica = Replica.Replica<typeof(SessionReplica.Tags), typeof(SessionReplica.Data)>

return SessionReplica