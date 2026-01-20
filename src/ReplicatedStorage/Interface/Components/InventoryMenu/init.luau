local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local ItemSlotFrame = require(ReplicatedStorage.Modules.Gui.Components.InventoryMenu.ItemSlotFrame)
local SlotGroup = require(ReplicatedStorage.Modules.Gui.Components.InventoryMenu.SlotGroup)

local SCREEN = ReplicatedStorage.Assets.Interface.InventoryMenu.InventoryMenu

export type ItemData = ItemSlotFrame.ItemData
export type ContainerData = {
	[any]: any,
	Name: Fusion.UsedAs<string>,
	NumSlots: Fusion.UsedAs<number>,
	Items: Fusion.UsedAs<{ [number]: ItemData }>,
}

-- FUNCTIONS --
local function containerSlotFrames(scope: Fusion.Scope<typeof(Fusion)>)
	return function(props: {
		Container: ContainerData,
		SlotOffset: number?,
		Enabled: Fusion.UsedAs<boolean>,
		onActivated: (containerName: string, slotNumber: number) -> (),
	}): Fusion.StateObject<{ [number]: GuiObject }>
		local _slots = scope:Value({})
		local frames = scope:ForPairs(_slots, function(use, scope, slotNumber)
			if props.SlotOffset then
				slotNumber += props.SlotOffset
			end
			local frame = ItemSlotFrame(scope)({
				Visible = true,
				Enabled = props.Enabled,
				Item = scope:Computed(function(use, scope)
					local items = use(props.Container.Items)
					return items[slotNumber]
				end),
				onActivated = function()
					props.onActivated(scope.peek(props.Container.Name), slotNumber)
				end,
			})
			scope:Hydrate(frame) {
				[Fusion.Attribute "ContainerName"] = props.Container.Name,
				[Fusion.Attribute "SlotNumber"] = slotNumber,
				LayoutOrder = slotNumber,
			}
			return slotNumber, frame
		end)
		scope:Observer(props.Container.NumSlots):onBind(function()
			local numSlots = scope.peek(props.Container.NumSlots)
			local slots = {}
			for i = 1, numSlots do
				slots[i] = true
			end
			_slots:set(slots)
		end)
		return frames
	end
end

return function(scope: FusionUtil.ScopeFusion)
	return function(
		props: {
			HotbarVisible: Fusion.UsedAs<boolean>,
			MenuVisible: Fusion.UsedAs<boolean>,
			GamepadKeyCodes: {
				SelectSwap: Enum.KeyCode,
				RemoveFromHotbar: Enum.KeyCode,
				Close: Enum.KeyCode,
			},
			PreferredInput: Fusion.UsedAs<Enum.PreferredInput>,

			-- Armor
			ArmorContainer: ContainerData,
			-- Backpack
			NumHotbarSlots: Fusion.UsedAs<number>,
			BackpackContainer: ContainerData,
			-- Container
			OpenContainer: Fusion.UsedAs<ContainerData?>,

			close: () -> (),
			moveContainerSlot: (fromContainerName: string, fromSlotNumber: number, toContainerName: string, toSlotNumber: number) -> (),
			clickContainerSlot: (containerName: string, slotNumber: number) -> (),
		}
	)
		local screen = SCREEN:Clone()
		local main = screen.Frame
		-- character frame
		local characterFrame = main.Character.Character
		local equipmentFrame = characterFrame.Equipment
		local armorSlotsFrame = equipmentFrame.Frame.ArmorSlots
		local characterStatsFrame = characterFrame.Stats
		local characterViewFrame = characterStatsFrame.View
		-- inventory frame
		local inventoryFrame = main.Inventory
		local backpackFrame = inventoryFrame.Backpack
		local hotbarFrame = inventoryFrame.Hotbar
		local backpackSlotsFrame = backpackFrame.Slots
		local itemInfoFrame = backpackFrame.ItemInfo
		local gamepadControlsFrame = inventoryFrame.GamepadControls
		-- container frame
		local containerFrame = main.Container.Container
		local containerSlotsFrame = containerFrame.Slots
		local containerCloseFrame = containerFrame.Close
		local containerTitleLabel = containerFrame.Title

		screen.Enabled = true
		scope:Hydrate(main)({
			Visible = props.HotbarVisible,
			Active = props.MenuVisible,
		})

		--[[ Character ]]
		--
		local armorSlots = containerSlotFrames(scope)({
			Container = props.ArmorContainer,
			Enabled = props.MenuVisible,
			onActivated = function(containerName: string, slotNumber: number)
				props.clickContainerSlot(containerName, slotNumber)
			end,
		})
		scope:Hydrate(characterFrame)({
			Visible = props.MenuVisible,
		})
		scope:Hydrate(armorSlotsFrame)({
			[Fusion.Children] = armorSlots,
		})

		--[[ Inventory ]]
		--
		local hotbarContainer = {
			Name = props.BackpackContainer.Name,
			NumSlots = props.NumHotbarSlots,
			Items = props.BackpackContainer.Items,
		}
		local hotbarSlots = containerSlotFrames(scope)({
			Container = hotbarContainer,
			Enabled = props.HotbarVisible,
			onActivated = function(containerName: string, slotNumber: number)
				props.clickContainerSlot(containerName, slotNumber)
			end,
		})
		local backpackSlots = containerSlotFrames(scope)({
			Container = {
				Name = props.BackpackContainer.Name,
				NumSlots = scope:Computed(function(use, scope)
					return use(props.BackpackContainer.NumSlots) - use(props.NumHotbarSlots)
				end),
				Items = props.BackpackContainer.Items,
			},
			SlotOffset = props.NumHotbarSlots,
			Enabled = props.MenuVisible,
			onActivated = function(containerName: string, slotNumber: number)
				props.clickContainerSlot(containerName, slotNumber)
			end,
		})
		scope:Hydrate(backpackFrame)({
			Visible = props.MenuVisible,
		})
		scope:Hydrate(hotbarFrame)({
			Visible = props.HotbarVisible,
		})
		-- Gamepad Control hints
		scope:Hydrate(gamepadControlsFrame)({
			Visible = scope:Computed(function(use, scope)
				return use(props.PreferredInput) == Enum.PreferredInput.Gamepad and use(props.MenuVisible)
			end),
		})
		for _, frame in ipairs(gamepadControlsFrame.Frame:GetChildren()) do
			local keycode = props.GamepadKeyCodes[frame.Name]
			if keycode then
				local imageLabel = frame:FindFirstChildWhichIsA("ImageLabel", true)
				if imageLabel then
					local controlImage = UserInputService:GetImageForKeyCode(keycode)
					if controlImage then
						imageLabel.Image = controlImage
					end
				end
			end
		end
		-- Hotbar
		scope:Hydrate(hotbarFrame)({
			[Fusion.Children] = hotbarSlots,
		})
		-- Backpack
		scope:Hydrate(backpackSlotsFrame)({
			[Fusion.Children] = backpackSlots,
		})

		--[[ Container ]]
		--
		local containerSlots = scope:Computed(function(use, scope)
			local openContainer = use(props.OpenContainer)
			if not openContainer then
				return {}
			end
			return containerSlotFrames(scope)({
				Container = openContainer,
				Enabled = props.MenuVisible,
				onActivated = function(containerName: string, slotNumber: number)
					props.clickContainerSlot(containerName, slotNumber)
				end,
			})
		end)
		local containerOpen = scope:Computed(function(use, scope)
			return use(props.OpenContainer) ~= nil
		end)
		scope:Hydrate(containerFrame)({
			Visible = props.MenuVisible,
		})
		containerCloseFrame.TextButton.Activated:Connect(props.close)
		scope:Hydrate(containerSlotsFrame)({
			Visible = containerOpen,
			[Fusion.Children] = containerSlots,
		})
		scope:Hydrate(containerTitleLabel)({
			Visible = containerOpen,
			Text = scope:Computed(function(use, scope)
				local openContainer = use(props.OpenContainer)
				if not openContainer then
					return ""
				end
				return openContainer.Name or "LOOT"
			end),
		})

		local slotGroup = SlotGroup.new()
		for _, slots in ipairs({
			armorSlots,
			hotbarSlots,
			backpackSlots,
			scope:Computed(function(use, scope)
				return use(use(containerSlots))
			end),
		}) do
			local function update(): ()
				local _slots = scope.peek(slots)
				for _, slot in pairs(_slots) do
					slotGroup:AddSlot(slot)
				end
			end
			scope:Observer(slots):onBind(update)
		end
		slotGroup:OnSlotMoved(function(fromSlot: GuiObject, toSlot: GuiObject): ()
			local fromContainerName = fromSlot:GetAttribute("ContainerName")
			local toContainerName = toSlot:GetAttribute("ContainerName")
			local fromSlotNumber = fromSlot:GetAttribute("SlotNumber")
			local toSlotNumber = toSlot:GetAttribute("SlotNumber")
			if not (fromContainerName and toContainerName and fromSlotNumber and toSlotNumber) then return end
			props.moveContainerSlot(fromContainerName, fromSlotNumber, toContainerName, toSlotNumber)
		end)

		return screen
	end
end
