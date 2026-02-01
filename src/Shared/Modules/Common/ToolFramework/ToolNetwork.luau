--[=[
	@class ToolNetwork
	@tag Tool
]=]
local ToolNetwork = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Imports
local ToolCommon = require(ReplicatedStorage.Modules.Common.ToolFramework.ToolCommon)
local Signal = require(ReplicatedStorage.Packages.Signal)

-- Types
export type HitData = {
	Instance: BasePart,
	Normal: Vector3?,
	Material: Enum.Material?,
	Position: Vector3?,
}
type Filter = ToolCommon.Filter

--VARIABLES------------------------------------------
local initialized = false
-- Remotes
local Remotes: Folder
local useRemote: RemoteEvent
local hitRemote: RemoteEvent
local cancelRemote: RemoteEvent
-- Signals
local onUse = Signal.new() :: Signal.Signal<Player, Tool, string>
local onHit = Signal.new() :: Signal.Signal<Player, Tool, string, HitData>
local onCancel = Signal.new() :: Signal.Signal<Player, Tool, string>

local function fireRemote(remote: RemoteEvent?, ...): ()
	if RunService:IsServer() then
		error("fireRemote() is client-only!")
	end
	if not remote then
		return
	end
	remote:FireServer(...)
end

function ToolNetwork.initServer(): ()
	if not RunService:IsServer() then
		error("initServer() is server-only!")
	end
	if initialized then
		return
	end
	initialized = true

	Remotes = Instance.new("Folder")
	Remotes.Name = "Remotes"
	useRemote, hitRemote, cancelRemote =
		Instance.new("RemoteEvent"), Instance.new("RemoteEvent"), Instance.new("RemoteEvent")
	useRemote.Name = "Use"
	hitRemote.Name = "Hit"
	cancelRemote.Name = "Cancel"
	useRemote.Parent = Remotes
	hitRemote.Parent = Remotes
	cancelRemote.Parent = Remotes
	Remotes.Parent = script
end

function ToolNetwork.initClientAsync(): ()
	if not RunService:IsClient() then
		error("initClientAsync() is client-only!")
	end
	if initialized then
		return
	end
	initialized = true

	Remotes = script:WaitForChild("Remotes")
	useRemote, hitRemote, cancelRemote =
		Remotes:WaitForChild("Use") :: RemoteEvent,
		Remotes:WaitForChild("Hit") :: RemoteEvent,
		Remotes:WaitForChild("Cancel") :: RemoteEvent
end

function ToolNetwork._listenForUseRemote(listener: (player: Player, ability: string) -> ()): ()
	if RunService:IsClient() then
		error("ToolNetwork._listenForUseRemote() is server only")
	end
	if not initialized then
		error("ToolNetwork not initialized!")
	end
	return useRemote.OnServerEvent:Connect(listener)
end

function ToolNetwork._listenForHitRemote(listener: (player: Player, ability: string, hitData: HitData) -> ()): ()
	if RunService:IsClient() then
		error("ToolNetwork._listenForHitRemote() is server only")
	end
	if not initialized then
		error("ToolNetwork not initialized!")
	end
	return hitRemote.OnServerEvent:Connect(listener)
end

function ToolNetwork._listenForCancelRemote(listener: (player: Player, tool: Tool, ability: string) -> ()): ()
	if RunService:IsClient() then
		error("ToolNetwork._listenForCancelRemote() is server only")
	end
	if not initialized then
		error("ToolNetwork not initialized!")
	end
	return cancelRemote.OnServerEvent:Connect(listener)
end

function ToolNetwork.fireUse(player: Player, tool: Tool, abilityId: string): ()
	if RunService:IsClient() then
		fireRemote(useRemote, abilityId)
	end
	onUse:Fire(player, tool, abilityId)
end

function ToolNetwork.fireHit(player: Player, tool: Tool, abilityId: string, hitData: HitData): ()
	if RunService:IsClient() then
		fireRemote(hitRemote, abilityId, hitData)
	end
	onHit:Fire(player, tool, abilityId, hitData)
end

function ToolNetwork.fireCancel(player: Player, tool: Tool, abilityId: string): ()
	if RunService:IsClient() then
		fireRemote(cancelRemote, abilityId)
	end
	onCancel:Fire(player, tool, abilityId)
end

ToolNetwork.Events = {
	OnUse = onUse,
	OnHit = onHit,
	OnCancel = onCancel,
}
return ToolNetwork
