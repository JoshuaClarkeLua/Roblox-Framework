local ToolUtil = {}

local function removeScripts(instance: Instance): ()
	for _, child in ipairs(instance:GetChildren()) do
		if child:IsA("Script") or child:IsA("LocalScript") then
			child:Destroy()
		else
			removeScripts(child)
		end
	end
end

function ToolUtil.convertToModel(tool: Tool): Model
	local model = Instance.new("Model")
	model.Name = tool.Name
	model:PivotTo(tool:GetPivot())
	model.ModelStreamingMode = tool.ModelStreamingMode

	local primaryPart: BasePart? = nil
	for _, child in ipairs(tool:GetChildren()) do
		if child:IsA("BasePart") and not primaryPart then
			primaryPart = child
		end
	end

	for _, child in ipairs(tool:GetChildren()) do
		child.Parent = model
	end

	if primaryPart then
		model.PrimaryPart = primaryPart
	end
	removeScripts(model)
	tool:Destroy()
	return model
end

function ToolUtil.cloneAsModel(tool: Tool): Model
	return ToolUtil.convertToModel(tool:Clone())
end

return ToolUtil