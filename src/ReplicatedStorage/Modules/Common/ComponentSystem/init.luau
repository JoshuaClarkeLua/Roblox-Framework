local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local SharedService = require(ReplicatedStorage.Modules.Framework.SharedService)
local Component = require(ReplicatedStorage.Packages.Component)
local Function = require(ReplicatedStorage.Utils.Function)

local COMPONENTS = {}

--[=[
	@class ComponentService
	ComponentService is a shared-service that manages components. Components are classes that are used to create entities.
]=]
local service = {}

local function getLocalComponents()
	return RunService:IsServer() and ServerScriptService.Components or ReplicatedStorage.Components
end

local function loadComponents(components: { [string]: Component.Component }, modules: { Instance }): ()
	for _, module in ipairs(modules) do
		if module:IsA("ModuleScript") then
			if components[module.Name] ~= nil then
				warn(`Duplicate component name '{module.Name}'!`)
				continue
			end
			local success, component = xpcall(Function.noYield, function(err)
				warn(`Failed to load component '{module.Name}': {debug.traceback(coroutine.running(), err)}`)
				return err
			end, require, module)
			if success then
				components[module.Name] = component
			end
		elseif module:IsA("Folder") then
			loadComponents(components, module:GetChildren())
		end
	end
end

function service:OnStart(): ()
	local comps = getLocalComponents()
	loadComponents(COMPONENTS, comps:GetChildren())
	service.Started = true
end

function service:Get(componentName: string): Component.Component?
	if not service.Started then
		error("ComponentService has not been started!")
		return
	end
	if not COMPONENTS[componentName] then
		error(`Invalid component name: Component '{componentName}' does not exist!`)
		return
	end
	return COMPONENTS[componentName]
end

return SharedService:new("ComponentService", service)
