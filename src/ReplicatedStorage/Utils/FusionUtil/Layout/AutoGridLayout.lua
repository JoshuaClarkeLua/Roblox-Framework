local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FusionUtil = require(script.Parent.Parent)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local ViewportSize = require(script.Parent.ViewportSize)


local function getSizeBracket(sizes, size: number)
	size = math.round(size)
	local bestBracket = sizes[1]
	for i=2,#sizes do
		local bracket = sizes[i]
		if bracket.size <= size then
			bestBracket = bracket
		else
			break
		end
	end
	return bestBracket
end

return function(scope: FusionUtil.ScopeFusion)
	return function(props: {
		UIGridLayout: UIGridLayout,
		baseMultiplier: Fusion.UsedAs<number>,
		size: {[Vector2]: Fusion.UsedAs<number>}, -- [ViewportSize]: multiplier
		-- (size depends on FillDirection. X=Horizontal, Y=Vertical)
		tween: Fusion.UsedAs<TweenInfo>?,
	})
		if not props.size then
			error("AutoGridLayout missing 'size' property")
		end
		if not props.UIGridLayout then
			error("AutoGridLayout missing 'UIGridLayout' property")
		end
		local layout = props.UIGridLayout
		

		local aspectRatioConst = layout:FindFirstChildOfClass("UIAspectRatioConstraint")
		local fillDir = layout.FillDirection == Enum.FillDirection.Vertical and "Y" or "X"

		if aspectRatioConst ~= nil then
			assert(aspectRatioConst.AspectType == Enum.AspectType.ScaleWithParentSize, "AutoGridLayout: Child AspectRatioConstraint must have AspectType set to 'ScaleWithParentSize'")
			if fillDir == "X" then
				assert(aspectRatioConst.DominantAxis == Enum.DominantAxis.Width, "AutoGridLayout: Child AspectRatioConstraint must have DominantAxis set to 'Width' when FillDirection is 'Horizontal'")
			else
				assert(aspectRatioConst.DominantAxis == Enum.DominantAxis.Height, "AutoGridLayout: Child AspectRatioConstraint must have DominantAxis set to 'Height' when FillDirection is 'Vertical'")
			end
		end

		local defaultCellPad = layout.CellPadding
		local defaultCellSize = layout.CellSize
		local cellSize = defaultCellSize[fillDir].Scale
		local padding = defaultCellPad[fillDir].Scale
		local defaultCellCount = math.floor((1 - cellSize) / (cellSize + padding)) + 1
		
		-- Sort by viewport size
		local sizes = {} :: {
			size: number,
			maxCells: Fusion.UsedAs<number>,
		}
		for size, maxCells in pairs(props.size) do
			if maxCells < 0 then
				maxCells = defaultCellCount
			end
			table.insert(sizes, {
				size = size[fillDir],
				maxCells = maxCells,
			})
		end
		if #sizes == 0 then return layout end
		table.sort(sizes, function(a,b)
			return a.size < b.size
		end)
		--

		local bestBracket = scope:Value(sizes[1])
		local gridMult = scope:Computed(function(use, scope)
			local bracket = use(bestBracket)
			local baseMult = (use(props.baseMultiplier) :: number) or 1
			local maxCells = use(bracket.maxCells) :: number
			return defaultCellCount / math.round(maxCells * baseMult)
		end)

		local _cellSize = scope:Computed(function(use, scope)
			local mult = use(gridMult)
			return UDim2.new(
				defaultCellSize.X.Scale * mult,
				defaultCellSize.X.Offset * mult,
				defaultCellSize.Y.Scale * mult,
				defaultCellSize.Y.Offset * mult
			)
		end)
		local _cellPadding = scope:Computed(function(use, scope)
			local mult = use(gridMult)
			return UDim2.new(
				defaultCellPad.X.Scale * mult,
				defaultCellPad.X.Offset * mult,
				defaultCellPad.Y.Scale * mult,
				defaultCellPad.Y.Offset * mult
			)
		end)
		scope:Hydrate(layout) {
			CellSize = props.tween and scope:Tween(_cellSize, props.tween) or _cellSize,
			CellPadding = props.tween and scope:Tween(_cellPadding, props.tween) or _cellPadding,
		}
		
		local function updateGridLayout(size: Vector2)
			local bracket = getSizeBracket(sizes, size[fillDir] :: number)
			bestBracket:set(bracket)
		end
		
		scope:Observer(ViewportSize):onBind(updateGridLayout)
		return layout
	end
end