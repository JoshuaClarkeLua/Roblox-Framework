--!strict
local UserInputService = game:GetService("UserInputService")
local Fusion = require(script.Parent.Parent.Parent.Fusion)

-- Fusion Imports
local New = Fusion.New
local Hydrate = Fusion.Hydrate
local Ref = Fusion.Ref
local Cleanup = Fusion.Cleanup
local Children = Fusion.Children
local Out: any = Fusion.Out
local OnEvent = Fusion.OnEvent
local OnChange = Fusion.OnChange
--
local Value = Fusion.Value
local Computed = Fusion.Computed
local ForPairs = Fusion.ForPairs
local ForKeys = Fusion.ForKeys
local ForValues = Fusion.ForValues
local Observer = Fusion.Observer
--
local Tween = Fusion.Tween
local Spring = Fusion.Spring
--
type Value<T> = Fusion.Value<T>
type Computed<T> = Fusion.Computed<T>
type ForPairs<KO, VO> = Fusion.ForPairs<KO, VO>
type ForKeys<KI, KO> = Fusion.ForKeys<KI, KO>
type ForValues<VI, VO> = Fusion.ForValues<VI, VO>
type Observer = Fusion.Observer
type Tween<T> = Fusion.Tween<T>
type Spring<T> = Fusion.Spring<T>
type StateObject<T> = Fusion.StateObject<T>
type CanBeState<T> = Fusion.CanBeState<T>
type Symbol = Fusion.Symbol
--

local INDICATOR_THICKNESS = 0.025
local GRADIENT_SEQ = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 0, 0)),
	ColorSequenceKeypoint.new(1, Color3.fromHSV(0, 0, 1)),
})
local MOUSE_MOVEMENT = {
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.Touch] = true,
}
local BUTTON_DOWN_UP = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}

local function getNormalizedXY(origin: Vector2, size: Vector2, pos: Vector2 | Vector3): (number, number)
	local x = (pos.X - origin.X) / size.X
	local y = (pos.Y - origin.Y) / size.Y
	return math.clamp(x, 0, 1), math.clamp(y, 0, 1)
end

local current: {
	slider: GuiObject,
	val: Value<number>,
	xAxis: boolean,
}? = nil

local function updateCurrent(obj: InputObject): ()
	if current == nil then return end
	local x, y = getNormalizedXY(current.slider.AbsolutePosition, current.slider.AbsoluteSize, obj.Position)
	local _val = current.xAxis and x or y
	_val = 1 - _val
	current.val:set(_val)
end

do
	UserInputService.InputChanged:Connect(function(obj: InputObject)
		if current == nil then return end
		if not MOUSE_MOVEMENT[obj.UserInputType] then return end
		updateCurrent(obj)
	end)
	UserInputService.InputEnded:Connect(function(obj: InputObject)
		if not BUTTON_DOWN_UP[obj.UserInputType] then return end
		current = nil
	end)
end

return function(
	props: {
		hue: StateObject<number>,
		saturation: StateObject<number>,
		xAxis: boolean?,
	}
)
	local val = Value(1)

	local slider
	slider = New("TextButton")({
		Name = "SLIDER",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		TextTransparency = 1,
		Text = "",
		AutoButtonColor = false,

		[OnEvent "InputBegan"] = function(obj: InputObject)
			if not BUTTON_DOWN_UP[obj.UserInputType] then return end
			current = {
				slider = slider,
				val = val,
				xAxis = props.xAxis or false,
			}
			updateCurrent(obj)
		end,

		[Children] = New("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Computed(function()
				return Color3.fromHSV(props.hue:get(), props.saturation:get(), 1)
			end),
			[Children] = {
				New("UICorner")({
					CornerRadius = UDim.new(1, 0),
				}),
				New("UIGradient")({
					Color = GRADIENT_SEQ,
					Rotation = props.xAxis and 0 or -90,
				}),
				New("Frame")({
					Name = "INDICATOR",
					BackgroundColor3 = Color3.fromRGB(238, 236, 255),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Size = (function()
						if props.xAxis then
							return UDim2.fromScale(INDICATOR_THICKNESS, 1.2)
						else
							return UDim2.fromScale(1.2, INDICATOR_THICKNESS)
						end
					end)(),
					Position = Computed(function()
						if props.xAxis then
							return UDim2.fromScale(1 - val:get(), 0.5)
						else
							return UDim2.fromScale(0.5, 1 - val:get())
						end
					end),

					[Children] = {
						New("UICorner")({
							CornerRadius = UDim.new(1, 0),
						}),
						New("UIStroke")({
							Thickness = 1.5,
							Color = Color3.new(0, 0, 0),
						}),
					},
				}),
			},
		}),
	}) :: TextButton

	return slider, val
end
