local ModelUtil = require(script.Parent.ModelUtil)
local PartUtil = require(script.Parent.PartUtil)
local Util = {}

function Util.makePartsTweenable(object: BasePart | Model): ()
	if object:IsA("Model") then
		ModelUtil.makeTweenable(object)
		return
	end
	for _, part in ipairs(object:GetDescendants()) do
		if part:IsA("BasePart") then
			local offset = object.CFrame:ToObjectSpace(part.CFrame)
			PartUtil.weld(object, part, offset)
		end
	end
end

return Util