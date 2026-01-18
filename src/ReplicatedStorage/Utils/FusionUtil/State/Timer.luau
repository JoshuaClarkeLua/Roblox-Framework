local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage.Packages.Fusion)

type FusionScope = Fusion.Scope<typeof(Fusion)>

return function(scope: FusionScope)
	return function(props: {
		frequency: number?,
		isActive: ((use: Fusion.Use, timer: number) -> boolean)?,
		timeFn: (() -> number)?,
		updateFn: ((use: Fusion.Use, scope: FusionScope, currentTime: number) -> number)?,
	})
		local timeFn = props.timeFn or os.clock
		local freq = props.frequency or 0
		local _start = timeFn()
		local updateFn = props.updateFn or function()
			return timeFn() - _start
		end
		local timeVal = scope:Value(timeFn())
		local timerValue = scope:Computed(function(use, scope)
			local val = updateFn(use, scope, use(timeVal))
			return val
		end)
		local started = scope:Computed(function(use, scope)
			return if props.isActive then props.isActive(use, use(timerValue)) else true
		end)

		local conn
		local function update(): ()
			if conn then
				return
			end
			if props.isActive and not props.isActive(scope.peek, scope.peek(timerValue)) then
				return
			end
			local nextUpdate = 0
			conn = RunService.PostSimulation:Connect(function()
				local started = Fusion.peek(started)
				local t = timeFn()
				if t < nextUpdate and started then return end
				timeVal:set(t)
				if not started then
					conn:Disconnect()
					conn = nil
					return
				end
				nextUpdate = t + freq
				return
			end)
		end
		scope:Observer(started):onBind(update)
		table.insert(scope, function()
			if conn then
				conn:Disconnect()
				conn = nil
			end
		end)

		return timerValue, started
	end
end