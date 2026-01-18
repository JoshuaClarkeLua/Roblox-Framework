local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(script.Parent.Parent)


local scope = FusionUtil.scoped()
local vps = scope:Value(Vector2.one) :: FusionUtil.Value<Vector2>

local function update(): ()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local size = camera.ViewportSize
	if size.Magnitude == 0 then return end
	vps:set(size)
end

local conn
local function updateCamera(): ()
	if conn then
		conn:Disconnect()
	end
	local camera = workspace.CurrentCamera
	if camera then
		update()
		conn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end
end

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(updateCamera)
updateCamera()

return scope:Computed(function(use, scope)
	return use(vps)
end) :: Fusion.Computed<Vector2>
