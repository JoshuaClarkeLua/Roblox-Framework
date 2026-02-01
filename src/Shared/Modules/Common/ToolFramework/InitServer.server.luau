local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ToolFramework = require(ReplicatedStorage.Modules.Common.ToolFramework)
local Tool = require(ReplicatedStorage.Modules.Common.ToolFramework.Tool)
local ToolAbility = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolAbility)
local ToolCommon = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolCommon)
local ToolNetwork = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolNetwork)
local toolUseThreads = {} :: { [Tool]: {
	player: Player,
	abilities: { [string]: thread },
} }
type HitData = ToolNetwork.HitData

local toolUseMeta = {
	__index = {
		Remove = function(self, abilityId: string)
			local thread = self.abilities[abilityId]
			if not thread then
				return
			end
			if coroutine.status(thread) == "suspended" then
				coroutine.close(thread)
			end
			self.abilities[abilityId] = nil
			local customTool = Tool.fromInstance(self.tool)
			if customTool then
				customTool:CancelUse(abilityId, self.player)
			end
		end,
		Cancel = function(self, abilityId: string)
			self:Remove(abilityId)
			if next(self.abilities) == nil then
				self:Destroy()
			end
		end,
		Destroy = function(self)
			self.destroyConn:Disconnect()
			for abilityId in pairs(self.abilities) do
				self:Remove(abilityId)
			end
			toolUseThreads[self.tool] = nil
		end,
	},
}

local function hasThread(player: Player, tool: Tool, ability: string): boolean
	if not toolUseThreads[tool] then
		return false
	end
	return toolUseThreads[tool].player == player and toolUseThreads[tool].abilities[ability] ~= nil
end

local function getToolUse(player: Player, tool: Tool)
	local toolUse = toolUseThreads[tool]
	if not toolUse or toolUse.player ~= player then
		return nil
	end
	return toolUse
end

local function onCancel(player: Player, tool: Tool, abilityId: string)
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then
		error("Invalid parameter #2: 'Tool' expected, got " .. typeof(tool))
	end
	if typeof(abilityId) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(abilityId))
	end
	local customTool = Tool.fromInstance(tool)
	if
		customTool:HasAbility(abilityId)
		and customTool:IsUsing(abilityId) or hasThread(player, tool, abilityId)
	then
		local toolUse = toolUseThreads[tool]
		if toolUse then
			toolUse:Cancel(abilityId)
		else
			customTool:CancelUse(abilityId, player)
		end
	end
end

local function createUseThread(player: Player, tool: Tool, abilityId: string): ()
	local customTool = Tool.fromInstance(tool)
	local duration = customTool:GetUseDuration(abilityId)
	local thread = task.delay(duration, onCancel, player, tool, abilityId)
	if not toolUseThreads[tool] then
		local toolUse
		toolUse = {
			player = player,
			tool = tool,
			abilities = {},
			destroyConn = tool.AncestryChanged:Connect(function()
				if not tool.Parent then
					toolUse:Destroy()
				end
			end),
		}
		setmetatable(toolUse, toolUseMeta)
		toolUseThreads[tool] = toolUse
	end
	toolUseThreads[tool].abilities[abilityId] = thread
end

local function validateHitDistance(
	fromPos: Vector3,
	fromSize: Vector3,
	hitCF: CFrame,
	hitSize: Vector3,
	range: number,
	distanceBuffer: number
): boolean
	local relPos = hitCF:PointToObjectSpace(fromPos)
	local xzMax = math.max(fromSize.X, fromSize.Z)
	local max = hitSize / 2 + Vector3.new(xzMax, fromSize.Y * 2, xzMax) + Vector3.one * (range + distanceBuffer)
	if math.abs(relPos.X) > max.X or math.abs(relPos.Y) > max.Y or math.abs(relPos.Z) > max.Z then
		return false
	end
	return true
end

local function _validateToolHit(player: Player, tool: Tool, abilityId: string, hitData: HitData): boolean?
	local char = player.Character
	local humanoid = char.Humanoid :: Humanoid
	local distanceBuffer = char.Humanoid.WalkSpeed * 0.15
	local inst = hitData.Instance
	local cf = inst.CFrame
	local size = inst.Size

	-- Validate instance range
	local customTool = Tool.fromInstance(tool)
	local config = customTool:GetAbilityConfig(abilityId)
	local range = config.maxRange or 1024
	if range then
		local root = humanoid.RootPart
		local rootPos = root.Position
		local rootSize = root.Size
		if not validateHitDistance(rootPos, rootSize, cf, size, range, distanceBuffer) then
			return
		end
	end

	-- Validate hit position
	if hitData.Position then
		if not validateHitDistance(hitData.Position, Vector3.zero, cf, size, 1, 0) then
			return
		end
	end

	return true
end

local function validateToolHit(player: Player, tool: Tool, ability: string, hitData: HitData): boolean
	return _validateToolHit(player, tool, ability, hitData) == true
end


ToolFramework.initServer()

ToolNetwork._listenForUseRemote(function(player: Player, abilityId: string)
	if typeof(abilityId) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(abilityId))
	end
	local tool = ToolCommon.getPlayerEquippedTool(player)
	local customTool = Tool.fromInstance(tool)
	if customTool and customTool:CanUse(abilityId) then
		local toolUse = getToolUse(player, tool)
		if toolUse then
			toolUse:Remove(abilityId)
		end
		ToolAbility.setAbilityAttribute(tool, abilityId, ToolAbility.Attributes.LastUse, workspace:GetServerTimeNow())
		ToolAbility.setAbilityAttribute(tool, abilityId, ToolAbility.Attributes.UseHits, 0)

		if customTool:GetUseDuration(abilityId) ~= math.huge then
			createUseThread(player, tool, abilityId)
		end

		ToolNetwork.fireUse(player, tool, abilityId)
	end
end)
ToolNetwork._listenForHitRemote(function(player: Player, abilityId: string, hitData: HitData)
	if typeof(abilityId) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(abilityId))
	end
	if typeof(hitData) ~= "table" then
		error("Invalid parameter #2: 'table' expected, got " .. typeof(hitData))
	end
	-- return if the hit Instance is client-sided
	if not hitData.Instance then
		return
	end
	local tool = ToolCommon.getPlayerEquippedTool(player)
	local customTool = Tool.fromInstance(tool)
	if customTool and customTool:CanHit(abilityId) and validateToolHit(player, tool, abilityId, hitData) then
		local oldHits = customTool:GetUseHits(abilityId)
		ToolAbility.setAbilityAttribute(tool, abilityId, ToolAbility.Attributes.UseHits, oldHits + 1)
		ToolNetwork.fireHit(player, tool, abilityId, hitData)
	end
end)
ToolNetwork._listenForCancelRemote(onCancel)