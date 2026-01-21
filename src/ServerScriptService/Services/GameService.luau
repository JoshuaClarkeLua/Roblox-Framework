local service = {}
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local SessionService = require(ServerScriptService.Services.SessionService)
local Service = require(ReplicatedStorage.Modules.Common.Framework.Service)

local function loadPlayer(player: Player, session: SessionService.Session): ()
	if not SessionService:IsLoaded(player) then
		return
	end
	
end

function service:OnInit()
	SessionService:OnLoaded(loadPlayer)
end

function service:OnStart()
	
end

return Service:new("GameService", service)
