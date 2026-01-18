local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local FusionUtil = require(script.Parent.Parent)
local Fusion = require(ReplicatedStorage.Packages.Fusion)

export type InputType = 'MouseKeyboard' | 'Gamepad' | 'Touch'
export type Props = {
	preferredInput: FusionUtil.Value<InputType>,
	keys: Fusion.UsedAs<{ [InputType]: Fusion.UsedAs<Enum.KeyCode | Enum.UserInputType>? }>,
	controlColor: Fusion.UsedAs<Color3>?,
	backgroundColor: Fusion.UsedAs<Color3>?,
	Font: Fusion.UsedAs<Font | Enum.Font>?,
	BackgroundTransparency: Fusion.UsedAs<number>?,
}

local INPUT_TYPE_IMG = {
	[Enum.UserInputType.MouseButton1] = Assets.asphalt.img.core.controls.mouse_left_64,
	-- [Enum.UserInputType.MouseButton2] = Assets.asphalt.img.core.controls.mouse_right_64,
	-- [Enum.UserInputType.MouseButton3] = Assets.asphalt.img.core.controls.mouse_middle_64,
	[Enum.UserInputType.Touch] = Assets.asphalt.img.core.controls.Pointing_Hand_Flat_White_64,
}

local DEFAULT_FONT = Font.fromId(11598121416, Enum.FontWeight.ExtraBold)

return function(scope: FusionUtil.ScopeFusion)
	return function(props: Props)
		return scope:Computed(function(use, scope)
			local input = use(props.preferredInput)
			local key = use(use(props.keys)[input] :: any)
			if not key or typeof(key) ~= "EnumItem" then return {} end
			local img, str
			if key.EnumType == Enum.KeyCode then
				img = UserInputService:GetImageForKeyCode(key)
				if img == '' then
					img = nil
					str = UserInputService:GetStringForKeyCode(key)
				end
			elseif key.EnumType == Enum.UserInputType then
				img = INPUT_TYPE_IMG[key]
			end
			local inst: GuiObject & (ImageLabel | TextLabel)
			if img then
				local label = scope:New 'ImageLabel' {
					BackgroundTransparency = INPUT_TYPE_IMG[key] and props.BackgroundTransparency or 1,
					BackgroundColor3 = (if INPUT_TYPE_IMG[key] then props.backgroundColor else props.controlColor) or Color3.new(0,0,0),
					ImageColor3 = (if INPUT_TYPE_IMG[key] then props.controlColor else props.backgroundColor) or Color3.new(1,1,1),
					ImageTransparency = if not INPUT_TYPE_IMG[key] then props.BackgroundTransparency else nil,
					Image = img,
					Size = UDim2.fromScale(1, 1),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ScaleType = Enum.ScaleType.Fit,
				}
				inst = label
			elseif str then
				local label = scope:New 'TextLabel' {
					BackgroundTransparency = props.BackgroundTransparency or 1,
					BackgroundColor3 = props.backgroundColor or Color3.new(0,0,0),
					TextColor3 = props.controlColor or Color3.new(1,1,1),
					Text = str,
					FontFace = props.Font or DEFAULT_FONT,
					TextScaled = true,
				}
				inst = label
			end
			inst.BackgroundTransparency = 1
			inst.Size = UDim2.fromScale(1, 1)
			inst.AnchorPoint = Vector2.new(0.5, 0.5)
			inst.Position = UDim2.fromScale(0.5, 0.5)
			return inst
		end)
	end
end
