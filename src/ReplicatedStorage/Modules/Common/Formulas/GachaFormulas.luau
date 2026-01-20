
--[=[
	@class GachaFormulas
	Contains common gacha formula functions.
]=]
local module = {}

local function getSoftPity(chance: number): number
	return math.ceil(0.75 * 1/chance)
end

local function getHardPity(chance: number): number
	return math.ceil(1.5 * 1/chance)
end

--[=[
	@function getPityChance
	@within GachaFormulas

	Returns the adjusted chance of an item being dropped based on the number of tries and soft/hard pity.

	@param chance number -- (0-1) The base chance of the item being dropped.
	@param try number -- The number of tries that have been made.
	@param softPityStart number? -- The start of the soft pity range. Defaults to 1/chance. (-1 for no soft pity)
	@param hardPity number? -- The end of the hard pity range. Defaults to 1.5/chance. (-1 for no hard pity)
	@return number -- (0-1) The adjusted chance of the item being dropped.
]=]
function module.getPityChance(chance: number, try: number, softPityStart: number?, hardPity: number?): number
	if softPityStart == -1 or hardPity == -1 then
		return chance
	end
	local _softPityStart = softPityStart or getSoftPity(chance)
	if try <= _softPityStart then
		return chance
	end
	local _hardPity = hardPity or getHardPity(chance)
	if _softPityStart >= _hardPity then
		return 1
	end
	local pityTries = _hardPity - _softPityStart
	local diffChance = 1 - chance
	return chance + (diffChance / pityTries) * (try - _softPityStart)
end

--[[
	@function getIntervalChance
	@within GachaFormulas

	Returns the chance of an event happening in a given interval, given the probability of it happening over a given totalTime.

	@param totalTime -- The time in which the event can happen p% of the time
	@param interval -- The interval on which the event can happen
	@param p -- The probability of the event happening over the totalTime
	@return number -- The probability (p) of the event happening at any interval within the totalTime
]]
function module.getIntervalChance(totalTime: number, interval: number, p: number): number
	return 1 - (1 - p)^(interval/totalTime)
end

--[=[
	@function getNormalWeights
	@within GachaFormulas

	Returns the normalized weights given a list of weights.

	@param weights { [any]: number } -- The list of weights.
	@return { [any]: number } -- The normalized weights.
]=]
function module.getNormalWeights(weights: { [any]: number }): { [any]: number }
	local total = 0
	for _, weight in pairs(weights) do
		total += weight
	end
	for key, weight in pairs(weights) do
		weights[key] = weight / total
	end
	return weights
end

return module