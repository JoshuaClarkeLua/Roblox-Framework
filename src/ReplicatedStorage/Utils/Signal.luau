local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Packages.Signal)

--[=[
	@class SignalUtil
	@tag Util

	Contains utility functions for working with signals
]=]
local Util = {}

function Util.connectCall<T>(signal: Signal.Signal<...T>, callback: (...T) -> (), ...: T)
	signal:Connect(callback)
	callback(...)
	return callback
end

function Util.call<T, U, V>(fn: (signal: Signal.Signal<...T>, ...V) -> U, signal: Signal.Signal<...T>, ...: V)
	return fn(signal, ...)
end

--[[ 
	@function use
	@within SignalUtil

	Used to tell the type solver that the listener takes the Signal's arguments as parameters.
	
	@param signal Signal.Signal<...T> -- The signal to use.
	@param listener (...T) -> () -- The listener to use.
]]
function Util.use<T>(signal: Signal.Signal<...T>, listener: (...T) -> ())
	return listener
end

function Util.connect<A>(signal: Signal.Signal<...A>, callback: (...A) -> ())
	return signal:Connect(callback)
end

return Util