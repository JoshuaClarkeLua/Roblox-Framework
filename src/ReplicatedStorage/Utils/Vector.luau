--!strict
--[=[
	@class VectorUtil
	@tag Util

	Provides utility functions for Vectors
]=]

type Vector = Vector2 | Vector3

local Util = {}

local function runFn<V>(v: V & Vector, fn: (n: number) -> number): V
	if typeof(v) == "Vector2" then
		return Vector2.new(fn(v.X), fn(v.Y)) :: any
	elseif typeof(v) == "Vector3" then
		return Vector3.new(fn(v.X), fn(v.Y), fn(v.Z)) :: any
	end
	error(`Invalid Vector: Expected 'Vector2' or 'Vector3', got {typeof(v)}`)
end

--[[
	@within VectorUtil
	@function scalarProjection

	Returns scalar projection of va onto vb
	@param va Vector -- Vector to be projected
	@param vb Vector -- Vector to project onto
	@return number -- projection of va onto vb
]]
function Util.scalarProjection(va: Vector, vb: Vector): number
	return (va :: any):Dot((vb :: any).Unit)
end

--[[
	@within VectorUtil
	@function project

	Projects va onto vb
	@param va Vector -- Vector to be projected
	@param vb Vector -- Vector to project onto
	@return Vector -- projection of va onto vb
]]
function Util.project<V>(va: V & Vector, vb: V & Vector): V
	local _va = va :: any
	local _vb = vb :: any
	return Util.scalarProjection(_va, _vb) * _vb.Unit
end

--[[
	@within VectorUtil
	@function projectOnPlane

	Projects v onto plane defined by normal n
	@param v Vector3 -- Vector to be projected
	@param n Vector3 -- Plane normal
	@return Vector3 -- projection of v onto plane defined by n
]]
function Util.projectOnPlane(v: Vector3, n: Vector3): Vector3
	return v - Util.project(v, n)
end

--[=[
	@within VectorUtil
	@function intersectOnPlane

	Returns the point at which a ray intersects a plane
	@param rayOrigin Vector3 -- Origin of the ray
	@param rayDir Vector3 -- Direction of the ray
	@param planeOrigin Vector3 -- Origin of the plane
	@param planeNormal Vector3 -- Normal of the plane
]=]
function Util.intersectOnPlane(rayOrigin: Vector3, rayDir: Vector3, planeOrigin: Vector3, planeNormal: Vector3): Vector3
	local diff = rayOrigin - planeOrigin
	local prod1 = diff:Dot(planeNormal)
	local prod2 = rayDir:Dot(planeNormal)
	local prod3 = prod1 / prod2
	return rayOrigin - (rayDir * prod3)
end

--[=[
	@within VectorUtil
	@function max

	Returns the vector with the largest magnitude
	@param va Vector -- Vector to compare
	@param vb Vector -- Vector to compare
	@return Vector -- Vector with the largest magnitude
]=]
function Util.max<V>(va: V & Vector, vb: V & Vector): V
	return va.Magnitude >= vb.Magnitude and va or vb
end

--[=[
	@within VectorUtil
	@function floor

	Floors each component of a vector
	@param v Vector -- Vector to floor
	@return Vector -- Floored vector
]=]
function Util.floor<V>(v: V & Vector): V
	return runFn(v, math.floor)
end

--[=[
	@within VectorUtil
	@function mod

	Modulo each component of a vector
	@param v Vector -- Vector to modulo
	@param n Vector -- Number to modulo by
	@return Vector -- Moduloed vector
]=]
function Util.mod<V>(v: V & Vector, n: number): V
	return runFn(v, function(vn)
		return vn % n
	end)
end

--[=[
	@within VectorUtil
	@function abs

	Absolute value of each component of a vector
	@param v Vector -- Vector to absolute
	@return Vector -- Absolute vector
]=]
function Util.abs<V>(v: V & Vector): V
	return runFn(v, math.abs)
end

--[=[
	@within VectorUtil
	@function round

	Round each component of a vector
	@param v Vector -- Vector to round
	@return Vector -- Rounded vector
]=]
function Util.round<V>(v: V & Vector): V
	return runFn(v, math.round)
end

--[=[
	@within VectorUtil
	@function sign

	Sign of each component of a vector
	@param v Vector -- Vector to sign
	@return Vector -- Signed vector
]=]
function Util.sign<V>(v: V & Vector): V
	return runFn(v, math.sign)
end

--[=[
	@within VectorUtil
	@function ceil

	Ceil each component of a vector
	@param v Vector -- Vector to ceil
	@return Vector -- Ceiled vector
]=]
function Util.ceil<V>(v: V & Vector): V
	return runFn(v, math.ceil)
end

--[=[
	@within VectorUtil
	@function clamp

	Clamp each component of a vector
	@param v Vector -- Vector to clamp
	@param min Vector -- Minimum value
	@param max Vector -- Maximum value
	@return Vector -- Clamped vector
]=]
function Util.clamp<V>(v: V & Vector, min: V & Vector, max: V & Vector): V
	local _min = min :: any
	local _max = max :: any
	if typeof(v) == "Vector2" then
		return Vector2.new(math.clamp(v.X, _min.X, _max.X), math.clamp(v.Y, _min.Y, _max.Y)) :: any
	elseif typeof(v) == "Vector3" then
		return Vector3.new(
			math.clamp(v.X, _min.X, _max.X),
			math.clamp(v.Y, _min.Y, _max.Y),
			math.clamp(v.Z, _min.Z, _max.Z)
		) :: any
	end
	error(`Invalid Vector: Expected 'Vector2' or 'Vector3', got {typeof(v)}`)
end

--[=[
	@within VectorUtil
	@function hasNaN

	Check if a vector has any NaN components
	@param v Vector -- Vector to check
	@return boolean -- Whether the vector has any NaN components
]=]
function Util.hasNaN(v: Vector): boolean
	if typeof(v) == "Vector2" then
		return v.X ~= v.X or v.Y ~= v.Y
	elseif typeof(v) == "Vector3" then
		return v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z
	end
	error(`Invalid Vector: Expected 'Vector2' or 'Vector3', got {typeof(v)}`)
end

--[=[
	@within VectorUtil
	@function hasInf
	
	Check if a vector has any Inf components
	@param v Vector -- Vector to check
	@return boolean -- Whether the vector has any Inf components
]=]
function Util.hasInf(v: Vector): boolean
	if typeof(v) == "Vector2" then
		return v.X == math.huge or v.Y == math.huge
	elseif typeof(v) == "Vector3" then
		return v.X == math.huge or v.Y == math.huge or v.Z == math.huge
	end
	error(`Invalid Vector: Expected 'Vector2' or 'Vector3', got {typeof(v)}`)
end

--[=[
	@within VectorUtil
	@function isValid

	Check if a vector has any NaN or Inf components
	@param v Vector -- Vector to check
	@return boolean -- Whether the vector has any NaN or Inf components
]=]
function Util.isValid(v: Vector): boolean
	return not Util.hasNaN(v) and not Util.hasInf(v)
end

--[=[
	@within VectorUtil
	@function setZero

	Set components of a vector to zero if their absolute value is below a threshold
	@param v Vector -- Vector to set zero
	@param threshold number -- Threshold to set zero
	@return Vector -- Vector with components set to zero if they are below the threshold
]=]
function Util.setZero<V>(v: V, threshold: number): V
	if typeof(v) == "Vector2" then
		return Vector2.new(math.abs(v.X) < threshold and 0 or v.X, math.abs(v.Y) < threshold and 0 or v.Y) :: any
	elseif typeof(v) == "Vector3" then
		return Vector3.new(
			math.abs(v.X) < threshold and 0 or v.X,
			math.abs(v.Y) < threshold and 0 or v.Y,
			math.abs(v.Z) < threshold and 0 or v.Z
		) :: any
	end
	error(`Invalid Vector: Expected 'Vector2' or 'Vector3', got {typeof(v)}`)
end

--[=[
	@within VectorUtil
	@function clampMagnitude

	Clamp the magnitude of a vector
	@param v Vector -- Vector to clamp
	@param min number -- Minimum magnitude
	@param max number -- Maximum magnitude
	@return Vector -- Clamped vector
]=]
function Util.clampMagnitude<V>(v: V & Vector, min: number, max: number): V
	local unit = v.Unit :: any
	return unit * math.clamp(v.Magnitude, min, max)
end

--[=[
	@within VectorUtil
	@function intersectOnSphere

	Returns the point at which a ray intersects a sphere
	@param rayOrigin Vector3 -- Origin of the ray
	@param rayDir Vector3 -- Direction of the ray
	@param sphereCenter Vector3 -- Center of the sphere
	@param sphereRadius number -- Radius of the sphere
	@return (Vector3?, number?) -- Intersection point and ray travel distance, nil if no intersection
]=]
function Util.intersectOnSphere(
	rayOrigin: Vector3,
	rayDir: Vector3,
	sphereCenter: Vector3,
	sphereRadius: number
): (Vector3?, number?)
	local oc = rayOrigin - sphereCenter
	local a = rayDir:Dot(rayDir)
	local b = 2 * oc:Dot(rayDir)
	local c = oc:Dot(oc) - sphereRadius * sphereRadius
	local discriminant = b * b - 4 * a * c

	if discriminant < 0 then
		return nil -- No intersection
	else
		local sqrtDisc = math.sqrt(discriminant)
		local t1 = (-b - sqrtDisc) / (2 * a)
		local t2 = (-b + sqrtDisc) / (2 * a)
		local t

		-- Select the smallest positive t
		if t1 >= 0 and t2 >= 0 then
			t = math.min(t1, t2)
		elseif t1 >= 0 then
			t = t1
		elseif t2 >= 0 then
			t = t2
		else
			return nil -- Both intersections are behind the ray origin
		end

		local intersectionPoint = rayOrigin + rayDir * t
		return intersectionPoint, t
	end
end

function Util.findIntersection(point1Start, point1End, point2Start, point2End)
	-- Parameters:
	-- point1Start: Vector3 - Start point of first line segment
	-- point1End: Vector3 - End point of first line segment
	-- point2Start: Vector3 - Start point of second line segment
	-- point2End: Vector3 - End point of second line segment
	-- Returns: Vector3 or nil - Intersection point, or nil if no intersection

	-- Line 1: point1Start to point1End
	local dir1 = point1End - point1Start
	local len1 = dir1.Magnitude
	if len1 == 0 then
		return nil
	end -- Line 1 has no length

	-- Line 2: point2Start to point2End
	local dir2 = point2End - point2Start
	local len2 = dir2.Magnitude
	if len2 == 0 then
		return nil
	end -- Line 2 has no length

	-- Parametric equations:
	-- Line 1: P1(t) = point1Start + t * dir1, where 0 <= t <= 1
	-- Line 2: P2(s) = point2Start + s * dir2, where 0 <= s <= 1

	-- Use 2D projection (ignore Z for simplicity, or adjust for full 3D)
	local x1, y1 = point1Start.X, point1Start.Y
	local x2, y2 = point1End.X, point1End.Y
	local x3, y3 = point2Start.X, point2Start.Y
	local x4, y4 = point2End.X, point2End.Y

	-- Denominator for Cramer's rule
	local denom = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
	if denom == 0 then
		return nil
	end -- Lines are parallel

	-- Calculate t and s (parameters for intersection)
	local t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / denom
	local s = ((x1 - x2) * (y1 - y3) - (y1 - y2) * (x1 - x3)) / denom

	-- Check if intersection lies within both line segments
	if t >= 0 and t <= 1 and s >= 0 and s <= 1 then
		-- Intersection point on Line 1
		local intersection = point1Start + dir1 * t
		return intersection
	else
		return nil -- Intersection exists but outside segment bounds
	end
end

--[=[
	@function projectOnPlane2D
	@within VectorUtil

	Projects a 3D vector onto a 2D plane defined by a normal vector returning a Vector2.

	@param vector Vector3 -- Vector to project
	@param normal Vector3 -- Normal vector of the plane
	@return Vector2 -- Projected vector
]=]
function Util.projectOnPlane2D(vector: Vector3, normal: Vector3): Vector2
    -- Normalize the plane's normal
    local n = normal.Unit
    if n.Magnitude == 0 then
        error("Cannot normalize zero vector")
    end
    
    -- Project vector onto the plane: v - (v·n)n
    local v_dot_n = vector:Dot(n)
    local proj = vector - n * v_dot_n
    
    -- Create an orthonormal basis for the plane
    -- Find a reference vector not parallel to normal
    local ref = Vector3.new(0, 1, 0)
    if math.abs(n.Y) > 0.9 then
        ref = Vector3.new(1, 0, 0) -- Avoid parallel vectors
    end
    
    -- Compute two basis vectors u and v in the plane
    local u = n:Cross(ref).Unit
    local v = n:Cross(u) -- Already normalized since n and u are orthonormal
    
    -- Get 2D coordinates by projecting onto u and v
    local x2d = proj:Dot(u)
    local y2d = proj:Dot(v)
    
    return Vector2.new(x2d, y2d)
end

--[=[
	@function planeToWorldSpace
	@within VectorUtil

	Converts a 2D vector on a plane to a 3D vector in world space.

	@param vector2 Vector2 -- 2D vector on the plane
	@param normal Vector3 -- Normal vector of the plane
	@param planePos Vector3? -- Position of the plane, if not provided, the origin is assumed (0,0,0)
	@return Vector3 -- 3D vector in world space
]=]
function Util.planeToWorldSpace(vector2: Vector2, normal: Vector3, planePos: Vector3?): Vector3
    -- Normalize the plane's normal
    local n = normal.Unit
    if n.Magnitude == 0 then
        error("Cannot normalize zero vector")
    end
    
    -- Create an orthonormal basis for the plane
    -- Find a reference vector not parallel to normal
    local ref = Vector3.new(0, 1, 0)
    if math.abs(n.Y) > 0.9 then
        ref = Vector3.new(1, 0, 0) -- Avoid parallel vectors
    end
    
    -- Compute two basis vectors u and v in the plane
    local u = n:Cross(ref).Unit
    local v = n:Cross(u) -- Already normalized since n and u are orthonormal
    
    -- Reconstruct 3D vector: x2d * u + y2d * v
    local result = u * vector2.X + v * vector2.Y
    
	if planePos then
		result += planePos
	end

    return result
end

--[=[
	@function doesPlaneIntersectSphere
	@within VectorUtil

	Returns whether or not a plane intersects a sphere.

	@param planePos Vector3 - Plane position
	@param planeNormal Vector3 - Plane normal
	@param planeWidth number - Plane width
	@param planeHeight number - Plane height
	@param spherePos Vector3 - Sphere position
	@param sphereRadius number - Sphere radius
	@return boolean - Whether the plane intersects the sphere
]=]
function Util.doesPlaneIntersectSphere(planePos: Vector3, planeNormal: Vector3, planeWidth: number, planeHeight: number, spherePos: Vector3, sphereRadius: number): boolean
    -- planePos: Vector3, center position of the plane
    -- planeWidth: number, width of the plane (along local X-axis)
    -- planeHeight: number, height of the plane (along local Z-axis)
    -- planeNormal: Vector3, normal vector of the plane (should be normalized)
    -- spherePos: Vector3, center position of the sphere
    -- sphereRadius: number, radius of the sphere
    
    -- Calculate the distance from sphere center to plane
    local vectorToSphere = spherePos - planePos
    local distance = planeNormal:Dot(vectorToSphere)
    
    -- If the absolute distance is greater than the radius, no intersection possible
    if math.abs(distance) > sphereRadius then
        return false
    end
    
    -- Project sphere center onto the plane
    local projectedPoint = spherePos - planeNormal * distance
    
    -- Transform to local plane coordinates (assuming plane faces along Y-axis normal)
    local localPoint = projectedPoint - planePos
    
    -- Check if the projected point is within the plane's rectangular bounds
    local halfWidth = planeWidth / 2
    local halfHeight = planeHeight / 2
    
    -- For simplicity, assume plane is axis-aligned; adjust for rotation if needed
    if math.abs(localPoint.X) <= halfWidth and math.abs(localPoint.Z) <= halfHeight then
        return true -- Sphere intersects within plane bounds
    end
    
    -- If projection is outside plane, check distance to closest point on plane
    local closestX = math.clamp(localPoint.X, -halfWidth, halfWidth)
    local closestZ = math.clamp(localPoint.Z, -halfHeight, halfHeight)
    local closestPoint = planePos + Vector3.new(closestX, 0, closestZ)
    
    -- Check if closest point on plane is within sphere radius
    local distanceToClosest = (spherePos - closestPoint).Magnitude
    return distanceToClosest <= sphereRadius
end

--[=[
	@function projectOnPlane2D
	@within VectorUtil

	Projects a 3D vector onto a 2D plane defined by a normal vector returning a Vector2.

	@param vector Vector3 -- Vector to project
	@param normal Vector3 -- Normal vector of the plane
	@return Vector2 -- Projected vector
]=]
function Util.projectOnPlane2D(vector: Vector3, normal: Vector3): Vector2
	-- Normalize the plane's normal
	local n = normal.Unit
	if n.Magnitude == 0 then
		error("Cannot normalize zero vector")
	end

	-- Project vector onto the plane: v - (v·n)n
	local v_dot_n = vector:Dot(n)
	local proj = vector - n * v_dot_n

	-- Create an orthonormal basis for the plane
	-- Find a reference vector not parallel to normal
	local ref = Vector3.new(0, 1, 0)
	if math.abs(n.Y) > 0.9 then
		ref = Vector3.new(1, 0, 0) -- Avoid parallel vectors
	end

	-- Compute two basis vectors u and v in the plane
	local u = n:Cross(ref).Unit
	local v = n:Cross(u) -- Already normalized since n and u are orthonormal

	-- Get 2D coordinates by projecting onto u and v
	local x2d = proj:Dot(u)
	local y2d = proj:Dot(v)

	return Vector2.new(x2d, y2d)
end

--[=[
	@function planeToWorldSpace
	@within VectorUtil

	Converts a 2D vector on a plane to a 3D vector in world space.

	@param vector2 Vector2 -- 2D vector on the plane
	@param normal Vector3 -- Normal vector of the plane
	@param planePos Vector3? -- Position of the plane, if not provided, the origin is assumed (0,0,0)
	@return Vector3 -- 3D vector in world space
]=]
function Util.planeToWorldSpace(vector2: Vector2, normal: Vector3, planePos: Vector3?): Vector3
	-- Normalize the plane's normal
	local n = normal.Unit
	if n.Magnitude == 0 then
		error("Cannot normalize zero vector")
	end

	-- Create an orthonormal basis for the plane
	-- Find a reference vector not parallel to normal
	local ref = Vector3.new(0, 1, 0)
	if math.abs(n.Y) > 0.9 then
		ref = Vector3.new(1, 0, 0) -- Avoid parallel vectors
	end

	-- Compute two basis vectors u and v in the plane
	local u = n:Cross(ref).Unit
	local v = n:Cross(u) -- Already normalized since n and u are orthonormal

	-- Reconstruct 3D vector: x2d * u + y2d * v
	local result = u * vector2.X + v * vector2.Y

	if planePos then
		result += planePos
	end

	return result
end

--[=[
	@function doesPlaneIntersectSphere
	@within VectorUtil

	Returns whether or not a plane intersects a sphere.

	@param planePos Vector3 - Plane position
	@param planeNormal Vector3 - Plane normal
	@param spherePos Vector3 - Sphere position
	@param sphereRadius number - Sphere radius
	@return boolean - Whether the plane intersects the sphere
]=]
function Util.doesPlaneIntersectSphere(
	planePos: Vector3,
	planeNormal: Vector3,
	spherePos: Vector3,
	sphereRadius: number
): boolean
	-- Calculate the distance from sphere center to plane
	local vectorToSphere = spherePos - planePos
	local distance = planeNormal:Dot(vectorToSphere)

	return math.abs(distance) < sphereRadius
end

Util.XY = Vector3.new(1, 1, 0)
Util.XZ = Vector3.new(1, 0, 1)
Util.YZ = Vector3.new(0, 1, 1)
return Util
