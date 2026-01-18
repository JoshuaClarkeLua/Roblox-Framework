local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)

local SLOT_FRAME = ReplicatedStorage.Assets.Interface.InventoryMenu.ItemSlotFrame

export type ItemData = {
	[any]: any,
	Name: string,
	Image: string,
}

local player = Players.LocalPlayer
local gui = player.PlayerGui

local function createClone(object: GuiObject, dragFrame: Frame): ScreenGui
	local objectScreen = object:FindFirstAncestorWhichIsA("ScreenGui", true)
	if not objectScreen then
		error("Object does not have a ScreenGui ancestor")
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "ItemSlotDragClone"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = objectScreen.IgnoreGuiInset
	screen.DisplayOrder = 9999999
	screen.Parent = gui

	local size = object.AbsoluteSize
	local clone = object:Clone()
	clone.Name = "Object"
	clone.Size = UDim2.fromOffset(size.X, size.Y)
	clone.AnchorPoint = Vector2.zero
	local function updatePos(): ()
		local position = dragFrame.AbsolutePosition
		clone.Position = UDim2.fromOffset(position.X, position.Y)
	end
	RunService:BindToRenderStep("ItemSlotPositionUpdate", Enum.RenderPriority.Input.Value, updatePos)
	clone.Parent = screen
	screen.Destroying:Once(function()
		RunService:UnbindFromRenderStep("ItemSlotPositionUpdate")
	end)
	return screen
end

return function(scope: FusionUtil.ScopeFusion)
	return function(props: {
		SlotId: string,
		Visible: Fusion.Value<boolean>,
		Enabled: Fusion.Value<boolean>,
		Item: Fusion.Value<ItemData?>,
		onActivated: () -> (),
	})
		local frame = SLOT_FRAME:Clone()
		local button = frame.TextButton
		local contents = button.Contents
		local iconLabel = contents.ImageLabel
		-- drag frame
		local dragFrame = button.DragFrame
		local dragDetector = dragFrame.UIDragDetector

		local dragging = scope:Value(false)

		local dragFrameStartPosition = dragFrame.Position
		frame.ZIndex = 1
		frame:SetAttribute("SlotId", props.SlotId)
		button.Activated:Connect(props.onActivated)

		local clone
		dragDetector.DragStart:Connect(function(): ()
			if clone then
				clone:Destroy()
				clone = nil
			end
			clone = createClone(contents, dragFrame)
			dragging:set(true)
		end)
		dragDetector.DragEnd:Connect(function(): ()
			dragging:set(false)
			if clone then
				clone:Destroy()
				clone = nil
			end
			task.defer(function()
				if not scope.peek(dragging) then
					dragFrame.Position = dragFrameStartPosition
				end
			end)
		end)

		scope:Hydrate(frame)({
			[Fusion.Attribute("DraggingEnabled")] = props.Enabled,
		})

		scope:Hydrate(iconLabel)({
			Image = scope:Computed(function(use, scope)
				local item = use(props.Item)
				if not item then
					return ""
				end
				return item.Image
			end),
			ImageColor3 = scope:Computed(function(use, scope)
				return use(dragging) and Color3.new(0.5, 0.5, 0.5) or Color3.new(1, 1, 1) 
			end),
		})

		return frame
	end
end
