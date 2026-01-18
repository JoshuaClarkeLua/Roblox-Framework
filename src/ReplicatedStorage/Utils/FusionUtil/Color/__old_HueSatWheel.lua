--!strict
--[[
	@JCL
	(discord: jcl.)
]]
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

local function getHueFromXY(x: number, y: number): number
	return math.atan2(0.5 - x, y - 0.5) / (2 * math.pi) + 0.5
end
local function getSatFromXY(x: number, y: number): number
	return math.sqrt((x - 0.5) ^ 2 + (y - 0.5) ^ 2) * 2
end
local function getXYFromHueSat(hue: number, sat: number): (number, number)
	local x = math.sin(hue * 2 * math.pi) * sat / 2 + 0.5
	local y = 0.5 - math.cos(hue * 2 * math.pi) * sat / 2
	return x, y
end 
local function getNormalizedXY(origin: Vector2, size: Vector2, pos: Vector2 | Vector3): (number, number)
	local x = (pos.X - origin.X) / size.X
	local y = (pos.Y - origin.Y) / size.Y
	return x, y
end


local current: {
	wheel: GuiButton,
	hue: Value<number>,
	sat: Value<number>,
}? = nil

local function updateCurrent(obj: InputObject): ()
	if current == nil then return end
	local _x, _y = getNormalizedXY(current.wheel.AbsolutePosition, current.wheel.AbsoluteSize, obj.Position)
	current.hue:set(getHueFromXY(_x, _y))
	current.sat:set(math.min(getSatFromXY(_x, _y), 1))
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

return function(props: {
	imageId: number,
})
	local hue = Value(0)
	local sat = Value(0)

	local colorWheel
	colorWheel = New("TextButton")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutoButtonColor = false,

		[OnEvent("InputBegan")] = function(obj: InputObject)
			if not BUTTON_DOWN_UP[obj.UserInputType] then return end
			current = {
				wheel = colorWheel,
				hue = hue,
				sat = sat,
			}
			updateCurrent(obj)
		end,

		[Children] = {
			New("ImageLabel")({
				Size = UDim2.fromScale(1, 1),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = `rbxassetid://{props.imageId}`,
				ScaleType = Enum.ScaleType.Fit,
			}),
			New("Frame")({
				Size = UDim2.fromScale(0.07, 0.07),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = Computed(function()
					return UDim2.fromScale(getXYFromHueSat(hue:get(), sat:get()))
				end),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BackgroundTransparency = 0.6,
				[Children] = New("UICorner")({
					CornerRadius = UDim.new(1, 0),
				}),
			}),
		},
	}) :: ImageButton

	return colorWheel, hue, sat
end
