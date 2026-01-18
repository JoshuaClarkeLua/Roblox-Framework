--!strict
local Util = {}
local Players = game:GetService("Players")
local Requests = require(script.Parent.Requests)

function Util.getPlayerThumbnailAsync(
	userId: number,
	thumbnailType: Enum.ThumbnailType,
	thumbnailSize: Enum.ThumbnailSize,
	cancel: (() -> boolean | number)?
): string?
	local success, thumbnail, isReady = nil, nil, nil
	local i = 0
	repeat
		if success ~= nil then
			if type(cancel) == "number" then
				i += 1
				if i > cancel then
					return nil
				end
			end
			task.wait(5)
		end
		if type(cancel) == "function" and cancel() then
			return nil
		end
		success, thumbnail, isReady =
			Requests.queueAsync(Players.GetUserThumbnailAsync, Players, userId, thumbnailType, thumbnailSize)
		if not success then
			warn(`Failed to get thumbnail: {thumbnail}`)
		end
		if type(cancel) == "function" and cancel() then
			return nil
		end
	until thumbnail and isReady
	return thumbnail
end

return Util
