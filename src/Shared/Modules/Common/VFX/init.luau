local module = {}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local VFXUtil = require(script.VFXUtil)

local initialized = false
local playVFXRemote: RemoteEvent

function module.initServer(): ()
	if not RunService:IsServer() then
		error("initServer() is server-only!")
	end
	if initialized then
		return
	end
	initialized = true
	playVFXRemote = Instance.new("RemoteEvent")
	playVFXRemote.Name = "PlayVFX"
	playVFXRemote.Parent = script
end

function module.initClientAsync(): ()
	if not RunService:IsClient() then
		error("initClientAsync() is client-only!")
	end
	if initialized then
		return
	end
	initialized = true
	playVFXRemote = script:WaitForChild("PlayVFX") :: RemoteEvent
end

function module.playLocalVFX(player: Player, vfx: Instance, target: CFrame | BasePart | Attachment, offset: CFrame?): ()
	playVFXRemote:FireClient(player, vfx, target, offset)
end

function module.emitAtCF(particlePart: BasePart, cf: CFrame): number
	if RunService:IsServer() then
		local duration = VFXUtil.getDuration(particlePart)
		for _, player in ipairs(Players:GetPlayers()) do
			module.playLocalVFX(player, particlePart, cf)
		end
		return duration
	end
	return VFXUtil.emitAtCF(particlePart, cf)
end

function module.emit(instance: Instance | { Instance }): number
	return VFXUtil.emit(instance)
end

function module.getDuration(instance: Instance | { Instance }): number
	return VFXUtil.getDuration(instance)
end

function module.clear(instance: Instance): ()
	return VFXUtil.clear(instance)
end

function module.toggle(instance: Instance, enabled: boolean): ()
	return VFXUtil.toggle(instance, enabled)
end

function module.listenForLocalVFX(listener: (vfx: Attachment | BasePart, target: CFrame | BasePart | Attachment, offset: CFrame?) -> ()): ()
	if RunService:IsServer() then
		error("listenForLocalVFX() is client-only!")
	end
	if not initialized then
		error("VFX module not initialized!")
	end
	return playVFXRemote.OnClientEvent:Connect(listener)
end

return module