if not workspace.StreamingEnabled then
	return
end
workspace.PersistentLoaded:Connect(function(player)
	player:SetAttribute("PersistentLoaded", true)
end)
