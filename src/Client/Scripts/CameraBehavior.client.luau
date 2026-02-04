--!nocheck
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Player = Players.LocalPlayer

local ThirdPersonCamera = require(ReplicatedStorage.Modules.Common.ThirdPersonCamera)

local function CharacterAdded(Character : Model)
	local Camera = ThirdPersonCamera.new(Character) -- Enable third person camera

	Character:WaitForChild("Humanoid").Died:Once(function()
		Camera:Destroy() -- Upon death, destroy the third person camera, thus resetting to the normal one
	end)
end

Player.CharacterAdded:Connect(CharacterAdded)

if Player.Character then
	CharacterAdded(Player.Character)
end