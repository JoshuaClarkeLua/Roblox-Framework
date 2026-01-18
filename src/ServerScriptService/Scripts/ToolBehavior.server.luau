-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Imports
local ToolCommon = require(ReplicatedStorage.Modules.Tool.ToolCommon)
local validateToolHit = require(ServerScriptService.Modules.Tool.validateToolHit)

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
			ToolCommon.cancelUse(self.player, self.tool, ability)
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

local function onCancel(player: Player, tool: Tool, ability: string)
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then
		error("Invalid parameter #2: 'Tool' expected, got " .. typeof(tool))
	end
	if typeof(ability) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(ability))
	end
	if
		ToolCommon.hasAbility(tool, ability) and (ToolCommon.isUsing(tool, ability) or hasThread(player, tool, ability))
	then
		local toolUse = toolUseThreads[tool]
		if toolUse then
			toolUse:Cancel(ability)
		else
			ToolCommon.cancelUse(player, tool, ability)
		end
	end
end

local function createUseThread(player: Player, tool: Tool, ability: string): ()
	local duration = ToolCommon.getUseDuration(tool, ability)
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

ToolCommon.Remotes.use.OnServerEvent:Connect(function(player: Player, ability: string)
	if typeof(ability) ~= "string" then
		error("Invalid parameter #1: 'string' expected, got " .. typeof(ability))
	end
	local tool = ToolCommon.getPlayerEquippedTool(player)
	if tool and ToolCommon.canUse(tool, ability) and not hasThread(player, tool, ability) then
		ToolCommon.setAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.LAST_USE, workspace:GetServerTimeNow())
		ToolCommon.setAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.USE_HITS, 0)

		if ToolCommon.getUseDuration(tool, ability) ~= math.huge then
			createUseThread(player, tool, ability)
		end

		ToolCommon.Events.OnUse:Fire(player, tool, ability)
	end
end)

ToolCommon.Remotes.hit.OnServerEvent:Connect(function(player: Player, ability: string, hitData: ToolCommon.HitData)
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
	local tool = ToolCommon.getPlayerEquippedTool(player)
	if tool and ToolCommon.canHit(tool, ability) and validateToolHit(player, tool, ability, hitData) then
		local oldHits = ToolCommon.getUseHits(tool, ability)
		ToolCommon.setAbilityAttribute(tool, ability, ToolCommon.ATTRIBUTES.USE_HITS, oldHits + 1)
		ToolCommon.Events.OnHit:Fire(player, tool, ability, hitData)
	end
end)

ToolCommon.Remotes.cancel.OnServerEvent:Connect(onCancel)
