local Tweenable = {}
Tweenable.__index = Tweenable

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Imports
local TweenableUtils = require(ReplicatedStorage.Modules.Tweenable.TweenableUtils)
local Promise = require(ReplicatedStorage.Packages.Promise)
local Trove = require(ReplicatedStorage.Packages.Trove)

-- Variables
local tweenables = {}


local function getStepIndexFromDeltaTime(sequence: Sequence, deltaTime: number): number?
	if deltaTime < 0 then
		return 1
	end
	for index, step in ipairs(sequence.Steps) do
		if step.Timestamp > deltaTime then
			return index - 1
		elseif step.Timestamp == deltaTime then
			return index
		end
	end
	return #sequence.Steps
end

local function getPropertyValues(inst: Instance, properties: { [string]: any }): { [string]: any }
	local current = {}
	for property in pairs(properties) do
		current[property] = TweenableUtils.getPropertyRaw(inst, property)
	end
	return current
end

local function stepThroughSequence(inst: Instance, startValues: { [string]: any }, sequence: Sequence, stepIndex: number): { [string]: any }
	local values = startValues
	for index = 1, stepIndex - 1 do
		local step = sequence.Steps[index] :: SequenceStep
		for property, goal in pairs(step.Goals) do
			local value
			if typeof(goal) == "function" then
				value = goal(values[property])
			else
				value = goal
			end
			values[property] = value
			inst[property] = value
		end
	end
	return values
end

function Tweenable.new(inst: Instance): ()
	local self = setmetatable({}, Tweenable)
	self.Instance = inst
	self.Trove = Trove.new()
	local tweenFolder = self.Trove:Add(Instance.new("Folder"))
	tweenFolder.Name = "Tweens"
	tweenFolder.Parent = self.Instance
	self.TweenFolder = tweenFolder
	tweenables[self.Instance] = self
	self.Instance:AddTag("Tweenable")
	return self
end
export type Tweenable = typeof(Tweenable.new(...))

function Tweenable.get(inst: Instance): Tweenable?
	return tweenables[inst]
end

function Tweenable.sequenceStep(goals: { [string]: any }, tweenInfo: TweenInfo?)
	return {
		Goals = goals,
		TweenInfo = tweenInfo,
		Timestamp = 0,
	}
end
export type SequenceStep = typeof(Tweenable.sequenceStep(...))

function Tweenable.sequence(steps: { SequenceStep })
	local sequence = {}
	sequence.Steps = steps
	local totalLength = 0
	for _, step in ipairs(steps) do
		step.Timestamp = totalLength
		totalLength += TweenableUtils.getTweenLength(step.TweenInfo)
	end
	sequence.Length = totalLength
	return sequence
end
export type Sequence = typeof(Tweenable.sequence(...))

function Tweenable:Destroy(): ()
	self.Instance:RemoveTag("Tweenable")
	tweenables[self.Instance] = nil
	self.Trove:Destroy()
end

function Tweenable:_TweenProperty(property: string, goal: any, TweenInfo: TweenInfo, startT: number)
	-- Get start value
	local success, start = pcall(function()
		return TweenableUtils.getPropertyRaw(self.Instance, property)
	end)
	if not success then
		error(`Instance '{self.Instance:GetFullName()}' does not have property '{property}'`)
	end
	-- validate goal
	local t = typeof(start)
	if typeof(goal) ~= t then
		error(`Invalid Goal: expected '{t}', got '{typeof(goal)}'`)
	end

	local old = self.TweenFolder:FindFirstChild(property)
	if old then
		old:Destroy()
	end

	-- Setup value instance
	local propertyFolder = Instance.new("Folder")
	propertyFolder.Name = property

	-- tween info
	propertyFolder:SetAttribute("StartValue", start)
	propertyFolder:SetAttribute("GoalValue", goal)
	propertyFolder:SetAttribute("Time", TweenInfo.Time)
	propertyFolder:SetAttribute("DelayTime", TweenInfo.DelayTime)
	propertyFolder:SetAttribute("EasingStyle", TweenInfo.EasingStyle.Value)
	propertyFolder:SetAttribute("EasingDirection", TweenInfo.EasingDirection.Value)
	propertyFolder:SetAttribute("Reverses", TweenInfo.Reverses)
	propertyFolder:SetAttribute("RepeatCount", TweenInfo.RepeatCount)

	-- replication info
	propertyFolder:SetAttribute("__StartTime", startT)

	propertyFolder.Parent = self.TweenFolder
	return propertyFolder
end

function Tweenable:Play(goals: { [string]: any | (value: any) -> any }, tweenInfo: TweenInfo?, startTime: number?): Promise.PromiseAny
	local t = workspace:GetServerTimeNow()
	local startT = startTime or t
	local _tweenInfo = tweenInfo or TweenInfo.new()
	local length = TweenableUtils.getTweenLength(_tweenInfo)
	local stopT = startT + length
	local startValues = getPropertyValues(self.Instance, goals)

	local _goals = {}
	for property, value in pairs(goals) do
		if typeof(value) == "function" then
			_goals[property] = value(startValues[property])
		else
			_goals[property] = value
		end
	end

	local trove
	local p
	if t >= stopT then
		p = Promise.resolve()
	else
		local delayTime = stopT - t
		p = self.Trove:AddPromise(Promise.delay(delayTime))
		trove = Trove.new()
		local folders = {}
		for property, goal in pairs(_goals) do
			local folder = self:_TweenProperty(property, goal, _tweenInfo, startT)
			trove:Add(folder.AncestryChanged:Connect(function()
				if not folder:IsDescendantOf(workspace) and p:getStatus() == "Started" then
					p:cancel()
				end
			end))
			folders[property] = trove:Add(folder)
		end
	end
	return p:finallyCall(function()
		for property, value in pairs(_goals) do
			TweenableUtils.setProperty(self.Instance, property, value)
		end
		if trove then
			trove:Destroy()
		end
	end)
end

function Tweenable:StopAll(): ()
	self.TweenFolder:ClearAllChildren()
end

function Tweenable:GetProperty(property: string): any
	return TweenableUtils.getProperty(self.Instance, property, self.TweenFolder)
end

function Tweenable:PlaySequence(sequence: Sequence, startTime: number?): Promise.PromiseAny
	local t = workspace:GetServerTimeNow()
	local startT = startTime or t
	local length = sequence.Length
	local stopT = startT + length

	local deltaTime = t - startT
	local startValues = getPropertyValues(self.Instance, sequence.Steps[1].Goals)
	local startIndex = getStepIndexFromDeltaTime(sequence, deltaTime)
	local p
	if startIndex > 1 then
		startValues = stepThroughSequence(self.Instance, startValues, sequence, startIndex)
	end
	if t >= stopT then
		local step = sequence.Steps[startIndex]
		for property, value in pairs(step.Goals) do
			if typeof(value) == "function" then
				value = value(startValues[property])
			end
			TweenableUtils.setProperty(self.Instance, property, value)
		end
		return Promise.resolve()
	end

	-- apply start values
	for property, value in pairs(startValues) do
		TweenableUtils.setProperty(self.Instance, property, value)
	end

	local stepPromise = Promise.new(function(resolve,_,cancel)
		local promise
		cancel(function()
			if promise and promise:getStatus() == "Started" then
				promise:cancel()
			end
		end)
		local step
		for index = startIndex, #sequence.Steps do
			step = sequence.Steps[index]
			local stepStartT = startT + step.Timestamp
			promise = self:Play(step.Goals, step.TweenInfo, stepStartT):catch(warn)
			local success, err = promise:await()
			if not success and err then
				warn(success, err)
			end
		end
		resolve()
	end):catch(warn)
	return self.Trove:AddPromise(stepPromise)
end

function Tweenable:PlaySequences(sequences: { Sequence }, startTime: number?): Promise.PromiseAny
	local startT = startTime or workspace:GetServerTimeNow()
	local promises = {}
	for _, sequence in ipairs(sequences) do
		local promise = self:PlaySequence(sequence, startT)
		table.insert(promises, promise)
	end
	return self.Trove:AddPromise(Promise.allSettled(promises))
end

return Tweenable
