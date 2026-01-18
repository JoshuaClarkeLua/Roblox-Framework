local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
return function(): ()
	if not workspace.StreamingEnabled or not RunService:IsClient() then
		return
	end
	local player = Players.LocalPlayer
	if player:GetAttribute("PersistentLoaded") == true then
		return
	end
	return player:GetAttributeChangedSignal("PersistentLoaded"):Wait()
end