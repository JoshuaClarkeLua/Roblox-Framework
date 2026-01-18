--!strict
--[[ Author: @JCLDEV (Roblox) - Discord: jcl. ]]--
--
local DEBUG = false
--




local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Promise = require(ReplicatedStorage.Packages.Promise)
local Signal = require(ReplicatedStorage.Packages.Signal)

local CORE_MODULES = {}
local OnInitialize = Signal.new()
local OnInitialized = Signal.new()
local OnStart = Signal.new()
local OnStarted = Signal.new()

local Core = {}
local core_methods = {}
core_methods.__index = core_methods
core_methods.ClassName = "CoreModule"
local methods = {}
methods.__index = methods

local _warn = warn
local _print = print

local function warn(...)
	if DEBUG then
		_warn("[FrameworkBase]", ...)
	end
end

local function print(...)
	if DEBUG then
		_print("[FrameworkBase]", ...)
	end
end

function Core.new(name: string)
	local self = {}
	self.Name = name
	self.Initialized = false
	self.Started = false
	self._OnStarted = Signal.new()
	self.__index = methods
	self._initFn = function(self: any)
		error(`{self.Name} init callback not set`)
	end
	self._startFn = function(self: any)
		error(`{self.Name} start callback not set`)
	end
	CORE_MODULES[name] = self
	return setmetatable(self :: any, core_methods) :: typeof(setmetatable(self, {
		__index = core_methods,
	}))
end
export type CoreModule = typeof(Core.new(...))

function Core.get(name: string)
	local module = CORE_MODULES[name]
	if not module then
		error(`CoreModule '{name}' does not exist!`, 2)
	end
	return module
end

function core_methods.setInit(self: any, fn: (module: ModuleScript) -> Promise.PromiseAny?): ()
	if getmetatable(self) ~= core_methods then
		error("CoreModule.setInit must be called with ':'", 2)
	end
	self._initFn = fn
end

function core_methods.setStart(self: any, fn: (module: ModuleScript) -> Promise.PromiseAny?): ()
	if getmetatable(self) ~= core_methods then
		error("CoreModule.setStart must be called with ':'", 2)
	end
	self._startFn = fn
end

function core_methods.init(self: any, modules: { ModuleScript }): Promise.PromiseAny
	if getmetatable(self) ~= core_methods then
		error("CoreModule.init must be called with ':'", 2)
	end
	warn(`-- {self.Name}s Initializing --`)
	local fn = self._initFn
	local promises = {}
	for _, module in ipairs(modules) do
		print(`'{module.Name}' Initializing`)
		local success, p = pcall(fn, module)
		if not success then
			_warn(`{self.Name} failed to init '{module.Name}:'`, p)
		end
		if not p then
			print(`{module.Name} init successfully`)
		elseif Promise.is(p) then
			table.insert(
				promises,
				p:andThen(function()
					print(`{module.Name} init successfully`)
				end):catch(function(e)
					if typeof(e) == "string" then
						_warn(`{self.Name} failed to init '{module.Name}:'`, e)
					else
						_warn(`{self.Name} failed to init '{module.Name}:'`, e, "- Trace:", debug.traceback())
					end
				end)
			)
		else
			error(`{self.Name} init callback returned invalid value: Expected 'Promise' or 'nil', got '{p}'`)
		end
	end
	return Promise.allSettled(promises):andThen(function()
		warn(`-- Initialized {self.Name}s --`)
		self.Initialized = true
	end)
end

function core_methods.start(self: any, modules: { ModuleScript }): Promise.PromiseAny
	if getmetatable(self) ~= core_methods then
		error("CoreModule.start must be called with ':'", 2)
	end
	warn(`-- {self.Name}s Starting --`)
	local fn = self._startFn
	local promises = {}
	for _, module in ipairs(modules) do
		print(`{module.Name} Starting`)
		local success, p = pcall(fn, module)
		if success then
			if not p then
				print(`{module.Name} started successfully`)
			elseif Promise.is(p) then
				table.insert(
					promises,
					p:andThen(function()
						print(`{module.Name} started successfully`)
					end):catch(function(e)
						if typeof(e) == "string" then
							_warn(`{self.Name} failed to start '{module.Name}:'`, e)
						else
							_warn(`{self.Name} failed to start '{module.Name}:'`, e, "- Trace:", debug.traceback())
						end
					end)
				)
			else
				error(`{self.Name} start callback returned invalid value: Expected 'Promise' or 'nil', got '{p}'`)
			end
		else
			_warn(`{self.Name} failed to start '{module.Name}:'`, p)
		end
	end
	return Promise.allSettled(promises):andThen(function()
		warn(`-- Started {self.Name}s --`)
		self.Started = true
		self._OnStarted:Fire()
	end)
end

function core_methods.new<M>(self: any, name: string, _methods: M)
	if getmetatable(self) ~= core_methods then
		error("CoreModule.new must be called with ':'", 2)
	end
	if CORE_MODULES[name] then
		error(`CoreModule '{name}' already exists!`, 2)
	end
	local module = {}
	module.Name = name
	module.Initializing = false
	module.Initialized = false
	module.Starting = false
	module.Started = false
	module.__index = module
	-- Ignore the weirdness of this code- it's to make the type solver work
	local m = setmetatable(_methods :: any, module) :: M & typeof(setmetatable(module, {
		__index = methods,
	}))
	setmetatable(module :: any, self)
	CORE_MODULES[name] = m :: any
	return m
end

function core_methods.get(self: any, name: string)
	local module = CORE_MODULES[name]
	if module == nil then
		error(`{self.Name} '{name}' does not exist!`, 2)
	end
	return module
end

function core_methods.onStart(self: any): Promise.PromiseAny
	if self.Started then
		return Promise.resolve()
	end
	return Promise.fromEvent(self._OnStarted)
end

function methods._init(self: any)
	if typeof(self) ~= 'table' or CORE_MODULES[self.Name] ~= self then
		error("_init must be called with ':'", 2)
	end
	if self.Initializing or self.Initialized then
		error(`CoreModule '{self.Name}' has already been initialized!`, 0)
	end
	self.Initializing = true
	OnInitialize:Fire(self.Name)
	local fn = self.OnInit
	if fn then
		fn(self)
	end
	self.Initialized = true
	OnInitialized:Fire(self.Name)
end

function methods._start(self: any)
	if typeof(self) ~= 'table' or CORE_MODULES[self.Name] ~= self then
		error("_start must be called with ':'", 2)
	end
	if self.Starting or self.Started then
		error(`CoreModule '{self.Name}' has already been started!`, 0)
	end
	self.Starting = true
	OnStart:Fire(self.Name)
	local fn = self.OnStart
	if fn then
		fn(self)
	end
	self.Started = true
	OnStarted:Fire(self.Name)
end

function methods.beforeStart(self: any): Promise.PromiseAny
	if typeof(self) ~= 'table' or CORE_MODULES[self.Name] ~= self then
		error("beforeStart must be called with ':'", 2)
	end
	if self.Starting == true or self.Started == true then
		error(`{self.Name} has already started`)
	end
	return Promise.fromEvent(OnStart, function(name: any)
		return name == self.Name
	end)
end

function methods.afterStart(self: any): Promise.PromiseAny
	if typeof(self) ~= 'table' or CORE_MODULES[self.Name] ~= self then
		error("afterStart must be called with ':'", 2)
	end
	if self.Started == true then
		return Promise.resolve()
	end
	return Promise.fromEvent(OnStarted, function(name: any)
		return name == self.Name
	end)
end

return Core