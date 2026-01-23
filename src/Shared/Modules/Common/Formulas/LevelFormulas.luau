--[=[
	@class LevelFormulas
	Contains common level formula functions.
]=]
local module = {}

-- Base XP required for level 1
local BASE_XP = 100

function module.getXPRequiredForLevel(level: number): number
	if level <= 1 then
		return 0
	end
	return BASE_XP * (2 ^ (level - 2))
end

function module.getXPRequiredForNextLevel(currentXP: number): number
	local currentLevel = module.getLevelFromXP(currentXP)
	local nextLevelXP = module.getXPRequiredForLevel(currentLevel + 1)
	return nextLevelXP - currentXP
end

function module.getLevelFromXP(xp: number): number
	if xp < BASE_XP then
		return 1
	end

	local level = math.floor(math.log(xp / BASE_XP) / math.log(2)) + 2
	return math.max(1, level)
end

function module.getXPRangeForLevel(level: number): (number, number)
	if level <= 1 then
		return 0, BASE_XP - 1
	end

	local minXP = module.getXPRequiredForLevel(level)
	local maxXP = module.getXPRequiredForLevel(level + 1) - 1
	return minXP, maxXP
end

function module.getLevelProgress(xp: number): number
	local level = module.getLevelFromXP(xp)
	local minXP, maxXP = module.getXPRangeForLevel(level)
	local currentLevelXP = xp - minXP
	local levelSize = maxXP - minXP + 1

	return math.min(1, math.max(0, currentLevelXP / levelSize))
end

function module.wouldLevelUp(currentXP: number, xpToAdd: number): boolean
	local currentLevel = module.getLevelFromXP(currentXP)
	local newLevel = module.getLevelFromXP(currentXP + xpToAdd)
	return newLevel > currentLevel
end

function module.getLevelUps(currentXP: number, xpToAdd: number): { number }
	local levelUps = {}
	local currentLevel = module.getLevelFromXP(currentXP)
	local finalLevel = module.getLevelFromXP(currentXP + xpToAdd)

	for level = currentLevel + 1, finalLevel do
		table.insert(levelUps, level)
	end

	return levelUps
end

function module.getXPToReachLevel(currentXP: number, targetLevel: number): number
	local currentLevel = module.getLevelFromXP(currentXP)
	if targetLevel <= currentLevel then
		return 0
	end

	local targetLevelXP = module.getXPRequiredForLevel(targetLevel)
	return targetLevelXP - currentXP
end

return module
