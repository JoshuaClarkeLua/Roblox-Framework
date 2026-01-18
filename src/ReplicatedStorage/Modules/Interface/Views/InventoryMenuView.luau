local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local GuiGroupController = require(ReplicatedStorage.Controllers.Core.GuiGroupController)
local ClientState = require(ReplicatedStorage.Controllers.GameController.ClientState)
local InventoryMenu = require(ReplicatedStorage.Modules.Gui.Components.InventoryMenu)
local PlayerInventory = require(ReplicatedStorage.Modules.PlayerInventory)
local PlayerInventoryConfig = require(ReplicatedStorage.Modules.PlayerInventory.PlayerInventoryConfig)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local TopbarPlus = require(ReplicatedStorage.Packages.TopbarPlus)

local ARROW_IMAGE_OPEN: string = "rbxasset://textures/ui/TopBar/inventoryOn.png"
local ARROW_IMAGE_CLOSE: string = "rbxasset://textures/ui/TopBar/inventoryOff.png"

local player = Players.LocalPlayer

local module = {}
local state = {}
local scope = Fusion.scoped(Fusion)
module.state = state
state.scope = scope

local inventoryIcon: any = TopbarPlus.new()
	:setName("Inventory")
	:setImage(ARROW_IMAGE_OPEN, "Selected")
	:setImage(ARROW_IMAGE_CLOSE, "Deselected")
	:setImageScale(1)
	:setCaption("Inventory")
	:bindToggleKey(Enum.KeyCode.Backquote)
	:autoDeselect(false)
	:setOrder(-1)

function module.init(): ()
	local gui = player.PlayerGui
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	
	-- Menu Open/Close logic
	local inventoryOpen = scope:Computed(function(use, scope)
		return GuiGroupController:IsVisible("InventoryMenu", use)
	end)
	inventoryIcon.selected:Connect(function(): ()
		if GuiService.MenuIsOpen then
			return
		end
		GuiGroupController:Set("InventoryMenu")
		ContextActionService:BindAction("InventoryMenuClose", module.close, false, Enum.KeyCode.ButtonB)
	end)
	inventoryIcon.deselected:Connect(function(): ()
		GuiGroupController:Hide("InventoryMenu")
		ContextActionService:UnbindAction("InventoryMenuClose")
	end)
	scope:Observer(inventoryOpen):onChange(function()
		local isOpen = scope.peek(inventoryOpen)
		if inventoryIcon.isSelected ~= isOpen then
			if isOpen then
				module.open()
			else
				module.close()
			end
		end
	end)

	local function getContainerStateNumSlots(containerState: Fusion.Value<ClientState.ContainerState?>, default: number): Fusion.Computed<number>
		return scope:Computed(function(use, scope)
			local containerTable = use(containerState)
			if containerTable then
				return use(containerTable.MaxSlot)
			end
			return default
		end)
	end
	local function getContainerStateItems(containerState: Fusion.Value<ClientState.ContainerState?>): Fusion.Computed<{ [number]: string }>
		local items = scope:Computed(function(use, scope)
			local containerTable = use(containerState)
			if containerTable then
				return use(containerTable.Items)
			end
			return {}
		end)
		return scope:ForPairs(items, function(use, scope, slot: string, item: string)
			return tonumber(slot), {
				Name = item,
				Image = "rbxassetid://98286360823583",
			}
		end)
	end

	local inventoryMenu = InventoryMenu(scope) {
		HotbarVisible = scope:Computed(function(use, scope)
			return GuiGroupController:IsVisible("hud", use) or use(inventoryOpen)
		end),
		MenuVisible = inventoryOpen,
		GamepadKeyCodes = {
			SelectSwap = Enum.KeyCode.ButtonA,
			RemoveFromHotbar = Enum.KeyCode.ButtonX,
			Close = Enum.KeyCode.ButtonB,
		},
		PreferredInput = ClientState.PreferredInput,
		-- Armor
		ArmorContainer = {
			Name = PlayerInventory.CONTAINER_TYPE.Armor,
			NumSlots = getContainerStateNumSlots(ClientState.Container.Armor, PlayerInventoryConfig.Armor.MaxSlot),
			Items = getContainerStateItems(ClientState.Container.Armor),
		},
		-- Backpack
		NumHotbarSlots = PlayerInventoryConfig.HotbarSlots,
		BackpackContainer = {
			Name = PlayerInventory.CONTAINER_TYPE.Backpack,
			NumSlots = getContainerStateNumSlots(ClientState.Container.Backpack, PlayerInventoryConfig.Backpack.MaxSlot),
			Items = getContainerStateItems(ClientState.Container.Backpack),
		},
		-- Container
		OpenContainer = scope:Computed(function(use, scope)
			local container = use(ClientState.Container.Loot)
			if not container then return end
			return {
				Name = PlayerInventory.CONTAINER_TYPE.Loot,
				NumSlots = getContainerStateNumSlots(ClientState.Container.Loot, 0),
				Items = getContainerStateItems(ClientState.Container.Loot),
			}
		end),

		close = function()
			module.close()
		end,
		moveContainerSlot = function(fromContainerName: string, fromSlotNumber: number, toContainerName: string, toSlotNumber: number): ()
			print(fromContainerName, fromSlotNumber, toContainerName, toSlotNumber)
			local fromContainerId = PlayerInventory.getContainerIdFromType(player, fromContainerName)
			local toContainerId = PlayerInventory.getContainerIdFromType(player, toContainerName)
			if not (fromContainerId and toContainerId) then return end
			PlayerInventory.moveItem(fromContainerId, toContainerId, fromSlotNumber, toSlotNumber)
		end,
		clickContainerSlot = function(containerName: string, slotNumber: number): ()
			print(`Clicking item in {containerName} slot {slotNumber}`)
		end,
	}
	inventoryMenu.Parent = gui
end

function module.open(): ()
	inventoryIcon:select()
end

function module.close(): ()
	inventoryIcon:deselect()
end

return module