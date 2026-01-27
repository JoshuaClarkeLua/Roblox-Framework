local ToolFramework = require(script.Parent)

local toolUseThreads = {} :: { [Tool]: {
	player: Player,
	abilities: { [string]: thread },
} }

local toolUseMeta = {
	__index = {
		Remove = function(self, ability: string)
			local thread = self.abilities[ability]
			if not thread then
				return
			end
			if coroutine.status(thread) == "suspended" then
				coroutine.close(thread)
			end
			self.abilities[ability] = nil
			ToolFramework.cancelUse(self.player, self.tool, ability)
		end,
		Cancel = function(self, ability: string)
			self:Remove(ability)
			if next(self.abilities) == nil then
				self:Destroy()
			end
		end,
		Destroy = function(self)
			self.destroyConn:Disconnect()
			for ability in pairs(self.abilities) do
				self:Remove(ability)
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

local function onCancel(player: Player, tool: Tool, ability: string)
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then
		error("Invalid parameter #2: 'Tool' expected, got " .. typeof(tool))
	end
	if typeof(ability) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(ability))
	end
	if
		ToolFramework.hasAbility(tool, ability) and (ToolFramework.isUsing(tool, ability) or hasThread(player, tool, ability))
	then
		local toolUse = toolUseThreads[tool]
		if toolUse then
			toolUse:Cancel(ability)
		else
			ToolFramework.cancelUse(player, tool, ability)
		end
	end
end

local function createUseThread(player: Player, tool: Tool, ability: string): ()
	local duration = ToolFramework.getUseDuration(tool, ability)
	local thread = task.delay(duration, onCancel, player, tool, ability)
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
	toolUseThreads[tool].abilities[ability] = thread
end

local function validateHitDistance(fromPos: Vector3, fromSize: Vector3, hitCF: CFrame, hitSize: Vector3, range: number, distanceBuffer: number): boolean
	local relPos = hitCF:PointToObjectSpace(fromPos)
	local xzMax = math.max(fromSize.X, fromSize.Z)
	local max = hitSize / 2 + Vector3.new(xzMax,fromSize.Y * 2,xzMax) + Vector3.one * (range + distanceBuffer)
	if math.abs(relPos.X) > max.X or math.abs(relPos.Y) > max.Y or math.abs(relPos.Z) > max.Z then
		return false
	end
	return true
end

local function _validateToolHit(player: Player, tool: Tool, ability: string, hitData: ToolFramework.HitData): boolean?
	local char = player.Character
	local humanoid = char.Humanoid :: Humanoid
	local distanceBuffer = char.Humanoid.WalkSpeed * .15
	local inst = hitData.Instance
	local cf = inst.CFrame
	local size = inst.Size

	-- Validate instance range
	local config = ToolFramework.getAbilityConfig(tool, ability)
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

local function validateToolHit(player: Player, tool: Tool, ability: string, hitData: ToolFramework.HitData): boolean
	return _validateToolHit(player, tool, ability, hitData) == true
end


ToolFramework.initServer()

ToolFramework._listenForUseRemote(function(player: Player, ability: string)
	if typeof(ability) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(ability))
	end
	local tool = ToolFramework.getPlayerEquippedTool(player)
	if tool and ToolFramework.canUse(tool, ability) then
		local toolUse = getToolUse(player, tool)
		if toolUse then
			toolUse:Remove(ability)
		end
		ToolFramework.setAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.LAST_USE, workspace:GetServerTimeNow())
		ToolFramework.setAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.USE_HITS, 0)

		if ToolFramework.getUseDuration(tool, ability) ~= math.huge then
			createUseThread(player, tool, ability)
		end

		ToolFramework.Events.OnUse:Fire(player, tool, ability)
	end
end)

ToolFramework._listenForHitRemote(function(player: Player, ability: string, hitData: ToolFramework.HitData)
	if typeof(ability) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(ability))
	end
	if typeof(hitData) ~= "table" then
		error("Invalid parameter #2: 'table' expected, got " .. typeof(hitData))
	end
	-- return if the hit Instance is client-sided
	if not hitData.Instance then
		return
	end
	local tool = ToolFramework.getPlayerEquippedTool(player)
	if tool and ToolFramework.canHit(tool, ability) and validateToolHit(player, tool, ability, hitData) then
		local oldHits = ToolFramework.getUseHits(tool, ability)
		ToolFramework.setAbilityAttribute(tool, ability, ToolFramework.ATTRIBUTES.USE_HITS, oldHits + 1)
		ToolFramework.Events.OnHit:Fire(player, tool, ability, hitData)
	end
end)

ToolFramework._listenForCancelRemote(onCancel)
