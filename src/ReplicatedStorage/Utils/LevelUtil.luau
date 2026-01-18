local LevelUtil = {}

-- Base XP required for level 1
local BASE_XP = 100

function LevelUtil.getXPRequiredForLevel(level: number): number
	if level <= 1 then
		return 0
	end
	return BASE_XP * (2 ^ (level - 2))
end

function LevelUtil.getXPRequiredForNextLevel(currentXP: number): number
	local currentLevel = LevelUtil.getLevelFromXP(currentXP)
	local nextLevelXP = LevelUtil.getXPRequiredForLevel(currentLevel + 1)
	return nextLevelXP - currentXP
end

function LevelUtil.getLevelFromXP(xp: number): number
	if xp < BASE_XP then
		return 1
	end

	local level = math.floor(math.log(xp / BASE_XP) / math.log(2)) + 2
	return math.max(1, level)
end

function LevelUtil.getXPRangeForLevel(level: number): (number, number)
	if level <= 1 then
		return 0, BASE_XP - 1
	end

	local minXP = LevelUtil.getXPRequiredForLevel(level)
	local maxXP = LevelUtil.getXPRequiredForLevel(level + 1) - 1
	return minXP, maxXP
end

function LevelUtil.getLevelProgress(xp: number): number
	local level = LevelUtil.getLevelFromXP(xp)
	local minXP, maxXP = LevelUtil.getXPRangeForLevel(level)
	local currentLevelXP = xp - minXP
	local levelSize = maxXP - minXP + 1

	return math.min(1, math.max(0, currentLevelXP / levelSize))
end

function LevelUtil.wouldLevelUp(currentXP: number, xpToAdd: number): boolean
	local currentLevel = LevelUtil.getLevelFromXP(currentXP)
	local newLevel = LevelUtil.getLevelFromXP(currentXP + xpToAdd)
	return newLevel > currentLevel
end

function LevelUtil.getLevelUps(currentXP: number, xpToAdd: number): { number }
	local levelUps = {}
	local currentLevel = LevelUtil.getLevelFromXP(currentXP)
	local finalLevel = LevelUtil.getLevelFromXP(currentXP + xpToAdd)

	for level = currentLevel + 1, finalLevel do
		table.insert(levelUps, level)
	end

	return levelUps
end

function LevelUtil.getXPToReachLevel(currentXP: number, targetLevel: number): number
	local currentLevel = LevelUtil.getLevelFromXP(currentXP)
	if targetLevel <= currentLevel then
		return 0
	end

	local targetLevelXP = LevelUtil.getXPRequiredForLevel(targetLevel)
	return targetLevelXP - currentXP
end

return LevelUtil
