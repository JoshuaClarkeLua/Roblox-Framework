--[=[
	@class ToolAbility
	@tag Tool
]=]
local ToolAbility = {}

function ToolAbility.getAbilityAttribute(tool: Tool, ability: string, attribute: string): any
	return tool:GetAttribute(`ability_{ability}_{attribute}`)
end

function ToolAbility.setAbilityAttribute(tool: Tool, ability: string, attribute: string, value: any): ()
	tool:SetAttribute(`ability_{ability}_{attribute}`, value)
end

function ToolAbility.clearAbilityAttributes(tool: Tool, ability: string): ()
	local object = ToolAbility.getAbilityObject(tool, ability)
	for key in pairs(object:GetAttributes()) do
		object:SetAttribute(key, nil)
	end
end

function ToolAbility.observeAbilityAttribute(
	tool: Tool,
	ability: string,
	attribute: string,
	observer: (value: any) -> ()
): RBXScriptConnection
	task.spawn(observer, ToolAbility.getAbilityAttribute(tool, ability, attribute))
	return tool:GetAttributeChangedSignal(`ability_{ability}_{attribute}`):Connect(function()
		observer(ToolAbility.getAbilityAttribute(tool, ability, attribute))
	end)
end

ToolAbility.Attributes = {
	LastUse = "LastUse",
	UseHits = "UseHits",
	UseCancelled = "UseCancelled",
	LastCooldown = "LastCooldown",
}
return ToolAbility
