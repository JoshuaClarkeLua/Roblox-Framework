--!strict
--[[ Author: @JCLDEV (Roblox) - Discord: jcl. ]]
--
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ActionButton = require(script.ActionButton)

export type ActionButton = ActionButton.ActionButton

local ContextAction = {}
local actionButtons: { [string]: ActionButton } = {}

function ContextAction:Bind(
	name: string,
	callback: (actionName: string, inputState: Enum.UserInputState, inputObject: InputObject) -> (),
	createTouchButton: boolean,
	...: Enum.UserInputType | Enum.KeyCode
): ActionButton?
	ContextActionService:BindAction(name, callback, false, ...)
	if createTouchButton and UserInputService.TouchEnabled then
		local btn: ActionButton = actionButtons[name] or ActionButton.new(name)
		actionButtons[name] = btn
		btn:AddCallback(callback)
		return btn
	end
	return
end

function ContextAction:BindAtPriority(
	name: string,
	callback: (
		actionName: string,
		inputState: Enum.UserInputState,
		inputObject: InputObject
	) -> (),
	createTouchButton: boolean,
	priority: number,
	...: Enum.UserInputType | Enum.KeyCode
): ActionButton?
	ContextActionService:BindActionAtPriority(name, callback, false, priority, ...)
	if createTouchButton and UserInputService.TouchEnabled then
		local btn: ActionButton = actionButtons[name] or ActionButton.new(name)
		actionButtons[name] = btn
		btn:AddCallback(callback)
		return btn
	end
	return
end

function ContextAction:BindActivate(userInputTypeForActivation: Enum.UserInputType, ...: Enum.KeyCode): ()
	ContextActionService:BindActivate(userInputTypeForActivation, ...)
end

function ContextAction:Unbind(name: string): ()
	ContextActionService:UnbindAction(name)
	local button = actionButtons[name]
	if button then
		button:Destroy()
		actionButtons[name] = nil
	end
end

function ContextAction:GetButton(name: string): ActionButton?
	return actionButtons[name]
end

return ContextAction
