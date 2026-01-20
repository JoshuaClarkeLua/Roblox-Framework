-- JCL
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FusionUtil = require(ReplicatedStorage.Interface.Modules.FusionUtil)
local Controller = require(ReplicatedStorage.Modules.Common.Framework.Controller)
local Fusion = require(ReplicatedStorage.Packages.Fusion)

local PriorityQueue = require(ReplicatedStorage.Packages.PriorityQueue)

local DEFAULT_GROUP = "hud"
local SCOPE = Fusion.scoped({
	Value = Fusion.Value,
	Computed = Fusion.Computed,
})
local queuedGroups = {}
local groupQueue = PriorityQueue.new(function(a: number, b: number): boolean
	return a < b
end)
local currentGroup = SCOPE:Value(DEFAULT_GROUP)
local _groupQueueCheck = false

local controller = {}

local function scheduleQueuedGroup(): ()
	if _groupQueueCheck then
		return
	end
	_groupQueueCheck = true
	task.defer(function()
		_groupQueueCheck = false
		local nextGroup = groupQueue:Peek()
		while nextGroup and controller:CanBeVisible(nextGroup) do
			groupQueue:Pop()
			queuedGroups[nextGroup] = nil
			controller:Set(nextGroup)
			nextGroup = groupQueue:Peek()
		end
	end)
end

local function removeQueueGroup(group: string): ()
	if queuedGroups[group] then
		queuedGroups[group] = nil
		groupQueue:Remove(group)
	end
end

function controller:OnInit() end

function controller:Set(group: string): ()
	assert(group ~= nil, "group cannot be nil")
	currentGroup:set(group)
	-- Remove from queue if queued
	removeQueueGroup(group)
	-- Check group queue on next frame
	scheduleQueuedGroup()
end

function controller:Hide(group: string, use: Fusion.Use?): ()
	assert(group ~= nil, "group cannot be nil")
	-- Remove from queue if queued
	removeQueueGroup(group)
	-- Set HUD visible if the hidden group is currently visible
	if FusionUtil.get(currentGroup, use) == group then
		currentGroup:set(DEFAULT_GROUP)
		-- Check group queue on next frame
		scheduleQueuedGroup()
	end
end

function controller:IsVisible(group: string, use: Fusion.Use?): boolean
	assert(group ~= nil, "group cannot be nil")
	return FusionUtil.get(currentGroup, use) == group
end

function controller:CanBeVisible(group: string, use: Fusion.Use?): boolean
	assert(group ~= nil, "group cannot be nil")
	local otherMenu = FusionUtil.get(currentGroup, use)
	return otherMenu == nil or otherMenu == DEFAULT_GROUP or otherMenu == group
end

function controller:Queue(group: string, priority: number?): ()
	assert(group ~= nil, "group cannot be nil")
	-- Ignore if already queued
	if queuedGroups[group] then
		return
	end
	--
	if controller:CanBeVisible(group) then
		controller:Set(group)
	else
		groupQueue:Add(group, priority or 0)
		queuedGroups[group] = true
	end
end

function controller:GetCurrentGroupState(): Fusion.StateObject<string>
	return currentGroup
end

function controller:IsDefaultGroup(use: Fusion.Use?): boolean
	return FusionUtil.get(currentGroup, use) == DEFAULT_GROUP
end

return Controller:new("GuiGroupController", controller)
