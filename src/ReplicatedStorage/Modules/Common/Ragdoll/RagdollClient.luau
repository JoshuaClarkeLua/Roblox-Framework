--[[
	RagdollClient (CLIENT VISUAL LAYER)

	Client-side visual ragdoll rendering with zero validation logic.
	This code ONLY applies visual effects - server is authoritative.

	☀ hapi
]]

--SERVICES------------------------------------------
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

--IMPORTS------------------------------------------
local Trove = require(ReplicatedStorage.Packages.Trove)
local RagdollRigging = require(script.Parent.RagdollRigging)
local RagdollMotors = require(script.Parent.RagdollMotors)

--REMOTES------------------------------------------
local Remotes: Folder
local ApplyImpulseRemote: RemoteEvent

--VARIABLES------------------------------------------
local LocalPlayer = Players.LocalPlayer
local CharacterTroves = {} -- [character] = Trove (for cleanup)
local RagdollTroves = {} -- [character] = Trove (for active ragdolls)

--MODULE------------------------------------------
local RagdollClient = {}

--[=[
	Enables visual ragdoll for a character.
	Each client manages ragdoll visuals for all characters they see.

	@param character Model -- The character to ragdoll
	@private
]=]
local function enableVisualRagdoll(character: Model)
	-- Prevent duplicate ragdoll
	if RagdollTroves[character] then
		return
	end

	local humanoid = character:FindFirstChild("Humanoid") :: Humanoid
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	-- Create ragdoll trove for cleanup
	local ragdollTrove = Trove.new()
	RagdollTroves[character] = ragdollTrove

	-- Disable Motor6Ds (BallSocketConstraints already enabled, take over automatically)
	local motorsCleanup = RagdollMotors.setupMotors(humanoid)
	ragdollTrove:Add(motorsCleanup)

	-- Setup humanoid state (Physics state, cleanup to GettingUp)
	local stateTrove = RagdollMotors.setupState(humanoid)
	ragdollTrove:Add(stateTrove)

	-- Setup head scaling (for accurate physics)
	local headCleanup = RagdollMotors.setupHead(humanoid)
	ragdollTrove:Add(headCleanup)

	-- Stop animations
	for _, track in humanoid:GetPlayingAnimationTracks() do
		track:AdjustSpeed(0)
	end

	-- Restore animations on cleanup
	ragdollTrove:Add(function()
		for _, track in humanoid:GetPlayingAnimationTracks() do
			track:AdjustSpeed(1)
		end
	end)
end

--[=[
	Disables visual ragdoll for a character.

	@param character Model -- The character to un-ragdoll
	@private
]=]
local function disableVisualRagdoll(character: Model)
	local ragdollTrove = RagdollTroves[character]
	if not ragdollTrove then
		return -- Not ragdolled
	end

	-- Cleanup (restores motors, state, animations)
	-- Motors re-enable and take priority over BallSocketConstraints
	ragdollTrove:Destroy()
	RagdollTroves[character] = nil
end

--[=[
	Watches a character for ragdoll state changes via attributes.

	@param character Model -- The character to watch
	@private
]=]
local function watchCharacterRagdollState(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if not humanoid then
		return
	end

	-- Wait for character to fully load before rigging
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		if not player:HasAppearanceLoaded() then
			player.CharacterAppearanceLoaded:Wait()
			task.wait(0.1)
		end
	end

	-- Pre-create ragdoll joints (disabled initially)
	RagdollRigging.configureRagdollJoints(true, character, humanoid.RigType)

	-- Create character trove for lifecycle management
	local characterTrove = Trove.new()
	CharacterTroves[character] = characterTrove

	-- Watch IsRagdolled attribute changes
	characterTrove:Connect(character:GetAttributeChangedSignal("IsRagdolled"), function()
		local isRagdolled = character:GetAttribute("IsRagdolled")
		if isRagdolled then
			enableVisualRagdoll(character)
		else
			disableVisualRagdoll(character)
		end
	end)

	-- Check initial state
	if character:GetAttribute("IsRagdolled") then
		enableVisualRagdoll(character)
	end

	-- Cleanup on character removal
	characterTrove:Add(function()
		disableVisualRagdoll(character)
		CharacterTroves[character] = nil
	end)
end

--[=[
	Sets up ragdoll tracking for a player.
	Watches their characters as they spawn.

	@param player Player -- The player to track
	@private
]=]
local function setupPlayer(player: Player)
	-- Handle current character
	if player.Character then
		watchCharacterRagdollState(player.Character)
	end

	-- Handle future characters
	player.CharacterAdded:Connect(function(character)
		watchCharacterRagdollState(character)
	end)

	-- Cleanup on character removing
	player.CharacterRemoving:Connect(function(character)
		local characterTrove = CharacterTroves[character]
		if characterTrove then
			characterTrove:Destroy()
		end
	end)
end

--[=[
	Applies impulse to the local player's character (LEGACY VERSION).
	Called by server via RemoteEvent due to network ownership.

	NOTE: This is the original uniform impulse system. Kept for reference/fallback.

	@param impulseVector Vector3 -- The impulse to apply (world space)
	@private
]=]
local function applyImpulseToCharacter_Legacy(impulseVector: Vector3)
	local character = LocalPlayer.Character
	if not character then return end

	-- Wait for physics to settle after ragdoll activation
	task.wait()

	-- Apply impulse to all body parts (each is separate assembly when ragdolled)
	local assemblyMass = 0
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			assemblyMass += part.Mass
			part:ApplyImpulse(impulseVector * part.Mass)
		end
	end
	local torso = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
	if torso then
		local dir = impulseVector.Unit
		local cf = CFrame.lookAlong(Vector3.zero, dir)
		local mass = assemblyMass
		local rotImpulse = -cf.RightVector
		local INTENSITY = 20
		torso:ApplyAngularImpulse(rotImpulse * mass * INTENSITY)
	end
end

--[=[
	Applies positional gradient impulse for realistic ragdoll physics.
	Parts closer to the impact point receive more velocity, creating natural "wave" effect.

	Algorithm:
	1. Calculate distance from each part to the actual impact point
	2. Create velocity gradient: parts closer to impact move faster, farther parts lag behind
	3. Apply controlled angular impulse based on impact point relative to center of mass

	This creates visually pleasing ragdolls where:
	- Hit body parts react first and fastest
	- Impact "ripples" through the body naturally
	- Natural rotation based on actual impact geometry

	@param impulseVector Vector3 -- The impulse to apply (world space)
	@param impactPosition Vector3? -- Optional actual impact point (for gradient calculation)
	@private
]=]
local function applyImpulseToCharacter(impulseVector: Vector3, impactPosition: Vector3?)
	local character = LocalPlayer.Character
	if not character then return end

	-- Wait for physics to settle after ragdoll activation
	task.wait()

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local torso = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
	if not rootPart or not torso then
		return applyImpulseToCharacter_Legacy(impulseVector)
	end

	-- If no impact position provided, fall back to direction-based gradient
	if not impactPosition then
		return applyImpulseToCharacter_Legacy(impulseVector)
	end

	-- Configuration constants
	local GRADIENT_STRENGTH = 0.35  -- 35% variance (range: 0.65x to 1.35x)
	local MIN_SCALE = 1.0 - GRADIENT_STRENGTH
	local MAX_SCALE = 1.0 + GRADIENT_STRENGTH

	-- Angular impulse based on impact offset from center of mass
	local ANGULAR_SENSITIVITY = 15  -- How much sideways hits cause spin
	local FORWARD_TUMBLE_FACTOR = 8  -- Forward/backward hits cause tumbling

	-- Calculate character center of mass and impact direction
	local impactDir = impulseVector.Unit
	local characterCenter = rootPart.Position
	local characterUp = rootPart.CFrame.UpVector
	local characterForward = rootPart.CFrame.LookVector

	-- Get distance from each part to the actual impact point
	local parts = {}
	local minDistance = math.huge
	local maxDistance = -math.huge
	local totalMass = 0

	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			local distanceFromImpact = (part.Position - impactPosition).Magnitude

			minDistance = math.min(minDistance, distanceFromImpact)
			maxDistance = math.max(maxDistance, distanceFromImpact)
			totalMass += part.Mass

			table.insert(parts, {
				Part = part,
				Distance = distanceFromImpact,
				Offset = part.Position - characterCenter
			})
		end
	end

	local distanceRange = maxDistance - minDistance
	if distanceRange < 0.1 then
		-- All parts are equidistant (shouldn't happen), use legacy
		return applyImpulseToCharacter_Legacy(impulseVector)
	end

	-- Apply gradient impulse to each part based on distance from impact
	for _, data in parts do
		local part = data.Part
		local distance = data.Distance

		-- Normalize distance to 0-1 (0 = closest to impact, 1 = furthest from impact)
		-- INVERTED: closer parts get higher gradient
		local normalizedDistance = (distance - minDistance) / distanceRange
		local gradient = 1.0 - normalizedDistance  -- Invert so closer = higher

		-- Map gradient to velocity scale (closer parts faster, farther parts slower)
		local velocityScale = MIN_SCALE + (gradient * (MAX_SCALE - MIN_SCALE))
		print(`{part.Name}: dist={math.floor(distance*10)/10}, gradient={math.floor(gradient*100)/100}, scale={math.floor(velocityScale*100)/100}`)

		part:ApplyImpulse(impulseVector * part.Mass * velocityScale)
	end

	-- Apply controlled angular impulse for natural rotation
	if torso then
		-- Calculate impact offset from torso (determines rotation axis)
		local impactOffset = characterCenter - torso.Position
		local offsetOnImpactPlane = impactOffset - (impactOffset:Dot(impactDir) * impactDir)

		-- Sideways offset causes roll/spin around impact direction
		local sideRotationAxis = impactDir
		local sideRotationMagnitude = offsetOnImpactPlane.Magnitude

		-- Forward/backward impact causes tumbling (perpendicular to impact and up)
		local tumbleAxis = impactDir:Cross(characterUp)
		if tumbleAxis.Magnitude < 0.1 then
			-- Impact is vertical, use forward vector instead
			tumbleAxis = impactDir:Cross(characterForward)
		end
		tumbleAxis = tumbleAxis.Unit

		-- Combine rotation impulses
		local angularImpulse =
			(sideRotationAxis * sideRotationMagnitude * ANGULAR_SENSITIVITY) +
			(tumbleAxis * FORWARD_TUMBLE_FACTOR)

		torso:ApplyAngularImpulse(angularImpulse * totalMass)
	end
end

--[=[
	Initializes the RagdollClient for the local client.
	Sets up attribute watchers for all players.

	Note: Uses ONLY attribute watching for consistency and to avoid race conditions.
	The server sets character:SetAttribute("IsRagdolled") which automatically
	replicates to all clients, triggering the visual ragdoll.
]=]
function RagdollClient:Init()
	if RunService:IsServer() then
		error("[RagdollClient] This module should only be required on the client!")
	end

	Remotes = script.Parent:WaitForChild("Remotes")
	ApplyImpulseRemote = Remotes:WaitForChild("ApplyImpulse") :: RemoteEvent

	-- Watch all existing players
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end

	-- Watch future players
	Players.PlayerAdded:Connect(function(player)
		setupPlayer(player)
	end)

	-- Listen for impulse events from server
	ApplyImpulseRemote.OnClientEvent:Connect(applyImpulseToCharacter)

	print("[RagdollClient] Initialized (Client Visuals)")
end

function RagdollClient:ApplyImpulse(impulseVector: Vector3, impactPosition: Vector3?)
	if RunService:IsServer() then
		error("RagdollClient:ApplyImpulse() can only be called on the client")
	end
	task.spawn(applyImpulseToCharacter, impulseVector, impactPosition)
end

return RagdollClient
