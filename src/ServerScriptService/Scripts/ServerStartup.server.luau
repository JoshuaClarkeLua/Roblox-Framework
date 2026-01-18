--!strict
--[[ Author: @JCLDEV (Roblox) - Discord: jcl. ]]
--
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Controller = require(ReplicatedStorage.Modules.Framework.Controller)
local Service = require(ReplicatedStorage.Modules.Framework.Service)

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

local SHARED_CONTROLLERS = getModules(ReplicatedStorage.SharedServices)
local SERVICES = getModules(ServerScriptService.Services)

local function init(): ()
	local init = Controller:init(SHARED_CONTROLLERS)
		:andThenCall(Service.init, Service, SERVICES)
	init:await()
end

local function start(): ()
	local start = Controller:start(SHARED_CONTROLLERS)
		:andThenCall(Service.start, Service, SERVICES)
	start:await()
end

task.wait(1.5) -- Allows other scripts to hook to different events/promises
local START_TIME = os.clock()
init()
start()
print("Server startup completed in", os.clock() - START_TIME, "seconds")
