local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuiGroupController = require(ReplicatedStorage.Controllers.Core.GuiGroupController)
local ClientState = require(ReplicatedStorage.Controllers.GameController.ClientState)
local ContainerCommon = require(ReplicatedStorage.Modules.Common.ContainerCommon)
local ContainerMenu = require(ReplicatedStorage.Modules.Gui.Components.ContainerMenu)
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Trove = require(ReplicatedStorage.Packages.Trove)

local player = Players.LocalPlayer

local module = {}
local state = {}
local scope = Fusion.scoped(Fusion)
module.state = state
state.scope = scope
state.OpenContainer = scope:Value(nil)
state.ContainerItems = scope:Value({})

local containerTrove = Trove.new()

local function onOpenContainerChanged(): ()
	containerTrove:Destroy()
	local container = scope.peek(state.OpenContainer)
	if container then
		containerTrove:Add(container:GetAttributeChangedSignal("Items"):Connect(function()
			local items = ContainerCommon.getItems(container)
			state.ContainerItems:set(items)
		end))
		containerTrove:Add(function()
			state.ContainerItems:set({})
		end)
	end
end

function module.init(): ()
	scope:Observer(state.OpenContainer):onChange(onOpenContainerChanged)

	ContainerMenu(scope) {
		Visible = scope:Computed(function(use, scope)
			return GuiGroupController:IsVisible("ContainerMenu", use)
		end),
		Cash = ClientState.Cash,
		Scrap = ClientState.TotalScrap,
		BackpackItems = ClientState.BackpackItems,
		ContainerName = scope:Computed(function(use, scope)
			local container = use(state.OpenContainer)
			if not container then return "N/A" end
			return ContainerCommon.getDisplayName(container)
		end),
		ContainerItems = state.ContainerItems,
		close = module.close,
	}
end

function module.open(container: Instance): ()
	state.OpenContainer:set(container)
	GuiGroupController:Set("ContainerMenu")
end

function module.close(): ()
	GuiGroupController:Hide("ContainerMenu")
	state.OpenContainer:set(nil)
end

return module