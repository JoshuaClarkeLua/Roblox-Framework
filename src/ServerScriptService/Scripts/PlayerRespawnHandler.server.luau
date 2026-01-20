local Players = game:GetService("Players")

if Players.CharacterAutoLoads == true then
	return
end

local function onPlayerAdded(player: Player): ()
	local respawnThread: thread?

	local function spawnCharacter(): ()
		if player.Parent ~= Players then return end
		respawnThread = nil
		if not player:GetAttribute("PersistentLoaded") then
			return
		end
		
		player:LoadCharacterAsync()
		local char = player.Character
		if not char then return end
		char.Parent = workspace.Characters
	end
	
	local function onCharacterAdded(char: Model): ()
		local humanoid = char:WaitForChild("Humanoid")
		if not humanoid then return end
		
		local function onDied(): ()
			if respawnThread or player.Character ~= char then
				return
			end
			respawnThread = task.delay(3.5, spawnCharacter)
		end
		
		humanoid.Died:Once(onDied)
		char.AncestryChanged:Connect(function()
			if not char.Parent then
				onDied()
			end
		end)
	end

	player.CharacterAdded:Connect(onCharacterAdded)
	-- spawn initial character
	if player:GetAttribute("PersistentLoaded") == true then
		spawnCharacter()
	else
		player:GetAttributeChangedSignal("PersistentLoaded"):Once(spawnCharacter)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end
