local VectorUtil = require(script.Parent.VectorUtil)


export type VoxelArray<T> = {
	Size: Vector3;
	[number]: {
		[number]: {
			[number]: T
		}
	}
}
export type VoxelMaterialArray = VoxelArray<Enum.Material>
export type VoxelOccupancyArray = VoxelArray<number>

export type VoxelChannelArray<T> = {
	[number]: {
		[number]: {
			[number]: T
		}
	}
}
export type VoxelChannels = {
	Size: Vector3,
	SolidMaterial: VoxelChannelArray<Enum.Material>,
	SolidOccupancy: VoxelChannelArray<number>,
	LiquidOccupancy: VoxelChannelArray<number>,
}
export type VoxelData = {
	SolidMaterial: Enum.Material,
	SolidOccupancy: number,
	LiquidOccupancy: number,
}

local Terrain = workspace.Terrain
local RESOLUTION = 4
local CELL_SIZE = Vector3.one * RESOLUTION

--[=[
	@class VoxelUtil
	A utility class for working with Terrain voxels.
]=]
local module = {}

local function isVoxelFullyInBox(voxelCenter: Vector3, voxelSize: Vector3, boxCenter: Vector3, boxSize: Vector3): boolean
    -- Calculate min and max corners of the voxel
    local voxelHalfSize = voxelSize / 2
    local voxelMin = voxelCenter - voxelHalfSize
    local voxelMax = voxelCenter + voxelHalfSize

    -- Calculate min and max corners of the box
    local boxHalfSize = boxSize / 2
    local boxMin = boxCenter - boxHalfSize
    local boxMax = boxCenter + boxHalfSize

    -- Check if voxel is fully inside: voxelMin >= boxMin and voxelMax <= boxMax for all axes
    local fullyInsideX = voxelMin.X >= boxMin.X and voxelMax.X <= boxMax.X
    local fullyInsideY = voxelMin.Y >= boxMin.Y and voxelMax.Y <= boxMax.Y
    local fullyInsideZ = voxelMin.Z >= boxMin.Z and voxelMax.Z <= boxMax.Z

    return fullyInsideX and fullyInsideY and fullyInsideZ
end

local function isVoxelPartiallyInBox(voxelCenter: Vector3, voxelSize: Vector3, boxCenter: Vector3, boxSize: Vector3): boolean
    -- Calculate min and max corners of the voxel
    local voxelHalfSize = voxelSize / 2
    local voxelMin = voxelCenter - voxelHalfSize
    local voxelMax = voxelCenter + voxelHalfSize

    -- Calculate min and max corners of the box
    local boxHalfSize = boxSize / 2
    local boxMin = boxCenter - boxHalfSize
    local boxMax = boxCenter + boxHalfSize

    -- Check for intersection: two AABBs intersect if they overlap in all three axes (X, Y, Z)
    local intersectsX = voxelMin.X <= boxMax.X and voxelMax.X >= boxMin.X
    local intersectsY = voxelMin.Y <= boxMax.Y and voxelMax.Y >= boxMin.Y
    local intersectsZ = voxelMin.Z <= boxMax.Z and voxelMax.Z >= boxMin.Z

    -- Return true if the boxes intersect (partial or full overlap)
    return intersectsX and intersectsY and intersectsZ
end

local function getVoxelPercentageInBox(voxelCenter: Vector3, voxelSize: Vector3, boxCenter: Vector3, boxSize: Vector3): number
    -- Calculate min and max corners of the voxel
    local voxelHalfSize = voxelSize / 2
    local voxelMin = voxelCenter - voxelHalfSize
    local voxelMax = voxelCenter + voxelHalfSize

    -- Calculate min and max corners of the box
    local boxHalfSize = boxSize / 2
    local boxMin = boxCenter - boxHalfSize
    local boxMax = boxCenter + boxHalfSize

    -- Find intersection AABB
    local intersectionMin = Vector3.new(
        math.max(voxelMin.X, boxMin.X),
        math.max(voxelMin.Y, boxMin.Y),
        math.max(voxelMin.Z, boxMin.Z)
    )
    local intersectionMax = Vector3.new(
        math.min(voxelMax.X, boxMax.X),
        math.min(voxelMax.Y, boxMax.Y),
        math.min(voxelMax.Z, boxMax.Z)
    )

    -- Check if intersection is valid (non-empty)
    if intersectionMin.X >= intersectionMax.X or
       intersectionMin.Y >= intersectionMax.Y or
       intersectionMin.Z >= intersectionMax.Z then
        return 0 -- No intersection
    end

    -- Calculate intersection volume
    local intersectionSize = intersectionMax - intersectionMin
    local intersectionVolume = intersectionSize.X * intersectionSize.Y * intersectionSize.Z

    -- Calculate voxel volume
    local voxelVolume = voxelSize.X * voxelSize.Y * voxelSize.Z

    -- Return percentage
    return intersectionVolume / voxelVolume
end

--[=[
	@function getRegion
	@within VoxelUtil

	Creates a region from an origin and size.

	@param origin Vector3 -- The origin of the region
	@param size Vector3 -- The size of the region
	@return Region3 -- The region
]=]
function module.getRegion(origin: Vector3, size: Vector3, padding: number?): Region3
	local PADDING = Vector3.zero
	if padding then
		PADDING = Vector3.one * RESOLUTION * padding
	end
	local min, max = origin - size / 2, origin + size / 2
	min = VectorUtil.floor(min / RESOLUTION) * RESOLUTION - PADDING
	max = VectorUtil.ceil(max / RESOLUTION) * RESOLUTION + PADDING
	local region = Region3.new(min, max)
	-- local p = Debug.drawPart(CFrame.new(min:Lerp(max, 0.5)), max - min, true)
	-- p.Locked = true
	-- p.Color = Color3.new(0,0,1)
	-- p.Transparency = .98
	return region
end

function module.cellRegionToWorldPos(region: Region3, x: number, y: number, z: number): Vector3
	local cf = region.CFrame
	local pos = Terrain:CellCornerToWorld(x - 1, y - 1, z - 1) - region.Size/2 + Vector3.one * RESOLUTION / 2
	return cf:PointToWorldSpace(pos)
end

--[=[
	@function iterVoxelArray
	@within VoxelUtil

	Iterates over and calls the callback for each voxel in the array.
	To stop the iteration early, return true from the callback.

	@param array VoxelArray<T> -- The array to iterate over
	@param callback (x: number, y: number, z: number, value: T) -> boolean -- The callback to call for each voxel
]=]
function module.iterVoxelArray<T>(array: VoxelArray<T>, callback: (x: number, y: number, z: number, value: T) -> boolean): ()
	local size = array.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				local doBreak = callback(x, y, z, array[x][y][z])
				if doBreak then
					break
				end
			end
		end
	end
end

--[=[
	@function iterVoxelChannels
	@within VoxelUtil

	Iterates over and calls the callback for each voxel in the channels.
	To stop the iteration early, return true from the callback.

	@param channels VoxelChannels -- The channels to iterate over
	@param callback (x: number, y: number, z: number, data: VoxelData) -> boolean -- The callback to call for each voxel
]=]
function module.iterVoxelChannels(channels: VoxelChannels, callback: (x: number, y: number, z: number, data: VoxelData) -> boolean): ()
	local size = channels.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				local SolidMaterial, SolidOccupancy, LiquidOccupancy
				if channels.SolidMaterial then
					SolidMaterial = channels.SolidMaterial[x][y][z]
				end
				if channels.SolidOccupancy then
					SolidOccupancy = channels.SolidOccupancy[x][y][z]
				end
				if channels.LiquidOccupancy then
					LiquidOccupancy = channels.LiquidOccupancy[x][y][z]
				end
				local doBreak = callback(x, y, z, {
					SolidMaterial = SolidMaterial,
					SolidOccupancy = SolidOccupancy,
					LiquidOccupancy = LiquidOccupancy,
				})
				if doBreak then
					break
				end
			end
		end
	end
end

function module.isBoxEmpty(origin: Vector3, size: Vector3): boolean
	local region = module.getRegion(origin, size)
	local _, occupancy = Terrain:ReadVoxels(region, RESOLUTION)
	local empty = true
	--[[ local part = Debug.drawPart(CFrame.new(origin), size, true)
	part.Color = Color3.new(0,1,0)
	part.Transparency = .98 ]]
	module.iterVoxelArray(occupancy :: VoxelArray<number>, function(x, y, z, p)
		--[[ local part = Debug.drawPart(CFrame.new(module.cellRegionToWorldPos(region, x, y, z)), Vector3.one * RESOLUTION, true)
		part.Color = Color3.new(0,0,1)
		part.Transparency = .98 ]]
		-- Return if the voxel is not occupied
		if p == 0 then
			return
		end
		local center = module.cellRegionToWorldPos(region, x, y, z)
		local _p = getVoxelPercentageInBox(center, CELL_SIZE, origin, size)
		--
		--[[ part.Locked = true
		part.Color = Color3.new(_p,0,1 - _p)
		part.Transparency = .98 ]]
		--
		local max = math.min(.1, (1 - p)/4)
		if _p < .01 then
			return
		elseif _p > max then
			empty = false
			return true
		end
		return
	end)
	return empty
end

module.RESOLUTION = RESOLUTION
return module