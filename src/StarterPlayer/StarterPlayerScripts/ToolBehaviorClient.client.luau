local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ToolCommon = require(ReplicatedStorage.Modules.Tool.ToolCommon)
local Trove = require(ReplicatedStorage.Packages.Trove)
local persistentLoadedWait = require(ReplicatedStorage.Utils.Util.persistentLoadedWait)

persistentLoadedWait()

local ToolScripts = ReplicatedStorage.Modules.Tool.ToolScripts

local function onAdded(player: Player, tool: Tool, cleanupTrove: Trove.Trove): ()
	local toolType = tool:GetAttribute("ToolType")
	if not toolType then 
		return 
	end
	local scripts = ToolScripts:FindFirstChild(toolType)
	if not scripts then return end
	if scripts:IsA("LocalScript") then
		cleanupTrove:Add(scripts:Clone()).Parent = tool
	else
		for _, script in ipairs(scripts:GetChildren()) do
			cleanupTrove:Add(script:Clone()).Parent = tool
		end
	end
end

ToolCommon.onToolAdded(onAdded, {
	ancestor = workspace.Characters
})