local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Promise = require(ReplicatedStorage.Packages.Promise)

type Promise = typeof(Promise.new(...))

--[=[
	@class PromiseUtil
	@tag Util

	Contains utility functions for working with promises
]=]
local Util = {}

function Util.cancel(): Promise
	local promise = Promise.new(function() end)
	promise:cancel()
	return promise
end

function Util.failCancel(promise: Promise): Promise
	return promise:catch(Util.cancel)
end

function Util.all(promises: { Promise }): Promise
	local pending = #promises
	if pending == 0 then
		return Promise.resolve()
	end
	for _, promise in ipairs(promises) do
		if not Promise.is(promise) then
			error("Invalid value: Not all values are promises")
		end
	end
	local results = {}
	local resolve, reject
	local promise = Promise.new(function(_resolve, _reject)
		resolve, reject = _resolve, _reject
	end):finally(function(status)
		if status ~= "Resolved" then
			for _, _promise in ipairs(promises) do
				if _promise:getStatus() == "Started" then
					_promise:cancel()
				end
			end
		end
	end)

	local function onPromiseFinished(status): ()
		if status == "Resolved" then
			pending -= 1
			if pending == 0 then
				resolve(results)
			end
		elseif status == "Cancelled" then
			promise:cancel()
		end
	end

	for i, _promise in ipairs(promises) do
		_promise
			:andThen(function(value: any)
				results[i] = value
			end)
			:finally(onPromiseFinished)
			:catch(reject)
		if promise:getStatus() ~= "Started" then
			break
		end
	end
	return promise
end

function Util.race(promises: { Promise }): Promise
	if #promises == 0 then
		return Promise.resolve()
	end
	for _, promise in ipairs(promises) do
		if not Promise.is(promise) then
			error("Invalid value: Not all values are promises")
		end
	end

	local resolve, reject
	local promise = Promise.new(function(_resolve, _reject)
		resolve, reject = _resolve, _reject
	end):finally(function()
		for _, _promise in ipairs(promises) do
			if _promise:getStatus() == "Started" then
				_promise:cancel()
			end
		end
	end)

	local function onPromiseFinished(status): ()
		if status == "Cancelled" and promise:getStatus() == "Started" then
			promise:cancel()
		end
	end

	for i, _promise in ipairs(promises) do
		_promise:andThen(resolve):finally(onPromiseFinished):catch(reject)
		if promise:getStatus() ~= "Started" then
			break
		end
	end
	return promise
end

--[=[
	@within PromiseUtil
	@function Util.success

	Returns false if success is false or value is 'nil' or 'false'.

	@param success boolean
	@param value any
	@return boolean
]=]
function Util.success(success: boolean, value: unknown): boolean
	return success and value ~= nil and value ~= false
end

function Util.timeoutCancel(promise: Promise, timeout: number): Promise
	local timeoutThread = task.delay(timeout, promise.cancel, promise)
	return promise:finally(function()
		if coroutine.status(timeoutThread) == "suspended" then
			coroutine.close(timeoutThread)
		end
	end)
end

return Util