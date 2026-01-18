local Debris = game:GetService("Debris")
--[=[
	@class VFXUtil
	@tag Util

	Provides utility functions for VFX
]=]
local VFXUtil = {}

-- Imports
local Effect = require(script.Effect)

--[[ local function emitInstance(instance: Instance, promises): ()
	for _, inst in ipairs(instance:GetDescendants()) do
		if inst:IsA("ParticleEmitter") then
			local count = inst:GetAttribute("EmitCount") or 1
			local delay = inst:GetAttribute("EmitDelay") or 0
			local duration = (if count and count > 0 then inst.Lifetime.Max else inst:GetAttribute("EmitDuration")) or 0
			local emitPromise = Promise.delay(delay):andThen(function()
				if count and count > 0 then
					inst:Emit(count)
				elseif duration and duration > 0 then
					inst.Enabled = true
				end
				return Promise.delay(duration)
			end):finally(function()
				inst.Enabled = false
			end)
			table.insert(promises, emitPromise)
		elseif inst:IsA("Sound") then
			inst:Play()
		end
	end
end ]]

--[=[
	@within VFXUtil
	@function emitAtCF

	Emits the ParticleEmitters and Sounds that are inside of the given instances.
	DOES NOT CLONE THE INSTANCES.
	@param instances Instance | { Instance } -- The instances containing the vfx to emit
]=]
function VFXUtil.emit(instances: Instance | { Instance }): number
	local longest = 0
	if typeof(instances) == "table" then
		for _, instance in ipairs(instances) do
			local duration = Effect.play(instance)
			longest = math.max(longest, duration)
		end
	elseif typeof(instances) == "Instance" then
		longest = Effect.play(instances)
	end
	return longest
end

--[=[
	@within VFXUtil
	@function emitAtCF

	Emits a vfx template at the given CFrame
	ALREADY CLONES THE PART FOR YOU
	@param particlePart BasePart -- The vfx template part to emit
	@param cf CFrame -- The CFrame to emit the vfx at
]=]
function VFXUtil.emitAtCF(particlePart: BasePart, cf: CFrame): number
	local part = particlePart:Clone()
	part.Position = cf.Position
	part.Parent = workspace
	local duration = VFXUtil.emit(part)
	Debris:AddItem(part, duration)
	return duration
end

function VFXUtil.toggle(instance: Instance, enabled: boolean): ()
	for _, inst in ipairs(instance:GetDescendants()) do
		if inst:IsA("ParticleEmitter") then
			inst.Enabled = enabled
		elseif inst:IsA("Sound") then
			if enabled then
				inst:Play()
			else
				inst:Stop()
			end
		end
	end
end

function VFXUtil.clear(instance: Instance): ()
	for _, emitter in ipairs(instance:GetDescendants()) do
		if emitter:IsA("ParticleEmitter") or emitter:IsA("Trail") then
			emitter:Clear()
		end
	end
end

function VFXUtil.getDuration(instances: Instance | { Instance }): number
	local longest = 0
	if typeof(instances) == "table" then
		for _, instance in ipairs(instances) do
			local duration = Effect.getDuration(instance)
			longest = math.max(longest, duration)
		end
	elseif typeof(instances) == "Instance" then
		longest = Effect.getDuration(instances)
	end
	return longest
end

return VFXUtil
