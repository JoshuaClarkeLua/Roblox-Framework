local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Promise = require(ReplicatedStorage.Packages.Promise)
local paramAssert = require(ReplicatedStorage.Utils.Util.paramAssert)

export type Value<T> = Fusion.Value<T, any>
export type TableAny = { [any]: any }
export type ScopeAny = Fusion.Scope<TableAny>
export type ScopeForce<T> = Fusion.Scope<TableAny & T>

export type deriveScope = typeof(Fusion.deriveScope)
export type doCleanup = typeof(Fusion.doCleanup)
export type innerScope = typeof(Fusion.innerScope)
export type ObserverFn = typeof(Fusion.Observer)
export type ComputedFn = typeof(Fusion.Computed)
export type ForKeysFn = typeof(Fusion.ForKeys)
export type ForPairsFn = typeof(Fusion.ForPairs)
export type ForValuesFn = typeof(Fusion.ForValues)
export type ValueFn = typeof(Fusion.Value)
export type HydrateFn = typeof(Fusion.Hydrate)
export type NewFn = typeof(Fusion.New)
export type TweenFn = typeof(Fusion.Tween)
export type SpringFn = typeof(Fusion.Spring)

local tableUpdates = {}

--[=[
	@class FusionUtilFunctions
	@tag FusionUtil
	Contains a collection of utility functions for Fusion.
]=]
local module = {}

function module.get<T>(state: Fusion.UsedAs<T>, use: Fusion.Use?): T
	paramAssert(state, "table")(use, "nil", "function")
	return use and use(state) or Fusion.peek(state)
end

function module.setValueOrFunc<T>(func: (val: T) -> ...any | Value<T>, val: T): ()
	paramAssert(func, "function", "table")
	if type(func) == "table" and typeof(func.set) == "function" then
		func:set(val)
	elseif type(func) == "function" then
		func(val)
	end
end

function module.trySet<T>(state: Value<any> | Fusion.StateObject<any>, val: T): ()
	paramAssert(state, "table")
	if type(state) == "table" and typeof((state :: any).set) == "function" then
		(state :: any):set(val)
	elseif not pcall(Fusion.peek, state) then
		error("Invalid parameter #1: 'state' must be a Fusion Value or StateObject")
	end
end

--[=[
	@function queueTableUpdate
	@within FusionUtilFunctions
	
	Queues an update to a table value for the next frame.
	This is done to prevent multiple updates to the same table
	in one frame.

	IMPORTANT:
	Only use this if your code doesn't require the dependencies to be
	updated immediately after values have been added to the table.
]=]
function module.queueTableUpdate(state: Value<{ [any]: any }>): ()
	if tableUpdates[state] == nil then
		tableUpdates[state] = true
		Promise.defer(function(resolve, _, cancel)
			if cancel() then
				return
			end
			tableUpdates[state] = nil
			state:set(Fusion.peek(state))
			resolve()
		end)
	end
end

function module.isA(value: Fusion.UsedAs<any>?, ...: string): boolean
	local v
	if value ~= nil then
		local t = typeof(value)
		if t ~= "table" then
			v = value
		else
			local success, _v = pcall(Fusion.peek, value)
			v = success and _v or value
		end
	end
	return pcall(paramAssert, v, ...) == true
end

local _fusion = table.clone(Fusion)
_fusion.doCleanup = nil
function module.scoped(...: { [unknown]: unknown })
	return Fusion.scoped(_fusion, {
		Add = function<S, T>(self: Fusion.Scope<S>, obj: T & (Fusion.Task | Fusion.GraphObject)): T
			table.insert(self, obj)
			return obj
		end,
		doCleanup = function<S>(self: Fusion.Scope<S & { Destroy: (self: Fusion.Scope<S>) -> () }>)
			warn("doCleanup() is disabled for this scope. Use Destroy() instead.", debug.traceback())
			self:Destroy()
		end,
		Destroy = function<S>(self: Fusion.Scope<S>)
			for key, obj in pairs(self) do
				Fusion.doCleanup(obj)
			end
		end,
	}, ...)
end
export type ScopeFusion = typeof(module.scoped(...))

return module
