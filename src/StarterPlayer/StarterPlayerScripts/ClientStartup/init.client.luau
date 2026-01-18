--[[ Author: @JCLDEV (Roblox) - Discord: jcl. ]]
--
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Util = require(ReplicatedStorage.Utils.Util)
Util.PersistentLoaded():await()
local ConfigUtil = require(ReplicatedStorage.Utils.ConfigUtil)
local Controller = require(ReplicatedStorage.Modules.Framework.Controller)
local Replica = require(ReplicatedStorage.Packages.Replica)
local Table = require(ReplicatedStorage.Packages.Table)
local MonetizationClient = require(script.MonetizationClient)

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
local CONTROLLERS = getModules(ReplicatedStorage.Controllers)

local START_TIME = os.clock()

local function init(): ()
	MonetizationClient()
	local init = Controller:init(SHARED_CONTROLLERS)
		:andThenCall(Controller.init, Controller, CONTROLLERS)
	init:await()
end

local function start(): ()
	-- Setup data received listener
	Replica:OnInitialDataReceived(function()
		local start = Controller:start(SHARED_CONTROLLERS)
			:andThenCall(Controller.start, Controller, CONTROLLERS)
		start:await()		
	end)
	
	-- Request initial data
	Replica:RequestData()
end

init()
start()
workspace:SetAttribute("ClientStarted", true)
print(`Client started successfully in {string.format("%.3f", os.clock() - START_TIME)}s`)
