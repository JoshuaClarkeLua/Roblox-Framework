local Tool = {}
Tool.__index = Tool

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Imports
local ToolAbility = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolAbility)
local ToolBind = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolBind)
local ToolCommon = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolCommon)
local ToolNetwork = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolNetwork)
local Assert = require(ReplicatedStorage.Modules.Utils.Assert)
local Trove = require(ReplicatedStorage.Packages.Trove)

-- Types
export type AbilityConfig = {
	[any]: any,
	UseMaxHits: number?,
	UseCooldown: number?,
	UseDuration: number?,
	Range: number?,
}
export type AbilityClient = {
	config: AbilityConfig,
	bind: (tool: CustomTool, abilityId: string) -> (() -> ())?,
}
export type AbilityServerCallbacks = {
	use: ((tool: CustomTool, abilityId: string, trove: any, ...any) -> ())?,
	hit: ((tool: CustomTool, abilityId: string, trove: any, hitData: any, ...any) -> ())?,
	cancel: ((tool: CustomTool, abilityId: string, trove: any) -> ())?,
}
export type AbilityServer = AbilityServerCallbacks & {
	onBind: ((tool: CustomTool, abilityId: string, bindTrove: Trove.Trove) -> AbilityServerCallbacks?)?,
}

-- Variables
local tools = {}


function Tool.new(tool: Tool)
	Assert.param(tool, "Tool")
	local self = setmetatable({}, Tool)
	local player = ToolCommon.getToolPlayer(tool)
	if not player then
		error("Failed to create Tool: 'Player' could not be resolved. Parent the tool to a Player's Backpack or Character.")
	end
	local backpack =  player and player:FindFirstChildWhichIsA("Backpack")
	if not backpack then
		error("Failed to create Tool: Player.Backpack is nil!")
	end
	local character = player and player.Character
	local animator = character and character:FindFirstChildWhichIsA("Animator", true) :: Animator
	if not animator then
		error("Failed to create Tool: 'Animator' could not be resolved.")
	end
	local humanoid = animator.Parent :: Humanoid

	self.Trove = Trove.new()
	self.Tool = tool
	self.Player = player
	self.Character = character
	self.Humanoid = humanoid
	self.Animator = animator
	self.Backpack = backpack
	self.Activated = tool.Activated
	self.BoundAbilities = {} :: { [string]: { Config: AbilityConfig, BindTrove: Trove.Trove } }

	self.Trove:Connect(tool.AncestryChanged, function()
		local parent = self.Tool.Parent
		local character = self.Character
		local backpack = self.Backpack
		if not character or not backpack or (parent ~= self.Character and parent ~= backpack) then
			self:Destroy()
			warn("Tool object was destroyed because Player could not be resolved.")
		end
	end)

	tools[tool] = self
	self.Trove:Add(function()
		tools[tool] = nil
	end)
	return self
end
export type CustomTool = typeof(Tool.new(...))

function Tool.fromInstance(instance: Instance?): CustomTool?
	if not instance then return end
	return tools[instance]
end

function Tool.Destroy(self: CustomTool): ()
	self.Trove:Destroy()
	for _, ability in pairs(self.BoundAbilities) do
		ability.BindTrove:Destroy()
	end
end

function Tool.IsEquipped(self: CustomTool): boolean
	if RunService:IsClient() then
		return ToolCommon.isEquippedByPlayer(self.Tool, Players.LocalPlayer)
	end
	return ToolCommon.isEquipped(self.Tool)
end

--ABILITIES------------------------------------------
function Tool.BindServer(self: CustomTool, abilityId: string, config: AbilityConfig, bindServer: AbilityServer)
	if not RunService:IsServer() then
		error("bindToolAbilityServer() is server only")
	end
	
	self:RemoveAbility(abilityId)

	local bindTrove = Trove.new()
	local abilityTrove = bindTrove:Add(Trove.new())
	local callbacks
	if bindServer.onBind then
		callbacks = bindServer.onBind(self, abilityId, bindTrove)
		if callbacks then
			for key, value in pairs(bindServer) do
				if key == "onBind" then continue end
				if callbacks[key] == nil then
					callbacks[key] = value
				end
			end
		end
	end
	local abilityCallback = callbacks or bindServer

	local function onUse(clientPlayer: Player, _, abilityId: string, ...: any): ()
		local callback = abilityCallback.use
		if callback then
			callback(self, abilityId, abilityTrove, ...)
		end
	end

	local function onHit(clientPlayer: Player, _, abilityId: string, hitData: any, ...: any): ()
		local callback = abilityCallback.hit
		if callback then
			callback(self, abilityId, abilityTrove, hitData, ...)
		end
	end

	local function onCancel(_, _, abilityId: string): ()
		local callback = abilityCallback.cancel
		if callback then
			callback(self, abilityId, abilityTrove)
		end
	end

	bindTrove:Add(ToolBind.bindUse(onUse, self.Tool))
	bindTrove:Add(ToolBind.bindHit(onHit, self.Tool))
	bindTrove:Add(ToolBind.bindCancel(onCancel, self.Tool))

	self.BoundAbilities[abilityId] = {
		Config = config,
		BindTrove = bindTrove,
	}
	bindTrove:Add(function()
		self.BoundAbilities[abilityId] = nil
	end)

	-- Return cleanup function
	return function()
		bindTrove:Destroy()
	end
end

function Tool.BindClient(self: CustomTool, abilityId: string, config: AbilityConfig, bind: AbilityClient)
	if not RunService:IsClient() then
		error("bindToolAbilityClient() is client only")
	end
	if bind.bind == nil or typeof(bind.bind) ~= "function" then
		error(`Invalid AbilityClient.bind: 'function' expected, got '{typeof(bind.bind)}'`)
	end
	
	self:RemoveAbility(abilityId)

	local parent = self.Tool.Parent
	local player
	if parent then
		if parent:IsA("Backpack") then
			player = parent.Parent
		elseif parent:IsA("Model") then
			player = Players:GetPlayerFromCharacter(parent)
		end
	end
	if not player then
		error("Player not found")
	end

	local bindTrove = Trove.new()
	local unbound = false
	local cleanup
	task.spawn(function()
		cleanup = bind.bind(self, abilityId)
		if unbound == true then
			cleanup()
		end
	end)
	
	self.BoundAbilities[abilityId] = {
		Config = config,
		BindTrove = bindTrove,
	}
	bindTrove:Add(function()
		if unbound then return end
		unbound = true
		self.BoundAbilities[abilityId] = nil
		if cleanup then
			cleanup()
		end
	end)

	return function()
		bindTrove:Destroy()
	end
end

function Tool.RemoveAbility(self: CustomTool, abilityId): ()
	local ability = self.BoundAbilities[abilityId]
	if not ability then return end
	ability.BindTrove:Destroy()
end

function Tool.GetBoundAbilities(self: CustomTool): { string }
	local list = {}
	for abilityId in pairs(self.BoundAbilities) do
		table.insert(list, abilityId)
	end
	return list
end

function Tool.GetActiveAbilities(self: CustomTool): { string }
	local list = {}
	for abilityId in pairs(self.BoundAbilities) do
		if self:IsUsing(abilityId) then
			table.insert(list, abilityId)
		end
	end
	return list
end

function Tool.GetAbilityConfig(self: CustomTool, abilityId: string): AbilityConfig
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	local ability = self.BoundAbilities[abilityId]
	if not ability then
		error(`Ability '{abilityId}' does not exist`)
	end
	return ability.Config
end

function Tool.HasAbility(self: CustomTool, abilityId: string): ()
	return self.BoundAbilities[abilityId] ~= nil
end

function Tool.IsUsing(self: CustomTool, abilityId: string): boolean
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	local lastUse = self:GetLastUseTime(abilityId)
	local lastCancel = self:GetLastCancelTime(abilityId)
	if not lastUse or lastCancel > lastUse then
		return false
	end
	local now = workspace:GetServerTimeNow()
	local useDuration = self:GetUseDuration(abilityId)
	return now - lastUse < useDuration
end

function Tool.GetCooldown(self: CustomTool, abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	local lastCooldown = ToolAbility.getAbilityAttribute(self.Tool, abilityId, ToolAbility.Attributes.LastCooldown)
	if not lastCooldown then
		return 0
	end
	local now = workspace:GetServerTimeNow()
	local useCooldown = self:GetUseCooldown(abilityId)
	return useCooldown - now + lastCooldown
end

function Tool.HasCooldown(self: CustomTool, abilityId: string): boolean
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetCooldown(abilityId) > 0
end

function Tool.GetUseDuration(self: CustomTool, abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetAbilityConfig(abilityId).UseDuration or math.huge
end

function Tool.GetUseCooldown(self: CustomTool, abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetAbilityConfig(abilityId).UseCooldown or math.huge
end

function Tool.GetUseMaxHits(self: CustomTool, abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetAbilityConfig(abilityId).UseMaxHits or math.huge
end

function Tool.GetRange(self: CustomTool, abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetAbilityConfig(abilityId).Range or math.huge
end

function Tool.GetUseHits(self: CustomTool, abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return ToolAbility.getAbilityAttribute(self.Tool, abilityId, ToolAbility.Attributes.UseHits) or 0
end

function Tool.GetLastUseTime(self: CustomTool, abilityId: string): number?
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return ToolAbility.getAbilityAttribute(self.Tool, abilityId, ToolAbility.Attributes.LastUse)
end

function Tool.GetLastCancelTime(self: CustomTool, abilityId: string): number?
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return ToolAbility.getAbilityAttribute(self.Tool, abilityId, ToolAbility.Attributes.UseCancelled) or -math.huge
end

function Tool.CanHit(self: CustomTool, abilityId: string): boolean
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	local lastUse = self:GetLastUseTime(abilityId)
	if not lastUse then
		return false
	end
	local useDuration = self:GetUseDuration(abilityId)
	local useMaxHits = self:GetUseMaxHits(abilityId)
	local useHits = self:GetUseHits(abilityId)
	local now = workspace:GetServerTimeNow()
	return now - lastUse < useDuration and useHits < useMaxHits
end

function Tool.RegisterUse(self: CustomTool, abilityId: string): ()
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	if not self:IsEquipped() then
		error("Tool must be equipped when calling RegisterUse()")
	end
	local t = workspace:GetServerTimeNow()
	ToolAbility.setAbilityAttribute(self.Tool, abilityId, ToolAbility.Attributes.LastUse, t)
	ToolAbility.setAbilityAttribute(self.Tool, abilityId, ToolAbility.Attributes.UseHits, 0)
	if RunService:IsClient() then
		ToolNetwork.fireUse(self.Player, self.Tool, abilityId)
	end
	return true
end

function Tool.RegisterHit(self: CustomTool, abilityId: string, hit: BasePart | RaycastResult): ()
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	if not self:IsEquipped() then
		error("Tool must be equipped when calling RegisterHit()")
	end
	if RunService:IsClient() then
		local hitData
		if typeof(hit) == "Instance" then
			hitData = {
				Instance = hit,
			}
		elseif typeof(hit) == "RaycastResult" then
			hitData = {
				Instance = hit.Instance,
				Normal = hit.Normal,
				Material = hit.Material,
				Position = hit.Position,
			}
		end
		ToolNetwork.fireHit(self.Player, self.Tool, abilityId, hitData)
	end
	local oldHits = self:GetUseHits(abilityId)
	ToolAbility.setAbilityAttribute(self.Tool, abilityId, ToolAbility.Attributes.UseHits, oldHits + 1)
end

function Tool.CancelUse(self: CustomTool, abilityId: string, player: Player?): ()
	if not RunService:IsClient() then
		Assert.param(player, "Player")
	end
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	local now = workspace:GetServerTimeNow()
	ToolAbility.setAbilityAttribute(self.Tool, abilityId, ToolAbility.Attributes.UseCancelled, now)
	ToolNetwork.fireCancel(player or self.Player, self.Tool, abilityId)
end

function Tool.DoCooldown(self: CustomTool, abilityId: string): ()
	ToolAbility.setAbilityAttribute(self.Tool, abilityId, ToolAbility.Attributes.LastCooldown, workspace:GetServerTimeNow())
end

function Tool.SetAttribute(self: CustomTool, key: string, value: any): ()
	self.Tool:SetAttribute(key, value)
end

function Tool.GetAttribute(self: CustomTool, key: string): any
	return self.Tool:GetAttribute(key)
end

return Tool