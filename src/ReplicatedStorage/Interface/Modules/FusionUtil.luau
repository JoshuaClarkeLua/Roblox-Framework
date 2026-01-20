--[=[
	@class FusionUtilFunctions
	@tag FusionUtil
	Contains a collection of utility functions for Fusion.
]=]
local module = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Promise = require(ReplicatedStorage.Packages.Promise)

local tableUpdates = {}


function module.get<T>(state: Fusion.UsedAs<T>, use: Fusion.Use?): T
	return use and use(state) or Fusion.peek(state)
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
function module.queueTableUpdate(state: Fusion.Value<{ [any]: any }>): ()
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

return module
