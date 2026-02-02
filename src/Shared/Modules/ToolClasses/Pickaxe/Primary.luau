--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ToolFramework = require(ReplicatedStorage.Modules.Common.ToolFramework)
local Trove = require(ReplicatedStorage.Packages.Trove)

local Assets = ReplicatedStorage.Assets
local PickaxeAssets = Assets.Tools.Pickaxe

local SWING_ANIM = PickaxeAssets.Animations.Swing

return ToolFramework.defineBindClient({
	config = ToolFramework.defineBindConfig({
		UseMaxHits = 1,
		UseCooldown = 1,
		UseDuration = 2,
		Range = 10,
	}),

	bind = function(tool: ToolFramework.CustomTool, id: string)
		local trove = Trove.new()
		local swingTrack = trove:Add(tool.Animator:LoadAnimation(SWING_ANIM))

		local function onUse(): ()
			swingTrack:Play()

			
		end

		tool.Activated:Connect(function()
			if tool:HasCooldown(id) then return end
			tool:DoCooldown(id)
			tool:RegisterUse(id)
			onUse()
		end)

		return function()
			trove:Destroy()
		end
	end,
})
