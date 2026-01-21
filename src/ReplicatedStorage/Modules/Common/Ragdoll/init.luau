--[[
	Ragdoll (SERVER AUTHORITY)

	Handle ragdolling by applying character attributes.

	☀ hapi
	jcl
]]

--SERVICES------------------------------------------
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

--IMPORTS------------------------------------------
local RagdollClient = require(script.RagdollClient)
local RagdollRigging = require(script.RagdollRigging)

--REMOTES------------------------------------------
local Remotes: Folder
local ApplyImpulseRemote: RemoteEvent

--VARIABLES------------------------------------------
local ActiveRagdolls = {} -- [player] = { EndTime: number, Motors: table }

--MODULE------------------------------------------
local Ragdoll = {}

local function initServer(): ()
	Remotes = Instance.new("Folder")
	Remotes.Name = "Remotes"
	ApplyImpulseRemote = Instance.new("RemoteEvent")
	ApplyImpulseRemote.Name = "ApplyImpulse"
	ApplyImpulseRemote.Parent = Remotes
	Remotes.Parent = script

	-- Clean up ActiveRagdolls when player leaves
	Players.PlayerRemoving:Connect(function(player)
		ActiveRagdolls[player] = nil
	end)

	-- Configure humanoid properties for ragdoll compatibility
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 5)
			if humanoid then
				humanoid.BreakJointsOnDeath = false
				humanoid.RequiresNeck = false

				-- Pre-create ragdoll joints on server (ensures they exist before client loads)
				RagdollRigging.configureRagdollJoints(true, character, humanoid.RigType)
				print(`[Ragdoll] Created ragdoll joints for {player.Name}`)
			end
		end)

		if player.Character then
			local character = player.Character
			local humanoid = character:FindFirstChild("Humanoid")
			if humanoid then
				humanoid.BreakJointsOnDeath = false
				humanoid.RequiresNeck = false

				-- Pre-create ragdoll joints
				RagdollRigging.configureRagdollJoints(true, character, humanoid.RigType)
				print(`[Ragdoll] Created ragdoll joints for {player.Name} (already spawned)`)
			end
		end
	end)

	-- Handle existing players
	for _, player in Players:GetPlayers() do
		if player.Character then
			local character = player.Character
			local humanoid = character:FindFirstChild("Humanoid")
			if humanoid then
				humanoid.BreakJointsOnDeath = false
				humanoid.RequiresNeck = false

				-- Pre-create ragdoll joints
				RagdollRigging.configureRagdollJoints(true, character, humanoid.RigType)
				print(`[Ragdoll] Created ragdoll joints for {player.Name} (existing player)`)
			end
		end
	end

	print("[Ragdoll] Initialized (Server Authority)")
end

local function initClient(): ()
	RagdollClient:Init()
end

--[=[
	Initializes the Ragdoll.
	Sets up character lifecycle tracking.

	Note: Void kill detection has been moved to HealthManager for unified death handling.
	Ragdoll now only handles ragdoll physics/animation.
]=]
function Ragdoll:Init()
	if RunService:IsServer() then
		initServer()
	else
		initClient()
	end
end

--[=[
	Enables ragdoll for a player with server-side validation.

	@param player Player -- The player to ragdoll
	@param duration number? -- Duration in seconds (optional, nil = infinite)
	@return boolean -- Success status
]=]
function Ragdoll:EnableRagdoll(player: Player, duration: number?): boolean
	if RunService:IsClient() then
		error("Ragdoll:EnableRagdoll() can only be called on the server")
	end
	-- Validation
	if not player or not player.Parent then
		return false
	end

	local character = player.Character
	if not character or not character.Parent then
		return false
	end

	local humanoid = character:FindFirstChild("Humanoid") :: Humanoid
	if not humanoid or humanoid.Health <= 0 then
		return false
	end

	-- Calculate end time for tracking
	local endTime = duration and (os.clock() + duration) or math.huge

	-- Force humanoid into Physics state and prevent recovery
	-- humanoid.PlatformStand = true
	humanoid.EvaluateStateMachine = false
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)

		-- Force limb collision enabled (Physics state should preserve this)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			if string.find(part.Name, "Arm") or string.find(part.Name, "Leg") then
				part.CanCollide = true
			end
		end
	end

	-- Disable Motor6Ds server-side (replicates to all clients)
	-- BallSocketConstraints are already enabled and take over automatically
	local motors = RagdollRigging.getMotors(character, humanoid.RigType)
	for _, motor in pairs(motors) do
		motor.Enabled = false
	end

	-- Track active ragdoll (store motors for re-enabling)
	ActiveRagdolls[player] = {
		EndTime = endTime,
		Motors = motors
	}

	-- Set server state (automatically replicated to all clients)
	-- All clients (including the ragdolled player) watch this attribute
	character:SetAttribute("IsRagdolled", true)

	if duration then
		local stopTime = workspace:GetServerTimeNow() + duration
		character:SetAttribute("RagdollStopTime", stopTime)
	else
		character:SetAttribute("RagdollStopTime", nil)
	end

	-- Auto-disable after duration (server-side timing)
	if duration then
		task.delay(duration, function()
			-- Only disable if ragdoll is still active (prevents double-disable)
			if ActiveRagdolls[player] then
				self:DisableRagdoll(player)
			end
		end)
	end

	return true
end

--[=[
	Disables ragdoll for a player.

	@param player Player -- The player to un-ragdoll
	@return boolean -- Success status
]=]
function Ragdoll:DisableRagdoll(player: Player): boolean
	if RunService:IsClient() then
		error("Ragdoll:DisableRagdoll() can only be called on the server")
	end
	-- Validation
	if not player or not player.Parent then
		return false
	end

	local character = player.Character
	if not character then
		return false
	end

	local humanoid = character:FindFirstChild("Humanoid") :: Humanoid

	-- Re-enable motors (they take priority over BallSocketConstraints)
	local activeData = ActiveRagdolls[player]
	if activeData and activeData.Motors then
		for _, motor in pairs(activeData.Motors) do
			if motor and motor.Parent then
				motor.Enabled = true
			end
		end
	end

	-- Restore humanoid state
	if humanoid then
		-- humanoid.PlatformStand = false
		humanoid.EvaluateStateMachine = true
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end

	-- Clear server state (automatically replicates to all clients)
	character:SetAttribute("IsRagdolled", false)
	character:SetAttribute("RagdollEnd", workspace:GetServerTimeNow())
	character:SetAttribute("RagdollStopTime", nil)

	-- Clear active ragdoll tracking
	ActiveRagdolls[player] = nil

	return true
end

--[=[
	Checks if a player is currently ragdolled.

	@param player Player -- The player to check
	@return boolean -- True if ragdolled
]=]
function Ragdoll:IsRagdolled(player: Player): boolean
	if not player or not player.Parent then
		return false
	end

	local character = player.Character
	if not character then
		return false
	end

	-- Check attribute OR server time
	local isRagdolled = character:GetAttribute("IsRagdolled") == true
	local stopTime = character:GetAttribute("RagdollStopTime")
	local stillInDuration = stopTime and workspace:GetServerTimeNow() < stopTime

	return isRagdolled or (stillInDuration == true)
end

--[=[
	Checks if a player can be ragdolled (respects IFrames and rate limiting).

	@param player Player -- The player to check
	@return boolean -- True if can be ragdolled
]=]
function Ragdoll:CanRagdoll(player: Player): boolean
	if not player or not player.Parent then
		return false
	end

	local character = player.Character
	if not character or not character.Parent then
		return false
	end

	-- Check if already ragdolled
	if self:IsRagdolled(player) then
		return false
	end

	-- Check IFrames (NextRagdoll attribute)
	local nextRagdoll = character:GetAttribute("NextRagdoll") or 0
	if workspace:GetServerTimeNow() < nextRagdoll then
		return false -- Still in IFrames
	end

	return true
end

--[=[
	Gives a player invincibility frames (IFrames) after ragdoll.
	Sets NextRagdoll attribute to prevent immediate re-ragdoll.

	@param player Player -- The player to give IFrames
	@param seconds number -- IFrame duration in seconds
]=]
function Ragdoll:GiveIFrames(player: Player, seconds: number)
	if RunService:IsClient() then
		error("Ragdoll:GiveIFrames() can only be called on the server")
	end
	if not player or not player.Parent then
		return
	end

	local character = player.Character
	if not character then
		return
	end

	local now = workspace:GetServerTimeNow()
	local ragdollStopTime = character:GetAttribute("RagdollStopTime") or 0

	-- Set NextRagdoll to max of (now or ragdoll end time) + IFrame duration
	local iframeEnd = math.max(now, ragdollStopTime) + seconds
	character:SetAttribute("NextRagdoll", iframeEnd)
end

--[=[
	Applies knockback to a player with class-based modifiers.

	@param player Player -- The player receiving knockback
	@param knockbackVelocity Vector3 -- The knockback velocity to apply
	@param impactPosition Vector3? -- Optional impact point for realistic gradient ragdoll physics
	@return boolean -- Success status
]=]
function Ragdoll:ApplyKnockback(player: Player, knockbackVelocity: Vector3, impactPosition: Vector3?): boolean
	if RunService:IsClient() then
		error("Ragdoll:ApplyKnockback() can only be called on the server")
	end
	if not player or not player.Parent then
		return false
	end

	local character = player.Character
	if not character then
		return false
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not rootPart then
		return false
	end

	-- Send knockback impulse + optional impact position to client for realistic ragdoll physics
	if impactPosition then
		ApplyImpulseRemote:FireClient(player, knockbackVelocity, impactPosition)
	else
		ApplyImpulseRemote:FireClient(player, knockbackVelocity)
	end

	return true
end

return Ragdoll