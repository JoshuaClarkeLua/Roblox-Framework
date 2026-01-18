local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ServerStorage = game:GetService("ServerStorage")

local SessionService = require(ServerScriptService.Services.Core.SessionService)


return function(player: Player): ()
	if not SessionService:IsLoaded(player) then
		return
	end
	local session = SessionService:GetSession(player)
	if session.Save.Data.PromptedFavorite then
		return
	end
	session.Save:SetValue("PromptedFavorite", true)
	ReplicatedStorage.Remotes.Core.PromptFavorite:FireClient(player)
end
