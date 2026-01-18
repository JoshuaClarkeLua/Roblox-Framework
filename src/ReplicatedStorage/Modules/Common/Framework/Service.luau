local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FrameworkBase = require(script.Parent.FrameworkBase)
local Util = require(ReplicatedStorage.Utils.Util)
local Function = require(ReplicatedStorage.Utils.Function)

local Service = FrameworkBase.new("Service")

local function init(module: ModuleScript): ()
	local success, m = pcall(require, module)
	if not success then
		error(`Failed to require service '{module.Name}': {m}`)
	end
	Function.noYield(m._init, m)
end

local function start(module: ModuleScript): ()
	local success, m = pcall(require, module)
	if not success then
		error(`Failed to require service '{module.Name}': {m}`)
	end
	Function.noYield(m._start, m)
end

Service:setInit(init)
Service:setStart(start)
return Service
