-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- Imports
local DefaultSettings = require(ReplicatedStorage.Modules.Configs.DefaultSettings)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local Table = require(ReplicatedStorage.Packages.Table)

local scope = Fusion.scoped(Fusion)
local state = {}
state.Scope = scope
--[[ CORE ]]
-- saved
state.OwnedDeveloperProducts = scope:Value({}) :: FusionUtil.Value<{ [number]: number }>
state.OwnedGamepasses = scope:Value({}) :: FusionUtil.Value<{ [number]: boolean }>
state.Settings = scope:Value(Table.deepCopy(DefaultSettings))
state.SessionCount = scope:Value(0)
state.FirstJoinTime = scope:Value(0)
-- session
state.PreferredInput = scope:Value(UserInputService.PreferredInput)
state.MouseLocked = scope:Value(false) :: FusionUtil.Value<boolean>
state.Time = {
	Milli = {
		Unix = scope:Value(tick()),
		Game = scope:Value(time()),
		Server = scope:Value(workspace:GetServerTimeNow()),
	},
	Second = {
		Unix = scope:Value(tick()),
		Game = scope:Value(time()),
		Server = scope:Value(workspace:GetServerTimeNow()),
	},
}


--[[ GAME ]]

return state