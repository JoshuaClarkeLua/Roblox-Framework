--!strict
--[[ 
	@class ActionButton
	Module for creating on-screen action buttons for Mobile users.

	Original - https://devforum.roblox.com/t/source-code-contextactionutility/804187

	Authors
		- Roblox: @JCLDEV - Discord: jcl. 
		- PseudoPerson - https://www.roblox.com/users/1735621911/profile
	License
		- https://creativecommons.org/licenses/by/4.0
		- Summary: Do what ever you want with the module as long as credit is in the code :)
	Button Images
		- Default Button:   rbxassetid://5713982324
		- Read Button:      rbxassetid://5743592925
		- Attack Button:    rbxassetid://5743593320
		- Target Button:    rbxassetid://5743593654
		- Hamburger Button: rbxassetid://5743594013
		- ! Button:         rbxassetid://5754149564
		- ? Button:         rbxassetid://5754150372
		- ... Button:       rbxassetid://5754151192
		- - Button:         rbxassetid://5754152113
		- + Button:         rbxassetid://5754152510
		- Cancel Button:    rbxassetid://5754151652
		- Speech Button:    rbxassetid://5754152998
		- Star Button:      rbxassetid://5754153324
		- Sword Button:     rbxassetid://5754154247
		- Sun Button:       rbxassetid://5754154839
]]
--

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

export type ButtonProperties = {
	IsToggle: boolean?,

	Position: (number | UDim2)?,

	Image: string?,
	ImageReleased: string?,
	ImagePressed: string?,

	Transparency: number?,
	TransparencyReleased: number?,
	TransparencyPressed: number?,

	Color: Color3?,
	ColorReleased: Color3?,
	ColorPressed: Color3?,

	Title: string?,
	TitleReleased: string?,
	TitlePressed: string?,

	TitleColor: Color3?,
	TitleColorReleased: Color3?,
	TitleColorPressed: Color3?,

	Icon: string?,
	IconReleased: string?,
	IconPressed: string?,

	IconColor: Color3?,
	IconColorReleased: Color3?,
	IconColorPressed: Color3?,
}

type FixedProps = {
	IsToggle: boolean,

	Position: (number | UDim2)?,

	ImageReleased: string,
	ImagePressed: string,

	TransparencyReleased: number,
	TransparencyPressed: number,

	ColorReleased: Color3,
	ColorPressed: Color3,

	TitleReleased: string?,
	TitlePressed: string?,

	IconReleased: string?,
	IconPressed: string?,

	IconColorReleased: Color3,
	IconColorPressed: Color3,

	TitleColorReleased: Color3,
	TitleColorPressed: Color3,
}

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local WHITE_COL3 = Color3.new(1, 1, 1)

local BUTTON_IMG = {
	normal = "rbxassetid://129023329497231",
	pressed = "rbxassetid://91357604409721",
}
local DEFAULT_PROPS = {
	IsToggle = false,

	ImageReleased = BUTTON_IMG.normal,
	ImagePressed = BUTTON_IMG.pressed,

	TransparencyReleased = 0.5,
	TransparencyPressed = 0.6,

	ColorReleased = Color3.new(0.1, 0.1, 0.1),
	ColorPressed = Color3.new(0.9, 0.9, 0.9),

	TitleColorReleased = Color3.new(1, 1, 1),
	TitleColorPressed = Color3.new(0.1, 0.1, 0.1),

	IconColorReleased = Color3.new(1, 1, 1),
	IconColorPressed = Color3.new(0.1, 0.1, 0.1),
}

-- This can be changed.
-- The indices are the fill priority (1 being the highest priority).
local ButtonPositions = {
	[1] = UDim2.new(-0.4169, 0, 0.715, 0),
	[2] = UDim2.new(-0.165, 0, -0.165, 0),
	[3] = UDim2.new(0.715, 0, -0.4169, 0),
	[4] = UDim2.new(-1.1077, 0, -0.0396, 0),
	[5] = UDim2.new(-0.858, 0, -0.858, 0),
	[6] = UDim2.new(-0.0396, 0, -1.1077, 0),
	[7] = UDim2.new(0.515, 0, -1.6, 0),
}

local ActionButton = {}
ActionButton.prototype = {}
ActionButton.__index = ActionButton.prototype

local function fixProps(props: ButtonProperties?): FixedProps
	local _props = props or {} :: ButtonProperties
	local fixed = {}
	fixed.Position = _props.Position
	fixed.ImageReleased = _props.ImageReleased or _props.Image
	fixed.ImagePressed = _props.ImagePressed or _props.Image
	fixed.TransparencyReleased = _props.TransparencyReleased or _props.Transparency
	fixed.TransparencyPressed = _props.TransparencyPressed or _props.Transparency
	fixed.ColorReleased = _props.ColorReleased or _props.Color
	fixed.ColorPressed = _props.ColorPressed or _props.Color
	fixed.TitleReleased = _props.TitleReleased or _props.Title
	fixed.TitlePressed = _props.TitlePressed or _props.Title
	fixed.IconReleased = _props.IconReleased or _props.Icon
	fixed.IconPressed = _props.IconPressed or _props.Icon
	fixed.IconColorReleased = _props.IconColorReleased or _props.IconColor
	fixed.IconColorPressed = _props.IconColorPressed or _props.IconColor
	fixed.TitleColorReleased = _props.TitleColorReleased or _props.TitleColor
	fixed.TitleColorPressed = _props.TitleColorPressed or _props.TitleColor
	for i, v in pairs(DEFAULT_PROPS) do
		if fixed[i] == nil then
			fixed[i] = v
		end
	end
	return fixed :: FixedProps
end

local function hasTouch(): boolean
	return UserInputService.TouchEnabled
end

local function new(name: string, button: ImageButton, onInputChanged: BindableEvent)
	local self = {}
	self._cleanup = {}
	self.Name = name
	self._IsTouchButton = hasTouch()
	self._Button = button
	self._Title = nil :: TextLabel?
	self._Icon = nil :: ImageLabel?
	self._MouseLeaveEnabled = true
	self._OnInputChanged = onInputChanged
	self._Pressed = false
	self._Toggled = false
	return setmetatable(self, ActionButton)
end
export type ActionButton = typeof(new(...))

local function getJumpButton()
	if not hasTouch() then
		error("Touch is not enabled")
	end
	return PlayerGui:WaitForChild("TouchGui"):WaitForChild("TouchControlFrame"):WaitForChild("JumpButton")
end

local function GetNextSlot(): number?
	local jumpBtn = getJumpButton()
	for i = 1, #ButtonPositions do
		if not jumpBtn:FindFirstChild(`ActionButton_{i}`) then
			return i
		end
	end
	return
end

local function cleanup(self: ActionButton, obj: RBXScriptConnection | Instance | (...unknown) -> ...unknown): ()
	table.insert(self._cleanup, obj)
end

local function updateAppearance(self: ActionButton): ()
	local button = self._Button
	local activated = self:IsActivated()
	local attr
	-- Image
	-- attr = activated and "ActionButton_ImagePressed" or "ActionButton_ImageReleased"
	-- button.Image = (button:GetAttribute(attr) or "") :: string
	local oldbg = (
		not activated and button:FindFirstChild("bg_pressed") or button:FindFirstChild("bg_normal")
	) :: ImageLabel
	local bg = (activated and button:FindFirstChild("bg_pressed") or button:FindFirstChild("bg_normal")) :: ImageLabel
	bg.Visible = true
	oldbg.Visible = false
	-- Color
	attr = activated and "ActionButton_ColorPressed" or "ActionButton_ColorReleased"
	local color = (button:GetAttribute(attr) or WHITE_COL3) :: Color3
	bg.ImageColor3 = color
	-- Transparency
	attr = activated and "ActionButton_TransparencyPressed" or "ActionButton_TransparencyReleased"
	local transparency = (button:GetAttribute(attr) or 0) :: number
	bg.ImageTransparency = transparency
	-- Icon
	attr = activated and "ActionButton_IconPressed" or "ActionButton_IconReleased"
	local icon = button:GetAttribute(attr) :: string?
	local label = self:GetIcon()
	local m = label:GetAttribute("__ActionButton_TransparencyMult") :: number
	if icon then
		label.Image = icon
		label.ImageTransparency = transparency * (m or 1)
		attr = activated and "ActionButton_IconColorPressed" or "ActionButton_IconColorReleased"
		local iconColor = (button:GetAttribute(attr) or WHITE_COL3) :: Color3
		label.ImageColor3 = iconColor
	end
	-- Title
	attr = activated and "ActionButton_TitlePressed" or "ActionButton_TitleReleased"
	local title = button:GetAttribute(attr) :: string?
	if title then
		attr = activated and "ActionButton_TitleColorPressed" or "ActionButton_TitleColorReleased"
		local titleColor = (button:GetAttribute(attr) or color) :: Color3
		local label = self:GetTitle()
		local m = (label:GetAttribute("__ActionButton_TransparencyMult") or m) :: number
		label.TextColor3 = titleColor
		label.TextTransparency = transparency * (m or 1)
		label.Text = title
	end
end

local function ConnectButton(self: ActionButton)
	local button = self._Button

	local actionName = self.Name

	local _currentIO: InputObject?
	local _currentIOChanged = false
	local function inputBeganHandler(io: InputObject)
		-- Input did not originally start on the button, ignore
		-- e.g. user is dragging finger across his screen
		if _currentIOChanged then
			return
		end
		_currentIO = io
		self._Pressed = true
		updateAppearance(self)
		self._OnInputChanged:Fire(actionName, Enum.UserInputState.Begin, io)
	end
	cleanup(self, button.InputBegan:Connect(inputBeganHandler))

	local function _inputChangedHandler(io: InputObject)
		if _currentIO == nil then
			_currentIO = io
			_currentIOChanged = true
		end
		self._OnInputChanged:Fire(actionName, Enum.UserInputState.Change, io)
	end
	local function _inputEndedHandler(io: InputObject)
		if _currentIO == io then
			_currentIO = nil
			_currentIOChanged = false
		end
		-- Input did not originally start on the button, ignore
		if not self._Pressed then
			return
		end
		self._Pressed = false
		updateAppearance(self)
		self._OnInputChanged:Fire(actionName, Enum.UserInputState.End, io)
	end

	local function inputChanged(io: InputObject, gpe: boolean): ()
		if io.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if _currentIO ~= nil and io ~= _currentIO then
			return
		end
		if io.UserInputState == Enum.UserInputState.End then
			_inputEndedHandler(io)
			return
		end
		if gpe then
			return
		end
		_inputChangedHandler(io)
	end
	cleanup(self, UserInputService.InputEnded:Connect(inputChanged))
	cleanup(self, UserInputService.InputChanged:Connect(inputChanged))
	cleanup(
		self,
		button.InputChanged:Connect(function(io)
			if self._MouseLeaveEnabled == false then
				return
			end
			_inputChangedHandler(io)
		end)
	)
	cleanup(
		self,
		button.InputEnded:Connect(function(io)
			if self._MouseLeaveEnabled == false then
				return
			end
			_inputEndedHandler(io)
		end)
	)

	--Roblox touch support is wonky. This makes it so it (probably) always looks right.
	-- local function mouseLeaveHandler()
	-- 	if self._MouseLeaveEnabled == false then
	-- 		return
	-- 	end
	-- 	self._Pressed = false
	-- 	updateAppearance(self)
	-- end
	-- cleanup(self, button.MouseLeave:Connect(mouseLeaveHandler))

	cleanup(
		self,
		button.Destroying:Connect(function()
			for _, obj in ipairs(self._cleanup) do
				if typeof(obj) == "RBXScriptConnection" then
					obj:Disconnect()
				elseif typeof(obj) == "Instance" then
					obj:Destroy()
				elseif typeof(obj) == "function" then
					obj()
				end
			end
		end)
	)
end

local function newDefaultButton(name: string): ImageButton
	local newButton
	newButton = Instance.new("ImageButton")
	newButton.Name = `ActionButton`
	newButton.BackgroundTransparency = 1
	newButton.Size = UDim2.new(0.8, 0, 0.8, 0)
	newButton.AnchorPoint = Vector2.new(0.5, 0.5)
	newButton.ImageTransparency = 1
	newButton.Modal = true
	local bg_normal = Instance.new("ImageLabel")
	bg_normal.Name = "bg_normal"
	bg_normal.BackgroundTransparency = 1
	bg_normal.Visible = true
	bg_normal.AnchorPoint = Vector2.new(0.5, 0.5)
	bg_normal.Position = UDim2.fromScale(0.5, 0.5)
	bg_normal.Size = UDim2.fromScale(1, 1)
	bg_normal.ZIndex = -1
	bg_normal.Parent = newButton
	local bg_pressed = Instance.new("ImageLabel")
	bg_pressed.Name = "bg_pressed"
	bg_pressed.BackgroundTransparency = 1
	bg_pressed.Visible = false
	bg_pressed.AnchorPoint = Vector2.new(0.5, 0.5)
	bg_pressed.Position = UDim2.fromScale(0.5, 0.5)
	bg_pressed.Size = UDim2.fromScale(1, 1)
	bg_pressed.ZIndex = -1
	bg_pressed.Parent = newButton

	--Without this the jump button locks in the jump state because the input ends incorrectly. Dont let the button hitboxes overlap the jump button hit box.
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = newButton
	return newButton
end

function ActionButton.new(actionName: string, props: ButtonProperties?)
	-- if not hasTouch() then
	-- 	error("ActionButton.new can only be used when UserInputService.TouchEnabled is true")
	-- end
	local _props = fixProps(props)
	local onInputChanged = Instance.new("BindableEvent")
	local self = new(actionName, newDefaultButton(actionName), onInputChanged)
	cleanup(self, onInputChanged)
	if self._IsTouchButton or typeof(_props.Position) == "UDim2" then
		self:SetPosition(_props.Position)
	end
	self:SetImageReleased(_props.ImageReleased)
	self:SetImagePressed(_props.ImagePressed)
	self:SetTransparencyReleased(_props.TransparencyReleased)
	self:SetTransparencyPressed(_props.TransparencyPressed)
	self:SetColorReleased(_props.ColorReleased)
	self:SetColorPressed(_props.ColorPressed)
	self:SetTitleReleased(_props.TitleReleased)
	self:SetTitlePressed(_props.TitlePressed)
	self:SetIconReleased(_props.IconReleased)
	self:SetIconPressed(_props.IconPressed)
	self:SetIconColorReleased(_props.IconColorReleased)
	self:SetIconColorPressed(_props.IconColorPressed)
	self:SetTitleColorReleased(_props.TitleColorReleased)
	self:SetTitleColorPressed(_props.TitleColorPressed)
	ConnectButton(self)
	if self._IsTouchButton then
		self._Button.Parent = getJumpButton()
	end
	updateAppearance(self)
	return self
end

function ActionButton.prototype.Destroy(self: ActionButton): ()
	self._Button:Destroy()
end

function ActionButton.prototype.AddCallback(
	self: ActionButton,
	callback: (
		actionName: string,
		inputState: Enum.UserInputState,
		inputObject: InputObject
	) -> ()
): RBXScriptConnection
	return self._OnInputChanged.Event:Connect(callback)
end

function ActionButton.prototype.SetPosition(self: ActionButton, pos: (number | UDim2)?): ()
	local _pos: UDim2
	if typeof(pos) == "UDim2" then
		_pos = pos
	else
		if not self._IsTouchButton then
			error("ActionButton.SetPosition can only be used when UserInputService.TouchEnabled is true")
		end
		local slot: number
		if not pos then
			slot = GetNextSlot() :: number
			if not slot then
				error("No open slots available")
			end
		elseif typeof(pos) == "number" then
			slot = pos
		else
			error(`Invalid slot: expected 'nil' or 'number' or 'UDim2', got '{typeof(pos)}'`)
		end
		self._Button:SetAttribute("ActionButton_Slot", slot)
		self._Button.Name = `ActionButton_{slot}`
		_pos = ButtonPositions[slot]
		if not _pos then
			error(`Invalid slot '{pos}'`)
		end
	end
	self._Button.Position = _pos
end

function ActionButton.prototype.GetIcon(self: ActionButton): ImageLabel
	local imageLabel = self._Icon :: ImageLabel
	if not imageLabel then
		local new = Instance.new("ImageLabel")
		imageLabel = new
		new.Name = "icon"
		new.AnchorPoint = Vector2.new(0.5, 0.5)
		new.Position = UDim2.new(0.5, 0, 0.5, 0)
		new.BackgroundTransparency = 1
		new.ScaleType = Enum.ScaleType.Fit
		new.Size = UDim2.new(0.55, 0, 0.55, 0)
		new:SetAttribute("__ActionButton_TransparencyMult", 0.4)
		new.Visible = true
		self._Icon = new
		new.Parent = self._Button
	end
	return imageLabel
end

function ActionButton.prototype.SetImage(self: ActionButton, image: string?)
	local button = self._Button
	button:SetAttribute("ActionButton_ImageReleased", image)
	button:SetAttribute("ActionButton_ImagePressed", image)
	updateAppearance(self)
end

function ActionButton.prototype.SetImageReleased(self: ActionButton, image: string?)
	local button = self._Button
	local label = button:FindFirstChild("bg_normal") :: ImageLabel
	label.Image = image
	-- button:SetAttribute("ActionButton_ImageReleased", image)
	-- if not self._Pressed then
	-- 	updateAppearance(self)
	-- end
end

function ActionButton.prototype.SetImagePressed(self: ActionButton, image: string?)
	local button = self._Button
	local label = button:FindFirstChild("bg_pressed") :: ImageLabel
	label.Image = image
	-- button:SetAttribute("ActionButton_ImagePressed", image)
	-- if self._Pressed then
	-- 	updateAppearance(self)
	-- end
end

function ActionButton.prototype.SetTransparency(self: ActionButton, transparency: number)
	local button = self._Button
	button:SetAttribute("ActionButton_TransparencyPressed", transparency)
	button:SetAttribute("ActionButton_TransparencyReleased", transparency)
	updateAppearance(self)
end

function ActionButton.prototype.SetTransparencyReleased(self: ActionButton, transparency: number)
	local button = self._Button
	button:SetAttribute("ActionButton_TransparencyReleased", transparency)
	if not self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetTransparencyPressed(self: ActionButton, transparency: number)
	local button = self._Button
	button:SetAttribute("ActionButton_TransparencyPressed", transparency)
	if self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetColor(self: ActionButton, color: Color3)
	local button = self._Button
	button:SetAttribute("ActionButton_ColorReleased", color)
	button:SetAttribute("ActionButton_ColorPressed", color)
	updateAppearance(self)
end

function ActionButton.prototype.SetColorReleased(self: ActionButton, color: Color3)
	local button = self._Button
	button:SetAttribute("ActionButton_ColorReleased", color)
	if not self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetColorPressed(self: ActionButton, color: Color3)
	local button = self._Button
	button:SetAttribute("ActionButton_ColorPressed", color)
	if self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetTitle(self: ActionButton, title: string?)
	local button = self._Button
	button:SetAttribute("ActionButton_TitlePressed", title)
	button:SetAttribute("ActionButton_TitleReleased", title)
	updateAppearance(self)
end

function ActionButton.prototype.SetTitleReleased(self: ActionButton, title: string?)
	local button = self._Button
	button:SetAttribute("ActionButton_TitleReleased", title)
	if not self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetTitlePressed(self: ActionButton, title: string?)
	local button = self._Button
	button:SetAttribute("ActionButton_TitlePressed", title)
	if self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetTitleColor(self: ActionButton, color: Color3)
	local button = self._Button
	button:SetAttribute("ActionButton_TitleColorPressed", color)
	button:SetAttribute("ActionButton_TitleColorReleased", color)
	updateAppearance(self)
end

function ActionButton.prototype.SetTitleColorReleased(self: ActionButton, color: Color3)
	local button = self._Button
	button:SetAttribute("ActionButton_TitleColorReleased", color)
	if not self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetTitleColorPressed(self: ActionButton, color: Color3)
	local button = self._Button
	button:SetAttribute("ActionButton_TitleColorPressed", color)
	if self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.GetTitle(self: ActionButton): TextLabel
	local textLabel = self._Title :: TextLabel
	if not textLabel then
		local new = Instance.new("TextLabel")
		textLabel = new
		new.Name = "title"
		new.AnchorPoint = Vector2.new(0.5, 0.5)
		new.Position = UDim2.new(0.5, 0, 0.5, 0)
		new.BackgroundTransparency = 1
		new.Size = UDim2.new(0.75, 0, 0.45, 0)
		new.Font = Enum.Font.SourceSansBold
		new.TextScaled = true
		new.TextTransparency = 0.5
		new.TextColor3 = Color3.new(255, 255, 255)
		new.TextXAlignment = Enum.TextXAlignment.Center
		new.TextYAlignment = Enum.TextYAlignment.Center
		self._Title = new
		new.Parent = self._Button
	end
	return textLabel
end

function ActionButton.prototype.SetIcon(self: ActionButton, image: string?)
	local button = self._Button
	button:SetAttribute("ActionButton_IconPressed", image)
	button:SetAttribute("ActionButton_IconReleased", image)
	updateAppearance(self)
end

function ActionButton.prototype.SetIconReleased(self: ActionButton, image: string?)
	local button = self._Button
	button:SetAttribute("ActionButton_IconReleased", image)
	if not self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetIconPressed(self: ActionButton, image: string?)
	local button = self._Button
	button:SetAttribute("ActionButton_IconPressed", image)
	if self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetIconColor(self: ActionButton, color: Color3)
	local button = self._Button
	button:SetAttribute("ActionButton_IconColorReleased", color)
	button:SetAttribute("ActionButton_IconColorPressed", color)
	updateAppearance(self)
end

function ActionButton.prototype.SetIconColorReleased(self: ActionButton, color: Color3)
	local button = self._Button
	button:SetAttribute("ActionButton_IconColorReleased", color)
	if not self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetIconColorPressed(self: ActionButton, color: Color3)
	local button = self._Button
	button:SetAttribute("ActionButton_IconColorPressed", color)
	if self._Pressed then
		updateAppearance(self)
	end
end

function ActionButton.prototype.SetCustom(self: ActionButton, frame: GuiObject): ()
	for _, obj in ipairs(self._Button:GetChildren()) do
		if obj:IsA("GuiObject") then
			obj.BackgroundTransparency = 1
			if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
				obj.ImageTransparency = 1
			elseif obj:IsA("TextLabel") or obj:IsA("TextButton") then
				obj.TextTransparency = 1
			end
		end
	end
	for _, i in ipairs(frame:GetDescendants()) do
		if i:IsA("GuiObject") then
			i.Active = false
		end
	end
	self:SetTransparency(1)
	self:SetTransparencyPressed(1)
	self:SetTransparencyReleased(1)
	frame.Parent = self._Button
	frame.Size = UDim2.fromScale(1, 1)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
end

function ActionButton.prototype.GetUICorner(self: ActionButton): UICorner?
	return self._Button:FindFirstChildWhichIsA("UICorner")
end

function ActionButton.prototype.GetButton(self: ActionButton): ImageButton
	return self._Button
end

function ActionButton.prototype.SetMouseLeaveEnabled(self: ActionButton, enabled: boolean): ()
	local button = self._Button
	button.Active = enabled
	self._MouseLeaveEnabled = false
end

function ActionButton.prototype:SetToggled(toggled: boolean): ()
	local old = self._Toggled
	self._Toggled = toggled
	if old ~= toggled then
		updateAppearance(self)
	end
end

function ActionButton.prototype:IsPressed(): boolean
	return self._Pressed
end

function ActionButton.prototype:IsToggled(): boolean
	return self._Toggled
end

function ActionButton.prototype:IsActivated(): boolean
	return self._Pressed or self._Toggled
end

return ActionButton
