local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local VFXUtil = require(script.VFXUtil)
local playVFXLocally = require(script.playVFXLocally)
local module = {}

function module.emitAtCF(particlePart: BasePart, cf: CFrame): number
	if RunService:IsServer() then
		local duration = VFXUtil.getDuration(particlePart)
		for _, player in ipairs(Players:GetPlayers()) do
			playVFXLocally(player, particlePart, cf)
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

return module