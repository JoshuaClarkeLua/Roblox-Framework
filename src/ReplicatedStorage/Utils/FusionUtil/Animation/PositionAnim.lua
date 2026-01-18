-- JCL
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Functions = require(script.Parent.Parent.Functions)
local Fusion = require(ReplicatedStorage.Packages.Fusion)

export type props = {
	enabled: Fusion.UsedAs<boolean>,
	position: {
		start: Fusion.UsedAs<UDim2> | UDim2,
		final: Fusion.UsedAs<UDim2> | UDim2,
	}?,
	anchor: {
		start: Fusion.UsedAs<Vector2> | Vector2,
		final: Fusion.UsedAs<Vector2> | Vector2,
	}?,
	delay: Fusion.UsedAs<number>?,
	duration: Fusion.UsedAs<number>?,
	easingStyle: Fusion.UsedAs<Enum.EasingStyle>?,
	easingDir: Fusion.UsedAs<Enum.EasingDirection>?,
	numRepeat: Fusion.UsedAs<number>?,
	reverses: Fusion.UsedAs<boolean>?,
	tween: Fusion.UsedAs<TweenInfo>?,
}
export type Scope = Functions.ScopeForce<{ Hydrate: Functions.HydrateFn, Computed: Functions.ComputedFn, Tween: Functions.TweenFn }>

local EASING_STYLE = Enum.EasingStyle.Quint
local EASING_DIR = Enum.EasingDirection.Out
local TWEEN_TIME = 0.1
local TWEENINFO = TweenInfo.new(TWEEN_TIME, EASING_STYLE, EASING_DIR)

return function(scope: Scope, frame: GuiObject)
	return function(props: props)
		local _props = {
			[Fusion.Children] = {},
		}
		local tweenInfo: Fusion.UsedAs<TweenInfo> = TWEENINFO

		if props.tween then
			tweenInfo = props.tween
		elseif props.delay ~= nil or props.duration ~= nil or props.easingStyle ~= nil or props.easingDir ~= nil then
			tweenInfo = scope:Computed(function(use, scope)
				return TweenInfo.new(
					use(props.duration) or TWEEN_TIME,
					use(props.easingStyle) or EASING_STYLE,
					use(props.easingDir) or EASING_DIR,
					use(props.numRepeat) or 0,
					use(props.reverses) or false,
					use(props.delay) or 0
				)
			end)
		end

		if props.position ~= nil and props.position.start and props.position.final then
			local posTween = scope:Tween(
				scope:Computed(function(use, scope)
					if use(props.enabled) then
						return use(props.position.final)
					end
					return use(props.position.start)
				end),
				tweenInfo
			)
			_props.Position = posTween
		end

		if props.anchor ~= nil and props.anchor.start and props.anchor.final then
			local anchorTween = scope:Tween(
				scope:Computed(function(use, scope)
					if use(props.enabled) then
						return use(props.anchor.final)
					end
					return use(props.anchor.start)
				end),
				tweenInfo
			)
			_props.AnchorPoint = anchorTween
		end

		scope:Hydrate(frame)(_props)
	end
end
