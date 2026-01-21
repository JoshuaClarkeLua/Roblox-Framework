local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FrameworkBase = require(script.Parent.FrameworkBase)
local Promise = require(ReplicatedStorage.Packages.Promise)
local LuaUtil = require(ReplicatedStorage.Utils.LuaUtil)

local Controller = FrameworkBase.new("Controller")

local function init(module: ModuleScript): ()
	local success, m = pcall(require, module)
	if not success then
		error(`Failed to require controller '{module.Name}': {m}`)
	end
	LuaUtil.noYield(m._init, m)
end

local function start(module: ModuleScript): Promise.Promise
	local success, m = pcall(require, module)
	if not success then
		error(`Failed to require controller '{module.Name}': {m}`)
	end
	return Promise.try(m._start, m)
end

Controller:setInit(init)
Controller:setStart(start)
return Controller
