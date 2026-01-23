-- JCL
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Functions = require(script.Parent.Parent.Functions)

export type props = {
	enabled: Fusion.UsedAs<boolean>,
	rotationStart: Fusion.UsedAs<number>?,
	rotation: Fusion.UsedAs<number>?,
	scale: Fusion.UsedAs<number>?,
	scaleStart: Fusion.UsedAs<number>?,
	delay: Fusion.UsedAs<number>?,
	duration: Fusion.UsedAs<number>?,
	easingStyle: Fusion.UsedAs<Enum.EasingStyle>?,
	easingDir: Fusion.UsedAs<Enum.EasingDirection>?,
	tween: Fusion.UsedAs<TweenInfo>?,
}
export type Scope = Functions.ScopeForce<{ New: Functions.NewFn, Hydrate: Functions.HydrateFn, Computed: Functions.ComputedFn, Tween: Functions.TweenFn }>

local EASING_STYLE = Enum.EasingStyle.Quint
local EASING_DIR = Enum.EasingDirection.Out
local TWEEN_TIME = 0.15
local TWEENINFO = TweenInfo.new(TWEEN_TIME, EASING_STYLE, EASING_DIR)

return function(scope: Scope, frame: GuiObject)
	return function(props: props)
		local _props = {
			[Fusion.Children] = {},
		}
		local tweenInfo: Fusion.UsedAs<TweenInfo> = TWEENINFO
		local _rotationStart = props.rotationStart or frame.Rotation
		local _scaleStart = props.scaleStart or 1

		if props.tween then
			tweenInfo = props.tween
		elseif props.delay ~= nil or props.duration ~= nil or props.easingStyle ~= nil or props.easingDir ~= nil then
			tweenInfo = scope:Computed(function(use, scope)
				return TweenInfo.new(
					use(props.duration) or TWEEN_TIME,
					use(props.easingStyle) or EASING_STYLE,
					use(props.easingDir) or EASING_DIR,
					0,
					false,
					use(props.delay) or 0
				)
			end)
		end

		if props.rotation ~= nil and props.rotation ~= _rotationStart then
			local rotTween = scope:Tween(
				scope:Computed(function(use, scope)
					local start = use(_rotationStart) :: number
					return use(props.enabled) and start + use(props.rotation) or start
				end),
				tweenInfo
			)
			_props.Rotation = rotTween
		end

		if props.scale ~= nil then
			local scaleTween = scope:Tween(
				scope:Computed(function(use, scope)
					local scale = use(props.scale)
					return use(props.enabled) and scale or use(_scaleStart)
				end),
				tweenInfo
			)
			table.insert(
				_props[Fusion.Children],
				scope:New("UIScale")({
					Scale = scaleTween,
				})
			)
		end

		scope:Hydrate(frame)(_props)
	end
end
