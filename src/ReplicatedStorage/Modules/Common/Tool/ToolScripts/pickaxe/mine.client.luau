local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = ReplicatedStorage.Assets
local PickaxeAssets = Assets.Tools.Pickaxe
local Sound = require(ReplicatedStorage.Modules.Sound)
local ToolCommon = require(ReplicatedStorage.Modules.Tool.ToolCommon)
local PickaxeConfig = require(ReplicatedStorage.Modules.Tool.ToolConfigs.PickaxeConfig)
local Promise = require(ReplicatedStorage.Packages.Promise)
local Trove = require(ReplicatedStorage.Packages.Trove)
local AnimUtil = require(ReplicatedStorage.Utils.AnimUtil)
local RaycastUtil = require(ReplicatedStorage.Utils.RaycastUtil)
local persistentLoadedWait = require(ReplicatedStorage.Utils.Util.persistentLoadedWait)
local onScriptDestroyed = require(ReplicatedStorage.Utils.onScriptDestroyed)
persistentLoadedWait()

local MAX_DISTANCE = PickaxeConfig.range
local SWING_ANIM = PickaxeAssets.Anims.Swing
local Sounds = PickaxeAssets.Sounds


local player = Players.LocalPlayer
local char = player.Character
local animator = char:FindFirstChildWhichIsA("Animator", true)
if not animator then return end
local equipTrove = Trove.new()
local tool = script.Parent
local config = ToolCommon.getAbilityConfig(tool, "mine")

local tracks = {
	swing = animator:LoadAnimation(SWING_ANIM)
}
local equipSound = Sound.new(Sounds.Equip, {
	TimePosition = .25,
})
local smashSound = Sound.new(Sounds.Smash1)

local function onActivated(tool: Tool): ()
	if not ToolCommon.canUse(tool, "mine") then return end
	ToolCommon.registerUse("mine")

	AnimUtil.playForDuration(tracks.swing, config.useCooldown)
	
	-- Check for a hit
	local hit = RaycastUtil.getScreenCenterHitFromFocus({
		Distance = MAX_DISTANCE,
		RaycastParams = RaycastUtil.raycastParams({
			FilterType = Enum.RaycastFilterType.Include,
			FilterDescendantsInstances = { workspace.Resources },
		})
	})
	if not hit then return end
	-- register hit
	ToolCommon.registerHit("mine", hit)
	smashSound:Play()
end

local function onEquipped(): ()
	equipSound:Play()
	equipTrove:Add(ToolCommon.bindActivated(tool, onActivated))
end

ToolCommon.bindEquip(tool, onEquipped, equipTrove)
onScriptDestroyed(script, function()
	equipTrove:Destroy()
end)