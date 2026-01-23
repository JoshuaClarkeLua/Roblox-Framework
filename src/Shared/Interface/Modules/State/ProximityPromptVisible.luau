local ReplicatedStorage = game:GetService("ReplicatedStorage")
local paramAssert = require(ReplicatedStorage.Modules.Utils.Util.paramAssert)
local FusionUtil = require(script.Parent.Parent)

return function<S>(scope: FusionUtil.ScopeFusion & S, prompt: ProximityPrompt)
	paramAssert(scope, "table")(prompt, "ProximityPrompt")
	local val = scope:Value(false)
	scope:Add(prompt.PromptShown:Connect(function()
		val:set(true)
	end))
	scope:Add(prompt.PromptHidden:Connect(function()
		val:set(false)
	end))
	prompt.Enabled = false
	task.defer(function()
		prompt.Enabled = true
	end)
	return val
end

