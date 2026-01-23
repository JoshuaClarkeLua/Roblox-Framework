-- JCL
--!strict
local PositionAnim = require(script.Parent.PositionAnim)

-- GUI

return function(scope: PositionAnim.Scope, frame: GuiObject)
	local XPos = frame.Position.X.Scale - .5
	local YPos = frame.Position.Y.Scale - .5
	local centerDistX = math.abs(XPos)
	local centerDistY = math.abs(YPos)
	local X_AXIS = centerDistX >= centerDistY
	local pos = X_AXIS and math.floor(math.sign(XPos)*.5+.5) or math.floor(math.sign(YPos)*.5+.5)
	local anchor = math.abs(pos - 1)

	local HIDE_POSITION, HIDE_ANCHOR

	if centerDistX >= centerDistY then
		HIDE_POSITION = UDim2.fromScale(pos, frame.Position.Y.Scale) + UDim2.fromOffset(30 * (pos < 0 and -1 or 1), 0)
		HIDE_ANCHOR = Vector2.new(anchor, frame.AnchorPoint.Y)
	else
		HIDE_POSITION = UDim2.fromScale(frame.Position.X.Scale, pos) + UDim2.fromOffset(0, 30 * (pos < 0 and -1 or 1))
		HIDE_ANCHOR = Vector2.new(frame.AnchorPoint.X, anchor)
	end

	return function (props: PositionAnim.props)

		props.position = {
			start = HIDE_POSITION,
			final = frame.Position
		}
		props.anchor = {
			start = HIDE_ANCHOR,
			final = frame.AnchorPoint,
		}

		PositionAnim(scope, frame)(props)
	end
end