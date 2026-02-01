local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PickaxeAssets = ReplicatedStorage.Assets.Tools.Pickaxe
local Mine = require(ServerScriptService.Modules.ToolAbilities.Pickaxe.Mine)
local ToolFramework = require(ReplicatedStorage.Modules.Common.ToolFramework)
local MineClient = require(ReplicatedStorage.Modules.ToolAbilities.Pickaxe.Mine)

local filter = {
	Tag = "Pickaxe",
}

local function onToolAdded(player: Player, tool: Tool)
	print('pickaxe added')
	-- Load assets
	local character = player.Character
	local humanoid = character and character:WaitForChild("Humanoid")
	local animator = humanoid and humanoid:WaitForChild("Animator")
	local swingTrack = animator:LoadAnimation(PickaxeAssets.Anims.Swing)
	
	if not animator then
		return
	end
	if not ToolFramework.isValid(player, tool, filter) then
		return
	end

	local customTool = ToolFramework.makeTool(tool)
	customTool:SetAbilityServer("mine", MineClient.getConfig(), Mine)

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

		swingTrack:Play()
	end

	ToolFramework.bindEquipped(tool, onEquipped)
	ToolFramework.bindUnequipped(tool, onUnequipped)
	tool.Activated:Connect(onActivated)
end

ToolFramework.onToolAdded(onToolAdded, filter)