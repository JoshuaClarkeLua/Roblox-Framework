--[=[
	@class ProbabilityUtil
	@tag Util

	Contains utility functions for working with probabilities
]=]
local Util = {}


--[[
	@function getChance
	@within ProbabilityUtil

	Returns the chance of an event happening in a given interval, given the probability of it happening over a given totalTime.

	@param totalTime -- The time in which the event can happen p% of the time
	@param interval -- The interval on which the event can happen
	@param p -- The probability of the event happening over the totalTime
	@return number -- The probability (p) of the event happening at any interval within the totalTime
]]
function Util.getIntervalChance(totalTime: number, interval: number, p: number): number
	return 1 - (1 - p)^(interval/totalTime)
end

function Util.getNormalWeights(weights: { [any]: number }): { [any]: number }
	local total = 0
	for _, weight in pairs(weights) do
		total += weight
	end
	for key, weight in pairs(weights) do
		weights[key] = weight / total
	end
	return weights
end

return Util