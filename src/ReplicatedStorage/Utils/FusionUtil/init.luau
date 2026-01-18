local Functions = require(script.Functions)
local SideHideAnim = require(script.Animation.SideHideAnim)
local ButtonBase = require(script.Button.ButtonBase)
local PositionAnim = require(script.Animation.PositionAnim)
local ScaleAnim = require(script.Animation.ScaleAnim)
local tableValuesToState = require(script.State.tableValuesToState)

export type Value<T> = Functions.Value<T>
export type TableAny = Functions.TableAny
export type ScopeAny = Functions.ScopeAny
export type ScopeForce<T> = Functions.ScopeForce<T>
export type ScopeFusion = Functions.ScopeFusion

export type deriveScope = Functions.deriveScope
export type doCleanup = Functions.doCleanup
export type innerScope = Functions.innerScope
export type ObserverFn = Functions.ObserverFn
export type ComputedFn = Functions.ComputedFn
export type ForKeysFn = Functions.ForKeysFn
export type ForPairsFn = Functions.ForPairsFn
export type ForValuesFn = Functions.ForValuesFn
export type ValueFn = Functions.ValueFn
export type HydrateFn = Functions.HydrateFn
export type NewFn = Functions.NewFn
export type TweenFn = Functions.TweenFn
export type SpringFn = Functions.SpringFn

--[=[
	@class FusionUtil

	Contains a collection of Fusion components and utilities.
]=]
return {
	Animation = {
		SideHideAnim = SideHideAnim,
		PositionAnim = PositionAnim,
		ScaleAnim = ScaleAnim,
	},
	Button = {
		ButtonBase = ButtonBase,
		-- SliderButton = SliderButton,
	},

	get = Functions.get,
	setValueOrFunc = Functions.setValueOrFunc,
	queueTableUpdate = Functions.queueTableUpdate,
	isA = Functions.isA,
	scoped = Functions.scoped,

	tableValuesToState = tableValuesToState,
}