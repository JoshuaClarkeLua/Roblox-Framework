local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LuaUtil = require(ReplicatedStorage.Utils.LuaUtil)
local FrameworkBase = require(script.Parent.FrameworkBase)

local Service = FrameworkBase.new("Service")

local function init(module: ModuleScript): ()
	local success, m = pcall(require, module)
	if not success then
		error(`Failed to require service '{module.Name}': {m}`)
	end
	LuaUtil.noYield(m._init, m)
end

local function start(module: ModuleScript): ()
	local success, m = pcall(require, module)
	if not success then
		error(`Failed to require service '{module.Name}': {m}`)
	end
	LuaUtil.noYield(m._start, m)
end

Service:setInit(init)
Service:setStart(start)
return Service
