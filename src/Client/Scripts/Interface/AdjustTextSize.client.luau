--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Trove = require(ReplicatedStorage.Packages.Trove)

-- Variables
local RESIZE_BIAS = 1
local DEFAULT_SCREEN_X = 1920
--

local Comp = {}
export type Comp = typeof(setmetatable(Comp, {
	__index = Component.new(...),
}))
Comp = Component.new({
	Tag = "AdjustTextSize",
	Ancestors = { Players.LocalPlayer },
})

function Comp.Construct(self: Comp)
	local camera = workspace.CurrentCamera
	if not camera then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
		camera = workspace.CurrentCamera
		if not camera then
			error("No camera found")
		end
	end
	
	local trove = Trove.new()
	self.Trove = trove
	local scope = Fusion.scoped(Fusion)
	trove:Add(function()
		scope:doCleanup()
	end)
	local label = self.Instance

	label:SetAttribute("__DEFAULT_SIZE", label.TextSize)

	local function update(): ()
		local defaultSize = label:GetAttribute("__DEFAULT_SIZE")
		if typeof(defaultSize) ~= "number" then
			error(`Invalid Attribute '__DEFAULT_SIZE': number expected, got '{typeof(defaultSize)}'`)
		end
		local cam = camera
		local vps = cam.ViewportSize
		--local m = math.sqrt(math.pow(vps.X / DEFAULT_SCREEN_X, RESIZE_BIAS))
		local m = math.pow(vps.X / DEFAULT_SCREEN_X, RESIZE_BIAS)
		label.TextSize = defaultSize * m
	end

	trove:Add(camera:GetPropertyChangedSignal("ViewportSize"):Connect(update))
	trove:Add(label:GetAttributeChangedSignal("__DEFAULT_SIZE"):Connect(update))
end

function Comp.Stop(self: Comp)
	self.Trove:Destroy()
end