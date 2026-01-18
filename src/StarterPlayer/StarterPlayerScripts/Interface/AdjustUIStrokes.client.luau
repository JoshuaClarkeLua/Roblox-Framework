local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)

local NORMAL_SCREEN_X = 1920
local STROKE_RESIZE_BIAS = 0.5
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local SCOPE = FusionUtil.scoped()
local _UISTROKE_NORM_BIAS = SCOPE:Value(1)
local id = coroutine.running()

local function getAdjustedStrokeSize(size: number, use: Fusion.Use?): number
	return size * FusionUtil.get(_UISTROKE_NORM_BIAS, use)
end

local function initStrokeSize(stroke: UIStroke): ()
	if not stroke:GetAttribute("StrokeSize") then
		stroke:SetAttribute("StrokeSize", stroke.Thickness)
	end
end

local function updateStrokeSize(stroke: UIStroke): ()
	local size = stroke:GetAttribute("StrokeSize")
	if not size then
		initStrokeSize(stroke)
		size = stroke:GetAttribute("StrokeSize")
	end
	stroke.Thickness = getAdjustedStrokeSize(size)
end

--[[ Automatic Stroke thickness ]]
--
local function onViewportSizeChanged(vec2: Vector2)
	local m = math.pow(vec2.X / NORMAL_SCREEN_X, STROKE_RESIZE_BIAS)
	_UISTROKE_NORM_BIAS:set(m)
	for _, stroke in ipairs(gui:GetDescendants()) do
		if stroke:IsA("UIStroke") then
			updateStrokeSize(stroke)
		end
	end
end

-- Update UIStroke sizes
local function onDescAdded(inst: Instance): ()
	if inst:IsA("UIStroke") then
		if inst.StrokeSizingMode ~= Enum.StrokeSizingMode.FixedSize then
			return
		end
		initStrokeSize(inst)
		updateStrokeSize(inst)
	end
end
for _, inst in ipairs(gui:GetDescendants()) do
	task.spawn(onDescAdded, inst)
end
gui.DescendantAdded:Connect(onDescAdded)

local conn
local function onCameraAdded(camera: Camera): ()
	task.defer(onViewportSizeChanged, camera.ViewportSize)
	conn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		task.defer(onViewportSizeChanged, camera.ViewportSize)
	end)
end
if workspace.CurrentCamera ~= nil then
	task.spawn(onCameraAdded, workspace.CurrentCamera)
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	if workspace.CurrentCamera ~= nil then
		onCameraAdded(workspace.CurrentCamera)
	end
end)
