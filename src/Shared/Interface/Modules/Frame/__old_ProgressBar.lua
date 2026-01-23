--!strict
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

return function(obj: GuiObject)
	local clip = obj:FindFirstChild('Clip')
	assert(clip, `Invalid ProgressBar UI: '{obj:GetFullName()}' missing 'Clip' GuiObject`)
	local fill = clip:FindFirstChild('Fill')
	assert(fill, `Invalid ProgressBar UI: '{clip:GetFullName()}' missing 'Fill' GuiObject`)
	return function(props: {
		progress: StateObject<number>,
		tween: CanBeState<TweenInfo>?,
	})
		local progress = Computed(function()
			return math.clamp(props.progress:get(), 0, 1)
		end)
		local clipSize = Computed(function()
			return UDim2.fromScale(progress:get(), 1)
		end)
		local fillSize = Computed(function()
			local p = progress:get()
			return UDim2.fromScale(p == 0 and 0 or 1 / p, 1)
		end)
		Hydrate(clip) {
			AnchorPoint = Vector2.new(0, 0.5),
			Size = props.tween and Tween(clipSize, props.tween :: TweenInfo) or clipSize,
		}
		Hydrate(fill) {
			AnchorPoint = Vector2.new(0, .5),
			Size = props.tween and Tween(fillSize, props.tween :: TweenInfo) or fillSize,
		}
	end
end
