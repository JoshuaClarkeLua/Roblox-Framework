local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VignetteHud = require(ReplicatedStorage.Modules.Gui.Components.VignetteHud)
local GuiGroupController = require(ReplicatedStorage.Controllers.Core.GuiGroupController)
local Fusion = require(ReplicatedStorage.Packages.Fusion)

local module = {}
local state = {}
local scope = Fusion.scoped(Fusion)
module.state = state
state.scope = scope
state.lowHealthTransparency = scope:Value(1)

function module.init(): ()
	local player = Players.LocalPlayer

	VignetteHud(scope)({
		Visible = scope:Computed(function(use, scope)
			return GuiGroupController:IsVisible("hud", use)
		end),
		lowHealthTransparency = state.lowHealthTransparency,
	})

	local function getHealthPercent(): number
		local char = player.Character
		local humanoid = char and char:FindFirstChild("Humanoid") :: Humanoid?
		local health = humanoid and (humanoid.Health / humanoid.MaxHealth) or 0
		return health
	end

	local function updateHealth(): ()
		local health = getHealthPercent()
		state.lowHealthTransparency:set(health)
	end

	local function updateCharacter(): ()
		local char = player.Character
		if not char then return end
		local humanoid = char:WaitForChild("Humanoid") :: Humanoid
		if not humanoid or player.Character ~= char then return end

		task.spawn(updateHealth)
		humanoid.HealthChanged:Connect(updateHealth)
	end

	updateCharacter()
	player.CharacterAdded:Connect(updateCharacter)
	player.CharacterRemoving:Connect(updateCharacter)	
end

return module