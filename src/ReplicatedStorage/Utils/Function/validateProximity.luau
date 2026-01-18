
export type Subject = {
	Position: Vector3,
	Size: Vector3?,
	Speed: number?,
	Ping: number?,
}

local function validateDistance(fromPos: Vector3, fromSize: Vector3, hitCF: CFrame, hitSize: Vector3, range: number, distanceBuffer: number): boolean
	local relPos = hitCF:PointToObjectSpace(fromPos)
	local xzMax = math.max(fromSize.X, fromSize.Z)
	local max = hitSize / 2 + Vector3.new(xzMax,fromSize.Y * 2,xzMax) + Vector3.one * (range + distanceBuffer)
	if math.abs(relPos.X) > max.X or math.abs(relPos.Y) > max.Y or math.abs(relPos.Z) > max.Z then
		return false
	end
	return true
end

local function _validate(subject: Subject, cframe: CFrame, size: Vector3, maxRange: number): boolean?
	local distanceBuffer = (subject.Speed or 0) * (.15 + math.clamp((subject.Ping or 0), 0, .5))

	-- Validate instance range
	local rootPos = subject.Position
	local rootSize = subject.Size or Vector3.zero
	if not validateDistance(rootPos, rootSize, cframe, size, maxRange, distanceBuffer) then
		return
	end

	return true
end

return function(subject: Player | Subject, objectCFrame: CFrame, objectSize: Vector3, maxRange: number): boolean
	local _subject
	if typeof(subject) == "Instance" then
		if not subject:IsA("Player") then
			error("Subject must be a Player")
		end
		local char = subject.Character
		if not char then return false end
		local ping = subject:GetNetworkPing()
		local humanoid = char and char:FindFirstChildWhichIsA("Humanoid")
		if not humanoid then return false end
		local speed = humanoid and humanoid.WalkSpeed or 0
		_subject = {
			Position = humanoid.RootPart.Position,
			Size = humanoid.RootPart.Size,
			Speed = speed,
			Ping = ping,
		}
	else
		_subject = subject
	end
	return _validate(_subject, objectCFrame, objectSize, maxRange) == true
end
