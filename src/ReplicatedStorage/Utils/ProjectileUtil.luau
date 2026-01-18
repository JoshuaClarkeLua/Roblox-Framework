--[=[
	@class ProjectileUtil
	
	Provides utility functions for calculating projectile motion.
]=]
local module = {}

--[=[
	@function GetPositionAtTime
	@within ProjectileUtil

	Calculates the position of a projectile at a given time.

	@param time number -- The time in seconds.
	@param origin Vector3 -- The starting position of the projectile.
	@param initialVelocity Vector3 -- The initial velocity of the projectile.
	@param acceleration Vector3 -- The acceleration of the projectile.
	@return Vector3 -- The position of the projectile at the given time.
]=]
function module.getPositionAtTime(
	time: number,
	origin: Vector3,
	initialVelocity: Vector3,
	acceleration: Vector3
): Vector3
	local force =
		Vector3.new((acceleration.X * time ^ 2) / 2, (acceleration.Y * time ^ 2) / 2, (acceleration.Z * time ^ 2) / 2)
	return origin + (initialVelocity * time) + force
end

--[=[
	@function GetVelocityAtTime
	@within ProjectileUtil

	Calculates the velocity of a projectile at a given time.

	@param time number -- The time in seconds.
	@param initialVelocity Vector3 -- The initial velocity of the projectile.
	@param acceleration Vector3 -- The acceleration of the projectile.
	@return Vector3 -- The velocity of the projectile at the given time.
]=]
function module.getVelocityAtTime(time: number, initialVelocity: Vector3, acceleration: Vector3): Vector3
	return initialVelocity + acceleration * time
end

--[=[
	@function calculateImpulse
	@within ProjectileUtil

	Calculates the impulse required to move a part from a starting position to a target position.

	@param startPos Vector3 -- The starting position of the part.
	@param targetPos Vector3 -- The target position to reach.
	@param mass number -- The mass of the part.
	@param maxForce number? -- The maximum allowed force magnitude (in Newtons).
	@return Vector3 -- The impulse vector required to move the part.
]=]
function module.calculateImpulse(
	startPos: Vector3,
	targetPos: Vector3,
	mass: number,
	maxForce: number?
)
	local deltaTime = 1/workspace:GetRealPhysicsFPS()
	-- Roblox gravity (default is 9.81 * 20 = 196.2 studs/s^2 downward)
	local gravity = Vector3.new(0, -workspace.Gravity, 0)

	-- Displacement from start to target
	local displacement = targetPos - startPos

	-- Estimate time of flight (could be adjusted or solved more precisely)
	-- For simplicity, assume a reasonable time based on vertical motion
	local verticalDistance = displacement.Y
	local timeToTarget = math.sqrt(2 * math.abs(verticalDistance) / workspace.Gravity) -- Rough estimate ignoring initial velocity
	if timeToTarget <= 0 then
		timeToTarget = 1 -- Default to 1 second if no vertical motion or invalid
	end

	-- Calculate required initial velocity to reach target
	local velocity = (displacement - 0.5 * gravity * timeToTarget * timeToTarget) / timeToTarget

	-- Calculate impulse (J = m * v)
	local impulse = mass * velocity

	-- Calculate the resulting force (F = J / dt)
	local force = impulse / deltaTime

	-- Cap the force if it exceeds maxForce
	if maxForce and force.Magnitude > maxForce then
		impulse = impulse.Unit * (maxForce * deltaTime) -- Scale impulse to respect maxForce
	end

	return impulse
end

return module
