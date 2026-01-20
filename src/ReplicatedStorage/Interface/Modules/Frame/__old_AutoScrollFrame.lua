-- JCL
--!strict
local Functions = require(script.Parent.Parent.Functions)
local Fusion = require(script.Parent.Parent.Parent.Fusion)
local HelperUtil = require(script.Parent.Parent.Parent.HelperUtil)
local Promise = require(script.Parent.Parent.Parent.Promise)
local Trove = require(script.Parent.Parent.Parent.Trove)

-- Fusion Imports
local New = Fusion.New
local Hydrate = Fusion.Hydrate
local Ref = Fusion.Ref
local Cleanup = Fusion.Cleanup
local Children = Fusion.Children
local Out = Fusion.Out :: any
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

type Promise = typeof(Promise.new(...))

local function getAnchorPoint(
	defaultAnchorPoint: Vector2,
	scrollDirection: Enum.FillDirection,
	invert: boolean,
	isClone: boolean?
): Vector2
	local one = isClone and 0 or 1
	local zero = isClone and 1 or 0
	return Vector2.new(
		if scrollDirection == Enum.FillDirection.Horizontal then (if invert then one else zero) else defaultAnchorPoint.X,
		if scrollDirection == Enum.FillDirection.Vertical then (if invert then one else zero) else defaultAnchorPoint.Y
	)
end

local function getStartPos(defaultPos: UDim2, scrollDirection: Enum.FillDirection, invert: boolean): UDim2
	return UDim2.fromScale(
		if scrollDirection == Enum.FillDirection.Horizontal then (if invert then 1 else 0) else defaultPos.X.Scale,
		if scrollDirection == Enum.FillDirection.Vertical then (if invert then 1 else 0) else defaultPos.Y.Scale
	)
end

local function getEndPos(size: Vector2, startPos: UDim2, scrollDirection: Enum.FillDirection, invert: boolean): UDim2
	return startPos
		+ UDim2.fromOffset(
			if scrollDirection == Enum.FillDirection.Horizontal then (if invert then -size.X else size.X) else 0,
			if scrollDirection == Enum.FillDirection.Vertical then (if invert then -size.Y else size.Y) else 0
		)
end

local SPEED = 100 -- pixels per second
return function(obj: GuiObject & { [any]: any })
	return function(props: {
		enabled: StateObject<boolean>,
		children: CanBeState<{ GuiObject | ViewportFrame }>,
		scrollDirection: Enum.FillDirection,
		invert: boolean?,
		speed: number?,
	})
		local invert = props.invert == true
		local useX = props.scrollDirection == Enum.FillDirection.Horizontal
		local AnchorPoint = obj.AnchorPoint
		local Position = obj.Position
		local startPos = getStartPos(Position, props.scrollDirection, invert)
		local currentAnimPromise: Promise?

		local clone = Hydrate(obj:Clone())({
			Visible = props.enabled,
			Parent = obj.Parent,
			AnchorPoint = getAnchorPoint(AnchorPoint, props.scrollDirection, invert, true),
			Position = startPos,
			[Children] = ForValues(props.children, function(vpf)
				return vpf:Clone()
			end, Fusion.cleanup),
		}) :: GuiObject
		Hydrate(obj)({
			AnchorPoint = getAnchorPoint(AnchorPoint, props.scrollDirection, invert),
			Position = startPos,
			[Children] = props.children,
		})

		local function getTweenInfo(size: Vector2): TweenInfo
			local len = (useX and size.X or size.Y) / (props.speed or SPEED)
			return TweenInfo.new(len, Enum.EasingStyle.Linear)
		end

		local function startScroll(size: Vector2): Promise
			return Promise.new(function(_, _, onCancel: ((() -> ())?) -> ())
				local tweenInfo = getTweenInfo(size)
				local endPos = getEndPos(size, startPos, props.scrollDirection, invert)
				local trove = Trove.new()
				onCancel(function()
					trove:Destroy()
					obj.Position = startPos
					clone.Position = startPos
				end)
				while not onCancel() do
					obj.Position = startPos
					clone.Position = startPos
					local tween1 = HelperUtil.tween(obj, tweenInfo, {
						Position = endPos,
					})
					local tween2 = HelperUtil.tween(clone, tweenInfo, {
						Position = endPos,
					})
					trove:AddPromise(Promise.all({
						tween1,
						tween2,
					})):await()
				end
			end)
		end

		local function updateAnim(): ()
			if currentAnimPromise then
				currentAnimPromise:cancel()
				currentAnimPromise = nil
			end
			-- Get the size here because it triggers the changed event when queried
			-- Idk, don't ask me, it's the fucking roblox devs
			local absSize = obj.AbsoluteSize -- do NOT move fucker
			if props.enabled:get() then
				currentAnimPromise = startScroll(absSize)
			end
		end
		Functions.observe(props.enabled, updateAnim)
		if typeof((props.children :: any).get) == "function" then
			Functions.observe(props.children :: StateObject<any>, updateAnim)
		end
	end
end
