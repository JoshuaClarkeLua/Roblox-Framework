--[[ Author: @JCLDEV (Roblox) - Discord: jcl. ]]
--
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
if workspace.StreamingEnabled == true and player:GetAttribute("PersistentLoaded") ~= true then
	warn("Waiting for persistent loaded")
	player:GetAttributeChangedSignal("PersistentLoaded"):Wait()
end
local Controller = require(ReplicatedStorage.Modules.Common.Framework.Controller)
local Replica = require(ReplicatedStorage.Packages.Replica)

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

local CONTROLLERS = getModules(ReplicatedStorage.Controllers)

local START_TIME = os.clock()

local function init(): ()
	Controller:init(CONTROLLERS)
end

local function start(): ()
	-- Setup data received listener
	Replica:OnInitialDataReceived(function()
		-- Start controllers when initial data is received
		Controller:start(CONTROLLERS):await()
	end)
	
	-- Request initial data
	Replica:RequestData()
end

init()
start()
workspace:SetAttribute("ClientStarted", true)
print(`Client started successfully in {string.format("%.3f", os.clock() - START_TIME)}s`)
