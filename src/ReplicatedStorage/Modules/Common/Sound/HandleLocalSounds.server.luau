local SoundService = game:GetService("SoundService")

script.Parent.PlaySound.OnClientEvent:Connect(function(sound: Sound, clone: boolean?)
	if not sound then return end
	if clone ~= false then
		sound = sound:Clone()
	end
	sound.Parent = SoundService
	if not sound.IsLoaded then
		sound.Loaded:Wait()
	end
	if clone ~= false then
		sound.Ended:Once(function()
			sound:Destroy()
		end)
	end
	sound:Play()
end)
