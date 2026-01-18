--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)
local Trove = require(ReplicatedStorage.Packages.Trove)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local ViewportSize = require(ReplicatedStorage.Utils.FusionUtil.Layout.ViewportSize)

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
	local trove = Trove.new()
	self.Trove = trove
	local scope = trove:Add(FusionUtil.scoped())
	local label = self.Instance

	label:SetAttribute("__DEFAULT_SIZE", label.TextSize)

	local function update(): ()
		local defaultSize = label:GetAttribute("__DEFAULT_SIZE")
		if typeof(defaultSize) ~= "number" then
			error(`Invalid Attribute '__DEFAULT_SIZE': number expected, got '{typeof(defaultSize)}'`)
		end
		local cam = workspace.CurrentCamera
		local vps = cam.ViewportSize
		--local m = math.sqrt(math.pow(vps.X / DEFAULT_SCREEN_X, RESIZE_BIAS))
		local m = math.pow(vps.X / DEFAULT_SCREEN_X, RESIZE_BIAS)
		label.TextSize = defaultSize * m
	end

	scope:Observer(ViewportSize):onBind(update)
	label:GetAttributeChangedSignal("__DEFAULT_SIZE"):Connect(update)
end

function Comp.Stop(self: Comp)
	self.Trove:Destroy()
end