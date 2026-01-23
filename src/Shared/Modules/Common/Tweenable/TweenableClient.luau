local TweenableClient = {}
TweenableClient.__index = TweenableClient

-- Imports
local TweenableUtils = require(script.Parent.TweenableUtils)

local function stepProperty(self, property: Folder): ()
	local value = self:GetProperty(property.Name)
	TweenableUtils.setProperty(self.Instance, property.Name, value)
end

function TweenableClient.newAsync(inst: Instance)
	local self = setmetatable({}, TweenableClient)
	self.Instance = inst
	self.TweenFolder = inst:WaitForChild("Tweens")
	if not self.TweenFolder then
		error(`Instance '{inst:GetFullName()}' does not have a 'Tweens' folder`)
	end
	return self
end
export type TweenableClient = typeof(TweenableClient.newAsync(...))

function TweenableClient:Destroy(): ()
	-- doesn't do anything yet, keeping in case I ever need to clean smth up
end

function TweenableClient:Step(): ()
	local folder = self.TweenFolder
	local props = folder:GetChildren()
	if #props == 0 then
		return
	end
	for _, prop in ipairs(props) do
		stepProperty(self, prop)
	end
end

function TweenableClient:GetProperty(property: string): any
	return TweenableUtils.getProperty(self.Instance, property, self.TweenFolder)
end

return TweenableClient
