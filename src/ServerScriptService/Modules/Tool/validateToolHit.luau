-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ToolCommon = require(ReplicatedStorage.Modules.Tool.ToolCommon)

local function validateDistance(fromPos: Vector3, fromSize: Vector3, hitCF: CFrame, hitSize: Vector3, range: number, distanceBuffer: number): boolean
	local relPos = hitCF:PointToObjectSpace(fromPos)
	local xzMax = math.max(fromSize.X, fromSize.Z)
	local max = hitSize / 2 + Vector3.new(xzMax,fromSize.Y * 2,xzMax) + Vector3.one * (range + distanceBuffer)
	if math.abs(relPos.X) > max.X or math.abs(relPos.Y) > max.Y or math.abs(relPos.Z) > max.Z then
		return false
	end
	return true
end

local function _validate(player: Player, tool: Tool, ability: string, hitData: ToolCommon.HitData): boolean?
	local char = player.Character
	local humanoid = char.Humanoid :: Humanoid
	local distanceBuffer = char.Humanoid.WalkSpeed * .15
	local inst = hitData.Instance
	local cf = inst.CFrame
	local size = inst.Size

	-- Validate instance range
	local config = ToolCommon.getAbilityConfig(tool, ability)
	local range = config.maxRange or 1024
	if range then
		local root = humanoid.RootPart
		local rootPos = root.Position
		local rootSize = root.Size
		if not validateDistance(rootPos, rootSize, cf, size, range, distanceBuffer) then
			return
		end
	end
	
	-- Validate hit position
	if hitData.Position then
		if not validateDistance(hitData.Position, Vector3.zero, cf, size, 1, 0) then
			return
		end
	end

	return true
end

return function(player: Player, tool: Tool, ability: string, hitData: ToolCommon.HitData): boolean
	return _validate(player, tool, ability, hitData) == true
end
