--[[
    Written by @iGottic

    This module returns a single function used to play a visual effect in runtime created by Effect Designer Suite.
    You can pass in a bin of effect objects or a single effect object.
    An effect object can be a module, a particle emitter, a sound, or etc supported by Effect Designer Suite.
    
    Returns the total duration of the effect as a number.

    API:
        PlayEffect : (bin : Instance) -> number
    
    Example:
        local PlayEffect = require(ReplicatedStorage.Modules.PlayEffect)
        local EmitDuration = PlayEffect(EffectAttachment)
--]]
local module = {}

-- Services
local TweenService = game:GetService("TweenService")

-- Imports
local Bezier = require(script.Parent.Bezier)

-- Variables
local ActiveTasks = {}

-- Get time from tween info
local function GetTimeFromTweenInfo(time: number, delayTime: number, reverses: boolean, repeatCount: number)
	local duration = time
	local Delay = delayTime

	if reverses then
		duration *= 2
	end

	if repeatCount > 0 then
		duration *= (repeatCount + 1)
	end

	return duration + Delay
end

-- Function to animate tweens
local function AnimateTween(parentAttachment : Attachment)
	local Mover = parentAttachment:FindFirstChild("Mover")

	if not Mover then
		return
	end

	local Origin = parentAttachment:FindFirstChild("Origin")

	if not Origin then
		return
	end

	local Target = parentAttachment:FindFirstChild("Target")

	if not Target then
		return
	end

	local AnimationIndicator = parentAttachment:FindFirstChild("AnimationIndicator")

	if not AnimationIndicator then
		return
	end

	local TweenStyle = TweenInfo.new(
		AnimationIndicator.Duration.Value,
		Enum.EasingStyle[AnimationIndicator.TweenStyle.Value],
		Enum.EasingDirection[AnimationIndicator.TweenDirection.Value],
		AnimationIndicator.RepeatCount.Value,
		AnimationIndicator.Reverses.Value,
		AnimationIndicator.DelayTime.Value
	)

	local Tween = TweenService:Create(Mover, TweenStyle, {
		CFrame = Target.CFrame
	})

	Mover.CFrame = Origin.CFrame
	Tween:Play()

	return GetTimeFromTweenInfo(TweenStyle.Time, TweenStyle.DelayTime, TweenStyle.Reverses, TweenStyle.RepeatCount)
end

-- Function to animate bezier tweens
local function AnimateBezier(parentAttachment : Attachment)
	local Mover = parentAttachment:FindFirstChild("Mover")

	if not Mover then
		return
	end

	local Origin = parentAttachment:FindFirstChild("Origin")

	if not Origin then
		return
	end

	local Target = parentAttachment:FindFirstChild("Target")

	if not Target then
		return
	end

	local Midpoints = {parentAttachment:FindFirstChild("Midpoint")}

	for _, Midpoint in parentAttachment:GetChildren() do
		if not Midpoint:IsA("Attachment") then
			continue
		end

		local MidpointIndex = Midpoint.Name:gsub("Midpoint", "")

		if MidpointIndex and tonumber(MidpointIndex) then
			Midpoints[tonumber(MidpointIndex)] = Midpoint
		end
	end

	local AnimationIndicator = parentAttachment:FindFirstChild("AnimationIndicator")

	if not AnimationIndicator then
		return
	end

	local Positions = {}

	table.insert(Positions, Origin.WorldPosition)

	for _, Midpoint in Midpoints do
		table.insert(Positions, Midpoint.WorldPosition)
	end

	table.insert(Positions, Target.WorldPosition)

	local BezierCurve = Bezier.new(unpack(Positions))

	local TweenStyle = TweenInfo.new(
		AnimationIndicator.Duration.Value,
		Enum.EasingStyle[AnimationIndicator.TweenStyle.Value],
		Enum.EasingDirection[AnimationIndicator.TweenDirection.Value],
		AnimationIndicator.RepeatCount.Value,
		AnimationIndicator.Reverses.Value,
		AnimationIndicator.DelayTime.Value
	)

	if Mover:FindFirstChild("ReferenceValue") then
		Mover:FindFirstChild("ReferenceValue"):Destroy()
	end

	local ReferenceValue = Instance.new("NumberValue")
	ReferenceValue.Value = 0
	ReferenceValue.Name = "ReferenceValue"
	ReferenceValue.Parent = Mover

	local Tween = TweenService:Create(ReferenceValue, TweenStyle, {
		Value = 1
	})

	Tween.Completed:Connect(function()
		ReferenceValue:Destroy()
	end)

	ReferenceValue.Changed:Connect(function()
		local Position = BezierCurve:CalculatePositionAt(ReferenceValue.Value)
		Mover.WorldPosition = Position
	end)

	--Debris:AddItem(ReferenceValue, GetTimeFromTweenInfo(TweenStyle))
	Mover.CFrame = Origin.CFrame
	Tween:Play()

	return GetTimeFromTweenInfo(TweenStyle.Time, TweenStyle.DelayTime, TweenStyle.Reverses, TweenStyle.RepeatCount)
end

-- Actually plays the effect
local function PlayEffect(this : Instance, bin : Instance) : number?
	local totalDuration = nil
	local widgetParentPayload = nil

	if this:IsA("ModuleScript") then
		local Duplicate = this:Clone()
		Duplicate.Parent = script

		local Module = require(Duplicate)

		if typeof(Module) ~= "table" then
			return
		end

		if not Module.Identifier or Module.Identifier ~= "VISUAL_EFFECT" then
			return
		end

		if not Module.Callback then
			warn(`No callback found in {this:GetFullName()}`)
			return
		end

		if not Module.Cleanup then
			warn(`No cleanup found in {this:GetFullName()}`)
			return
		end

		if not Module.Lifetime then
			warn(`No lifetime found in {this:GetFullName()}`)
			return
		end

		task.delay(this:GetAttribute("EmitDelay") or 0, function()
			Module.Callback(this.Parent)

			task.delay(Module.Lifetime, function()
				local Success, Error = pcall(function()
					Module.Cleanup(this.Parent)
				end)

				if not Success then
					warn(Error)
				end

				Duplicate:Destroy()
			end)
		end)

		totalDuration = Module.Lifetime + (this:GetAttribute("EmitDelay") or 0)
	elseif this:IsA("ParticleEmitter") then
		-- disabled
	elseif this:IsA("Sound") then
		-- disabled
	elseif this:IsA("Trail") then
		this.Enabled = false

		table.insert(ActiveTasks[bin], task.delay(this:GetAttribute("EmitDelay") or 0, function()
			this.Enabled = true

			table.insert(ActiveTasks[bin], task.delay(this:GetAttribute("EmitDuration") or 0, function()
				this.Enabled = false
			end))
		end))

		totalDuration = (this:GetAttribute("EmitDuration") or 0) + (this:GetAttribute("EmitDelay") or 0)
	elseif this:IsA("StringValue") and this.Name == "AnimationIndicator" then
		if this.Value == "Tween" then
			totalDuration = AnimateTween(this.Parent)
		elseif this.Value == "Bezier" then
			totalDuration = AnimateBezier(this.Parent)
		end
	end

	return totalDuration, widgetParentPayload
end

local function getTweenDuration(inst: Instance): number
	local AnimationIndicator = inst:FindFirstChild("AnimationIndicator")
	if not AnimationIndicator then
		return 0
	end

	local time = AnimationIndicator.Duration.Value
	local repeatCount = AnimationIndicator.RepeatCount.Value
	local reverses = AnimationIndicator.Reverses.Value
	local delayTime = AnimationIndicator.DelayTime.Valu

	return GetTimeFromTweenInfo(time, delayTime, reverses, repeatCount)
end

local function getDuration(this : Instance, bin : Instance) : number?
	local totalDuration = nil

	if this:IsA("ModuleScript") then
		local Duplicate = this:Clone()
		Duplicate.Parent = script
		local Module = require(Duplicate)
		totalDuration = Module.Lifetime + (this:GetAttribute("EmitDelay") or 0)
	elseif this:IsA("ParticleEmitter") then
		-- disabled
	elseif this:IsA("Sound") then
		-- disabled
	elseif this:IsA("Trail") then
		totalDuration = (this:GetAttribute("EmitDuration") or 0) + (this:GetAttribute("EmitDelay") or 0)
	elseif this:IsA("StringValue") and this.Name == "AnimationIndicator" then
		if this.Value == "Tween" then
			totalDuration = getTweenDuration(this.Parent)
		elseif this.Value == "Bezier" then
			totalDuration = getTweenDuration(this.Parent)
		end
	end

	return totalDuration
end

function module.getDuration(bin: Instance, ignoreAllDescendants: boolean?): number
	local maxTime = getDuration(bin, bin)
	maxTime = maxTime or 0

	if not ignoreAllDescendants then
		for _, this: Instance in pairs(bin:GetDescendants()) do
			if not this:IsDescendantOf(workspace) then
				continue
			end

			local duration = getDuration(this, bin)

			maxTime = math.max(maxTime, duration or 0)
		end
	end

	return maxTime
end

function module.play(bin : Instance, ignoreAllDescendants : boolean?) : number
	if ActiveTasks[bin] then
		for _, Task in ActiveTasks[bin] do
			task.cancel(Task)
		end
	end

	ActiveTasks[bin] = {}

	local maxTime, binWidgetParentPayload = PlayEffect(bin, bin)
	local widgetParentPayload = {binWidgetParentPayload}
	maxTime = maxTime or 0

	if not ignoreAllDescendants then
		for _, this : Instance in bin:GetDescendants() do
			if not this:IsDescendantOf(workspace) then
				continue
			end

			local duration, thisWidgetParentPayload = PlayEffect(this, bin)

			if thisWidgetParentPayload then
				table.insert(widgetParentPayload, thisWidgetParentPayload)
			end

			duration = duration or 0
			maxTime = math.max(maxTime, duration)
		end
	end

	table.insert(ActiveTasks[bin], task.delay(maxTime, function()
		ActiveTasks[bin] = nil
	end))

	return maxTime, widgetParentPayload
end

return module