local service = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Service = require(ReplicatedStorage.Modules.Common.Framework.Service)
local SessionSystem = require(ReplicatedStorage.Modules.Common.SessionSystem)

local function loadPlayer(player: Player, session: SessionSystem.Session): ()
	if not SessionSystem.isLoaded(player) then
		return
	end
	
end

function service:OnInit()
	SessionSystem.onLoaded(loadPlayer)
end

function service:OnStart()
	
end

return Service:new("GameService", service)
