-- JCL
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Sound = require(ReplicatedStorage.Modules.Sound)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local ScaleAnim = require(script.Parent.Parent.Animation.ScaleAnim)
local Functions = require(script.Parent.Parent.Functions)

export type Scope = ScaleAnim.Scope & Functions.ScopeForce<{
	Value: Functions.ValueFn,
	Computed: Functions.ComputedFn,
	Hydrate: Functions.HydrateFn,
}>
export type ButtonProps = {
	enabled: Fusion.UsedAs<boolean>?, -- true
	hover: Fusion.StateObject<boolean>?,
	down: Fusion.StateObject<boolean>?,
	selected: Fusion.StateObject<boolean>?,
	animsEnabled: Fusion.StateObject<boolean>?,
	autoAnimate: boolean?, -- true
	animatedFrame: GuiObject?,
	downScale: Fusion.UsedAs<number>?,
	hoverScale: Fusion.UsedAs<number>?,
	downRotate: Fusion.UsedAs<number>?,
	hoverRotate: Fusion.UsedAs<number>?,
	onHoverStart: () -> ()?,
	onHoverStop: () -> ()?,
	onDownStart: () -> ()?,
	onDownStop: () -> ()?,
	onClicked: () -> ()?,
}

local trySet = Functions.trySet
local ANIM_SCALE = {
	HOVER = 1.05,
	DOWN = 0.95,
}
local ANIM_ROT = {
	HOVER = 0,
	DOWN = 0,
}

local sfx = SoundService:FindFirstChild("SFX")
local HOVER_SOUND = "rbxassetid://119354387183704"
local CLICK_SOUND = "rbxassetid://15675032796"
local hoverSound = Sound.new(HOVER_SOUND, {
	Volume = 1,
	PlaybackSpeed = 1.75,
	-- TimePosition = 0.015,
	SoundGroup = sfx,
})
local clickSound = Sound.new(CLICK_SOUND, {
	Volume = 1,
	PlaybackSpeed = 1.05,
	-- TimePosition = 0.005,
	SoundGroup = sfx,
})

return function(scope: Scope, btn: GuiButton)
	return function(
		props: ButtonProps
	)
		local _props = {
			Active = props.enabled ~= nil and props.enabled or true,
		}
		local down: (Fusion.StateObject<boolean> | Functions.Value<boolean>)? = props.down
		local hover: (Fusion.StateObject<boolean> | Functions.Value<boolean>)? = props.hover
		local isDown = false
		local isHover = false

		-- onDownStart
		local onDownStart = props.onDownStart
		props.onDownStart = function()
			clickSound:Play()
			if onDownStart then
				onDownStart()
			end
		end
		local onHoverStart = props.onHoverStart
		props.onHoverStart = function()
			hoverSound:Play()
			if onHoverStart then
				onHoverStart()
			end
		end
		--

		if props.autoAnimate ~= false then
			local animFrame = props.animatedFrame or btn
			local initRot = animFrame.Rotation
			if down == nil then
				down = scope:Value(false)
			end
			if hover == nil then
				hover = scope:Value(false)
			end
			local _hover = scope:Computed(function(use, scope)
				return use(hover) or use(props.selected)
			end)
			ScaleAnim(scope, animFrame)({
				enabled = scope:Computed(function(use, scope)
				if props.animsEnabled and not use(props.animsEnabled) then
					return false
				end
				return use(down) or use(_hover)
				end),
				scale = scope:Computed(function(use, scope)
				if use(down) then
					return use(props.downScale) or ANIM_SCALE.DOWN
				end
				return use(props.hoverScale) or ANIM_SCALE.HOVER
				end),
				rotationStart = initRot,
				rotation = scope:Computed(function(use, scope)
					if use(down) then
						return use(props.downRotate) or ANIM_ROT.DOWN
					end
					return use(props.hoverRotate) or ANIM_ROT.HOVER
				end),
			})
		end

		local hoverStroke = btn:FindFirstChild("hover_stroke", true)
		if hoverStroke then
			scope:Hydrate(hoverStroke) {
				Enabled = hover,
			}
		end

		if hover ~= nil or down ~= nil or props.onHoverStart ~= nil then
			local hoverIO: InputObject?
			local function handleHoverStart(): ()
				if hover then
					trySet(hover, true)
				end
				if isHover == false and props.onHoverStart then
					props.onHoverStart()
				end
				isHover = true
			end
			local function handleHoverStop(): ()
				hoverIO = nil
				if hover then
					trySet(hover, false)
				end
				if down then
					trySet(down, false)
				end
				if isHover and props.onHoverStop then
					props.onHoverStop()
				end
				if isDown and props.onDownStop then
					props.onDownStop()
				end
				isHover = false
				isDown = false
			end
			_props[Fusion.OnEvent("InputBegan")] = function(io: InputObject)
				if hoverIO then return end
				if
					io.UserInputType == Enum.UserInputType.MouseMovement
					or io.UserInputType == Enum.UserInputType.Touch
				then
					hoverIO = io
					handleHoverStart()
				end
			end
			_props[Fusion.OnEvent("MouseLeave")] = handleHoverStop
			local conn = UserInputService.InputEnded:Connect(function(io: InputObject)
				if io == hoverIO then
					handleHoverStop()
				end
			end)
			btn.Destroying:Once(function()
				conn:Disconnect()
				conn = nil
			end)
		end

		if down ~= nil or props.onDownStart ~= nil or props.onClicked ~= nil or props.onDownStop ~= nil then
			_props[Fusion.OnEvent("MouseButton1Down")] = function()
				local wasDown = isDown
				isDown = true
				if down then
					trySet(down, true)
				end
				if not wasDown and props.onDownStart then
					props.onDownStart()
				end
			end
			_props[Fusion.OnEvent("MouseButton1Up")] = function()
				local wasDown = isDown
				isDown = false
				if down then
					trySet(down, false)
				end
				if wasDown then
					if props.onDownStop then
						props.onDownStop()
					end
					if isHover and props.onClicked then
						props.onClicked()
					end
				end
			end

			UserInputService.TouchEnded:Connect(function(io)
				if io.UserInputType == Enum.UserInputType.MouseButton1 then
					if down then
						trySet(down, false)
					end
					if isDown then
						if props.onDownStop then
							props.onDownStop()
						end
					end
					isDown = false
				end
			end)
		end

		scope:Hydrate(btn)(_props)

		return {
			down = down :: Fusion.StateObject<boolean>,
			hover = hover :: Fusion.StateObject<boolean>,
		}
	end
end
