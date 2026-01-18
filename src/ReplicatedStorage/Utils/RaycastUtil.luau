local Util = {}

-- Types
export type ScreenRayProps = {
	Depth: number?,
	Distance: number?,
	IgnoreInsets: boolean?,
}
export type ScreenHitProps = {
	Depth: number?,
	Distance: number?,
	IgnoreInsets: boolean?,
	RaycastParams: RaycastParams?,
	CastFunction: ((origin: Vector3, direction: Vector3) -> RaycastResult?)?,
}
export type RaycastParamsProps = {
	FilterType: Enum.RaycastFilterType?,
	FilterDescendantsInstances: { Instance }?,
	CollisionGroup: string?,
	IgnoreWater: boolean?,
	RespectCanCollide: boolean?,
	BruteForceAllSlow: boolean?,
}

--export type RaycastResult = {
--	Distance: number,
--	Instance: Instance?,
--	Material: Enum.Material,
--	Position: Vector3,
--	Normal: Vector3,
--}

local function _getScreenHit(x: number, y: number, props: ScreenHitProps): RaycastResult?
	props.Distance = props.Distance or 1024
	local ray = Util.screenPointToRay(x, y, props)
	local hit = props.CastFunction and props.CastFunction(ray.Origin, ray.Direction * props.Distance) or workspace:Raycast(ray.Origin, ray.Direction * props.Distance, props.RaycastParams)
	if hit then
		return hit
	end
	--return {
	--	Distance = props.Distance,
	--	Instance = nil,
	--	Material = Enum.Material.Air,
	--	Position = ray.Origin + ray.Direction * props.Distance,
	--	Normal = -ray.Direction,
	--}
	return
end

function Util.screenPointToRay(x: number, y: number, props: ScreenRayProps): Ray
	local camera = workspace.CurrentCamera
	if props.IgnoreInsets ~= false then
		return camera:ViewportPointToRay(x, y, props.Depth)
	else
		return camera:ScreenPointToRay(x, y, props.Depth)
	end
end

function Util.getScreenCenterRay(props: ScreenRayProps): Ray
	return Util.screenPointToRay(workspace.CurrentCamera.ViewportSize.X / 2, workspace.CurrentCamera.ViewportSize.Y / 2, props)
end

function Util.getScreenCenterRayFromFocus(props: ScreenRayProps): Ray
	local camera = workspace.CurrentCamera
	local focus = camera.Focus.Position
	local camPos = camera.CFrame.Position
	local camToFocus = focus - camPos
	local depth = camToFocus.Magnitude
	local _props = props or {}
	_props.Depth = depth
	return Util.getScreenCenterRay(_props)
end

function Util.raycastParams(props: RaycastParamsProps): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = props.FilterType or Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = props.FilterDescendantsInstances or {}
	params.CollisionGroup = props.CollisionGroup or "Default"
	params.IgnoreWater = props.IgnoreWater or true
	params.RespectCanCollide = props.RespectCanCollide or false
	params.BruteForceAllSlow = props.BruteForceAllSlow or false
	return params
end

function Util.getScreenHit(x: number, y: number, props: ScreenHitProps?): RaycastResult?
	return _getScreenHit(x, y, props or {})
end

function Util.getScreenCenterHit(props: ScreenHitProps?): RaycastResult?
	return Util.getScreenHit(workspace.CurrentCamera.ViewportSize.X / 2, workspace.CurrentCamera.ViewportSize.Y / 2, props)
end

function Util.getScreenCenterHitFromFocus(props: ScreenHitProps?): RaycastResult?
	local camera = workspace.CurrentCamera
	local focus = camera.Focus.Position
	local camPos = camera.CFrame.Position
	local camToFocus = focus - camPos
	local depth = camToFocus.Magnitude
	local _props = props or {}
	_props.Depth = depth
	return Util.getScreenCenterHit(_props)
end

return Util