task.defer(function()
	script:Destroy()
end)
local char = script.Parent
char.PrimaryPart = char:FindFirstChild("HumanoidRootPart")
char.ModelStreamingMode = Enum.ModelStreamingMode.Atomic