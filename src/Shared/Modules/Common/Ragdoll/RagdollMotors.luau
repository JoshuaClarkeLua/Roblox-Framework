--[=[
	Motor and state management utilities for ragdoll system.
	Handles Motor6D disabling/enabling and humanoid state management.

	@class RagdollMotors
]=]

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Imports
local Packages = ReplicatedStorage.Packages
local Trove = require(Packages.Trove)
local RagdollRigging = require(script.Parent.RagdollRigging)

local RagdollMotors = {}

local EMPTY_FUNCTION = function() end

--[=[
	Sets up humanoid state management for ragdoll.
	Forces Physics state and handles cleanup to return to GettingUp.

	@param humanoid Humanoid -- The humanoid to manage
	@return Trove -- Cleanup trove that restores normal state
]=]
function RagdollMotors.setupState(humanoid)
	local trove = Trove.new()

	local function updateState()
		-- If we change state to dead then it'll flicker back and forth firing off
		-- the dead event multiple times
		if humanoid:GetState() ~= Enum.HumanoidStateType.Dead and humanoid.Health > 0 then
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		end
	end

	-- Cleanup function to restore normal state
	trove:Add(function()
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end)

	-- Keep humanoid in Physics state
	trove:Connect(humanoid.StateChanged, updateState)
	updateState()

	return trove
end

--[=[
	Disables Motor6Ds and applies joint velocities from animations.

	@param humanoid Humanoid -- The humanoid to disable motors for
	@return function -- Cleanup function that re-enables motors
]=]
function RagdollMotors.setupMotors(humanoid)
	local character = humanoid.Parent
	local rigType = humanoid.RigType

	-- Get all motors except root joint
	local motors = RagdollRigging.getMotors(character, rigType)

	-- Disable all motors
	for _, motor in pairs(motors) do
		motor.Enabled = false
	end

	-- Apply animation velocities for smooth transition
	local animator = humanoid:FindFirstChildWhichIsA("Animator")
	if animator then
		animator:ApplyJointVelocities(motors)
	end

	-- Return cleanup function
	return function()
		for _, motor in pairs(motors) do
			motor.Enabled = true
		end
	end
end

--[=[
	Sets up scaled head physics for R15 characters with dynamic head scaling.

	For characters with SpecialMesh heads (not MeshPart), this adjusts the head size
	based on the HeadScale value to provide more accurate physics simulation.

	@param humanoid Humanoid -- The humanoid to setup head for
	@return Trove | function -- Cleanup trove or empty function if not applicable
]=]
function RagdollMotors.setupHead(humanoid)
	local model = humanoid.Parent
	if not model then
		return EMPTY_FUNCTION
	end

	local head = model:FindFirstChild("Head")
	if not head then
		return EMPTY_FUNCTION
	end

	-- MeshParts already have correct physics
	if head:IsA("MeshPart") then
		return EMPTY_FUNCTION
	end

	local originalSizeValue = head:FindFirstChild("OriginalSize")
	if not originalSizeValue then
		return EMPTY_FUNCTION
	end

	local specialMesh = head:FindFirstChildWhichIsA("SpecialMesh")
	if not specialMesh then
		return EMPTY_FUNCTION
	end

	if specialMesh.MeshType ~= Enum.MeshType.Head then
		return EMPTY_FUNCTION
	end

	local trove = Trove.new()

	-- More accurate physics for heads! Heads start at 2,1,1
	local headScale = humanoid:WaitForChild("HeadScale", 5)
	if headScale then
		local function updateHeadSize()
			head.Size = Vector3.new(1, 1, 1) * headScale.Value
		end

		trove:Connect(headScale.Changed, updateHeadSize)
		updateHeadSize()

		-- Restore original size on cleanup
		trove:Add(function()
			head.Size = originalSizeValue.Value * headScale.Value
		end)
	end

	return trove
end

return RagdollMotors
