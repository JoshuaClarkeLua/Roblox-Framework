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
	active: Value<boolean>?,
	slider: GuiObject,
	val: Value<number>,
	xAxis: boolean,
	invert: boolean?,
	modifier: ((value: number) -> ())?,
}? = nil

local function updateCurrent(obj: InputObject): ()
	if current == nil then return end
	local pos = current.slider.AbsolutePosition
	local size = current.slider.AbsoluteSize
	local x, y = getNormalizedXY(pos, size, obj.Position)
	local _val = current.xAxis and x or y
	_val = _val
	if current.invert then
		_val = 1 - _val
	end
	if current.modifier then
		_val = current.modifier(_val)
	end
	current.val:set(_val)
end

do
	UserInputService.InputChanged:Connect(function(obj: InputObject)
		if current == nil then return end
		if not MOUSE_MOVEMENT[obj.UserInputType] then return end
		if current and current.active then
			current.active:set(true)
		end
		updateCurrent(obj)
	end)
	UserInputService.InputEnded:Connect(function(obj: InputObject)
		if not BUTTON_DOWN_UP[obj.UserInputType] then return end
		if current and current.active then
			current.active:set(false)
		end
		current = nil
	end)
end

return function(props: {
	Container: GuiObject,
	Indicator: GuiObject,
	Button: GuiObject,
	--
	active: Value<boolean>?,
	xAxis: boolean?,
	invert: boolean?,
	--
	modifier: ((value: number) -> ())?,
}): Value<number>
	local value = Value(.5)

	local function onInputBegan(obj: InputObject)
		if not BUTTON_DOWN_UP[obj.UserInputType] then return end
		if props.active then
			props.active:set(true)
		end
		current = {
			active = props.active,
			slider = props.Container,
			val = value,
			xAxis = props.xAxis or false,
			invert = props.invert,
			modifier = props.modifier,
		}
		updateCurrent(obj)
	end

	
	Hydrate(props.Button) {
		[OnEvent "InputBegan"] = onInputBegan,
	}
	Hydrate(props.Container) {
		[Children] = Hydrate(props.Indicator) {
			AnchorPoint = Vector2.new(.5,.5),
			Position = Computed(function()
				local val = value:get()
				if props.invert then
					val = 1 - val
				end
				if props.xAxis then
					return UDim2.fromScale(val, 0.5)
				else
					return UDim2.fromScale(0.5, val)
				end
			end),
		},
	}
	return value
end
