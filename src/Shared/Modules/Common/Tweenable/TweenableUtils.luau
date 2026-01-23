local TweenService = game:GetService("TweenService")
local TweenableUtils = {}

function TweenableUtils.getTweenLength(tweenInfo: TweenInfo)
	local t = tweenInfo.Time
	local d = tweenInfo.DelayTime
	return (t * (tweenInfo.Reverses and 2 or 1) + d) * (tweenInfo.RepeatCount + 1)
end

function TweenableUtils.getTweenAlpha(
	startTime: number,
	currentTime: number,
	Time: number,
	DelayTime: number,
	RepeatCount: number,
	Reverses: boolean
): number
	local runDuration = Time * (Reverses and 2 or 1) + DelayTime
	local runCount = math.max(0, math.floor((currentTime - startTime) / runDuration))
	if runCount > RepeatCount then
		return Reverses and 0 or 1
	end
	local currentRunTime = currentTime - startTime - runDuration * runCount - DelayTime
	if currentRunTime <= 0 then
		return 0
	end
	local alpha = currentRunTime / Time
	if alpha > 1 then
		alpha = 1 - alpha + 1
	end
	return alpha
end

function TweenableUtils.interpolate<V>(start: V, goal: V, alpha: number): V
	local t = typeof(start)
	if t == 'number' then
		return start + (goal - start) * alpha
	else
		local success, fn = pcall(function()
			return start.Lerp
		end)
		if success then
			return fn(start, goal, alpha)
		end
	end
	error(`Cannot interpolate {typeof(start)}`)
end

function TweenableUtils.getPropertyRaw(instance: Instance, property: string): any
	if instance:IsA("Model") then
		if property == "CFrame" then
			return instance:GetPivot()
		elseif property == "Size" then
			return instance:GetScale()
		end
	end
	return (instance :: any)[property]
end

function TweenableUtils.getProperty(instance: Instance, property: string, tweensFolder: Folder): any
	local tween = tweensFolder:FindFirstChild(property)
	if not tween then
		return TweenableUtils.getPropertyRaw(instance, property)
	end
	local start = tween:GetAttribute("StartValue")
	local goal = tween:GetAttribute("GoalValue")
	local currentTime = workspace:GetServerTimeNow()
	local startTime = tween:GetAttribute("__StartTime")
	local Time = tween:GetAttribute("Time")
	local DelayTime = tween:GetAttribute("DelayTime")
	local EasingStyle = tween:GetAttribute("EasingStyle")
	local EasingDirection = tween:GetAttribute("EasingDirection")
	local Reverses = tween:GetAttribute("Reverses")
	local RepeatCount = tween:GetAttribute("RepeatCount")
	local a = TweenableUtils.getTweenAlpha(startTime, currentTime, Time, DelayTime, RepeatCount, Reverses)
	local p = TweenService:GetValue(a, EasingStyle, EasingDirection)
	return TweenableUtils.interpolate(start, goal, p)
end

function TweenableUtils.setProperty(instance: Instance, property: string, value: any): ()
	if instance:IsA("Model") then
		if property == "CFrame" then
			instance:PivotTo(value)
		elseif property == "Size" then
			instance:ScaleTo(value)
		end
	else
		instance[property] = value
	end
end

return TweenableUtils
