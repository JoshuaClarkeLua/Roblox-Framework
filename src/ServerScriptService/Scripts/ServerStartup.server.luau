--!strict
--[[ Author: @JCLDEV (Roblox) - Discord: jcl. ]]
--
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Service = require(ReplicatedStorage.Modules.Common.Framework.Service)

local function getModules(folder: Folder): { ModuleScript }
	local modules = {}
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		elseif child:IsA("Folder") then
			for _, module in ipairs(getModules(child)) do
				table.insert(modules, module)
			end
		end
	end
	return modules
end

local SERVICES = getModules(ServerScriptService.Services)

local function init(): ()
	Service:init(SERVICES)
end

local function start(): ()
	Service:start(SERVICES)
end

task.wait(1.5) -- Allows other scripts to hook to different events/promises
local START_TIME = os.clock()
init()
start()
print("Server startup completed in", os.clock() - START_TIME, "seconds")
