local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PickaxeAssets = ReplicatedStorage.Assets.Tools.Pickaxe
local ToolFramework = require(ReplicatedStorage.Modules.Common.ToolFramework)

local filter = {
	Tag = "Pickaxe",
}

local function onToolAdded(player: Player, tool: Tool)
	print('pickaxe added')
	-- Load assets
	local animator = player:WaitForChild("Animator")
	local swingTrack = animator:LoadAnimation(PickaxeAssets.Anims.Swing)
	
	if not ToolFramework.isActive(player, tool, filter) then
		return
	end

	-- state
	local isEquipped = false

	local function onEquipped(): ()
		print('pickaxe equipped')
		isEquipped = true
	end

	local function onUnequipped(): ()
		print('pickaxe unequipped')
		isEquipped = false
	end

	local function onActivated(): ()
		if not isEquipped then
			return
		end

		ToolFramework.registerUse("")
		swingTrack:Play()
	end

	ToolFramework.bindEquip(tool, onEquipped)
	ToolFramework.bindUnequipped(tool, onUnequipped)
	ToolFramework.bindActivated(tool, onActivated)
end

ToolFramework.onToolAdded(onToolAdded, filter)