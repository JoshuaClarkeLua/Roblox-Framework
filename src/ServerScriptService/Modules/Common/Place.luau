local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaceConfig = require(ReplicatedStorage.Modules.Configs.PlaceConfig)


local Place = {}

function Place.isTest(): boolean
	return game.GameId == PlaceConfig.TEST_EXPERIENCE_ID
end

function Place.isMain(): boolean
	return game.GameId == PlaceConfig.MAIN_EXPERIENCE_ID
end

return Place