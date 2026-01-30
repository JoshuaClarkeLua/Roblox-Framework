local Tool = {}
Tool.__index = Tool

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Assert = require(ReplicatedStorage.Modules.Utils.Assert)
local ToolCommon = require(script.Parent.ToolCommon)
local Trove = require(ReplicatedStorage.Packages.Trove)

local tools = {}

function Tool.new(tool: Tool)
	Assert.param(tool, "Tool")
	local self = setmetatable({}, Tool)
	local player = ToolCommon.getToolPlayer(tool)
	if not player then
		error("Failed to create Tool object because Player could not be resolved. Parent the tool to a Player's Backpack or Character.")
	end

	self.Trove = Trove.new()
	self.Tool = tool
	self.BoundAbilities = {} :: { [string]: { Config: ToolCommon.AbilityConfig, BindTrove: Trove.Trove } }

	self.Trove:Connect(tool.AncestryChanged, function()
		if not ToolCommon.getToolPlayer(tool) then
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

function Tool.fromInstance(instance: Instance)
	return tools[instance]
end

function Tool:Destroy(): ()
	self.Trove:Destroy()
	for _, ability in pairs(self.BoundAbilities) do
		ability.BindTrove:Destroy()
	end
end

function Tool:IsEquipped(): boolean
	if RunService:IsClient() then
		return ToolCommon.isEquippedByPlayer(self.Tool, Players.LocalPlayer)
	end
	return ToolCommon.isEquipped(self.Tool)
end

function Tool:GetOwner(): Player
	local owner = ToolCommon.getToolPlayer(self.Tool)
	if not owner then
		error("Tool does not have a valid owner Player.")
	end
	return owner
end


function Tool:GetLastActivatedTime(): number
	return ToolCommon.getLastActivated(self.Tool)
end

--ABILITIES------------------------------------------
function Tool:SetAbilityServer(abilityId: string, config: ToolCommon.AbilityConfig, abilityServer: ToolCommon.AbilityServer)
	if not RunService:IsServer() then
		error("bindToolAbilityServer() is server only")
	end
	
	self:RemoveAbility(abilityId)

	local bindTrove = Trove.new()
	local abilityTrove = bindTrove:Add(Trove.new())
	local callbacks
	if abilityServer.onBind then
		callbacks = abilityServer.onBind(ToolCommon.getToolContext(self.Tool, abilityId), bindTrove)
		if callbacks then
			for key, value in pairs(abilityServer) do
				if key == "onBind" then continue end
				if callbacks[key] == nil then
					callbacks[key] = value
				end
			end
		end
	end
	local abilityCallback = callbacks or abilityServer

	-- Connect to ToolCommon events
	local function onUse(clientPlayer: Player, _, abilityName: string, ...: any): ()
		local callback = abilityCallback[abilityName].use
		if callback then
			callback(ToolCommon.getToolContext(self.Tool, abilityName), abilityTrove, ...)
		end
	end

	local function onHit(clientPlayer: Player, _, abilityName: string, hitData: ToolCommon.HitData, ...: any): ()
		local callback = abilityCallback[abilityName].hit
		if callback then
			callback(ToolCommon.getToolContext(self.Tool, abilityName), abilityTrove, hitData, ...)
		end
	end

	local function onCancel(_, _, abilityName: string): ()
		local callback = abilityCallback[abilityName].cancel
		if callback then
			callback(ToolCommon.getToolContext(self.Tool, abilityName), abilityTrove)
		end
	end

	bindTrove:Add(ToolCommon.bindUse(onUse, self.Tool))
	bindTrove:Add(ToolCommon.bindHit(onHit, self.Tool))
	bindTrove:Add(ToolCommon.bindCancel(onCancel, self.Tool))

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

function Tool:SetAbilityClient(abilityId: string, config: ToolCommon.AbilityConfig, ability: ToolCommon.Ability)
	if not RunService:IsClient() then
		error("bindToolAbilityClient() is client only")
	end
	if ability.bind == nil or typeof(ability.bind) ~= "function" then
		error(`Invalid Ability.bind: 'function' expected, got '{typeof(ability.bind)}'`)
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
		cleanup = ability.bind(ToolCommon.getToolContext(self.Tool, abilityId))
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

function Tool:RemoveAbility(abilityId): ()
	local ability = self.BoundAbilities[abilityId]
	if not ability then return end
	ability.BindTrove:Destroy()
end

function Tool:GetBoundAbilities(): { string }
	local list = {}
	for abilityId in pairs(self.BoundAbilities) do
		table.insert(list, abilityId)
	end
	return list
end

function Tool:GetActiveAbilities(): { string }
	local list = {}
	for abilityId in pairs(self.BoundAbilities) do
		if self:IsUsing(abilityId) then
			table.insert(list, abilityId)
		end
	end
	return list
end

function Tool:GetAbilityConfig(abilityId: string): ToolCommon.AbilityConfig
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	local ability = self.BoundAbilities[abilityId]
	if not ability then
		error(`Ability '{abilityId}' does not exist`)
	end
	return ability.Config
end

function Tool:HasAbility(abilityId: string): ()
	return self.BoundAbilityConfigs[abilityId] ~= nil
end

function Tool:IsUsing(abilityId: string): boolean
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

function Tool:GetCooldown(abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	local lastUse = self:GetLastUseTime(abilityId)
	if not lastUse then
		return 0
	end
	local now = workspace:GetServerTimeNow()
	local useCooldown = self:GetUseCooldown(abilityId)
	return useCooldown - now + lastUse
end

function Tool:HasCooldown(abilityId: string): boolean
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetCooldown(abilityId) > 0
end

function Tool:GetUseDuration(abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetAbilityConfig(abilityId).UseDuration or math.huge
end

function Tool:GetUseCooldown(abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetAbilityConfig(abilityId).UseCooldown or math.huge
end

function Tool:GetUseMaxHits(abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetAbilityConfig(abilityId).UseMaxHits or math.huge
end

function Tool:GetRange(abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return self:GetAbilityConfig(abilityId).Range or math.huge
end

function Tool:GetUseHits(abilityId: string): number
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return ToolCommon.getUseHits(self.Tool, abilityId)
end

function Tool:GetLastUseTime(abilityId: string): number?
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return ToolCommon.getLastUse(self.Tool, abilityId)
end

function Tool:GetLastCancelTime(abilityId: string): number?
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return ToolCommon.getLastCancel(self.Tool, abilityId)
end

function Tool:CanUse(abilityId: string): boolean
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	return not self:HasCooldown(abilityId)
end

function Tool:CanHit(abilityId: string): boolean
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

function Tool:RegisterUse(abilityId: string): ()
	if not RunService:IsClient() then
		error("RegisterUse() is client-only")
	end
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	if not self:IsEquipped() then
		error("Tool must be equipped when calling RegisterUse()")
	end
	local tool = ToolCommon.getPlayerEquippedTool(Players.LocalPlayer)
	if not tool or not self:CanUse(abilityId) then
		return false
	end
	local t = workspace:GetServerTimeNow()
	ToolCommon.setAbilityAttribute(tool, abilityId, ToolCommon.ATTRIBUTES.LAST_USE, t)
	ToolCommon.setAbilityAttribute(tool, abilityId, ToolCommon.ATTRIBUTES.USE_HITS, 0)
	ToolCommon.fireUseRemote(abilityId)
	ToolCommon.Events.OnUse:Fire(Players.LocalPlayer, tool, abilityId)
	return true
end

function Tool:RegisterHit(abilityId: string, hit: BasePart | RaycastResult): ()
	if not RunService:IsClient() then
		error("RegisterHit() is client-only")
	end
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	if not self:IsEquipped() then
		error("Tool must be equipped when calling RegisterHit()")
	end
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
	ToolCommon.fireHitRemote(abilityId, hitData)
	ToolCommon.Events.OnHit:Fire(Players.LocalPlayer, self.Tool, abilityId, hitData)
end

function Tool:CancelUse(abilityId: string, player: Player?): ()
	if not RunService:IsClient() then
		Assert.param(player, "Player")
	end
	if not self:HasAbility(abilityId) then
		error(`Ability '{abilityId}' does not exist`)
	end
	local now = workspace:GetServerTimeNow()
	ToolCommon.setAbilityAttribute(self.Tool, abilityId, ToolCommon.ATTRIBUTES.USE_CANCELED, now)
	if RunService:IsClient() then
		ToolCommon.fireCancelRemote(self.Tool, abilityId)
	end
	ToolCommon.Events.OnCancel:Fire(player or Players.LocalPlayer, self.Tool, abilityId)
end

return Tool