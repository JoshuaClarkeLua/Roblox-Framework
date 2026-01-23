local module = {}
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local VESEffect = require(script.Parent.VESEffect)

local function getParticleDuration(object: ParticleEmitter): number
	return math.max(object.Lifetime.Max, object.Lifetime.Max + (object:GetAttribute("EmitDuration") or 0), object.Lifetime.Max + (object:GetAttribute("EmitDelay") or 0))
end

local function getLightDuration(object: Light): number
	local LIGHT_TIME = 1
	return LIGHT_TIME
end

local function getSoundDuration(object: Sound): number
	local DelayTime = object:GetAttribute("Delay") or object:GetAttribute("EmitDelay") or 0
	local TimePosition = object:GetAttribute("TimePos") or object.TimePosition
	local EmitDuration = object:GetAttribute("EmitDuration") or 0

	if typeof(DelayTime) == "string" then
		DelayTime = tonumber(DelayTime) or 0
	end

	local TimeTaken = if EmitDuration > 0 then EmitDuration else object.TimeLength - TimePosition
	return TimeTaken + DelayTime
end

local function processParticle(object)
	local emitCount = object:GetAttribute("EmitCount") or 5

	if object:GetAttribute("EmitDelay") then
		task.delay(object:GetAttribute("EmitDelay"), function()
			object:Emit(emitCount)
		end)
	else
		object:Emit(emitCount)
	end

	if object:GetAttribute("EmitDuration") and object:GetAttribute("EmitDuration") > 0 then
		object.Enabled = true
		task.delay(object:GetAttribute("EmitDuration"), function()
			object.Enabled = false
		end)
	end

	return getParticleDuration(object)
end

local function processLight(object)
	local lightTime = getLightDuration(object)

	object.Enabled = true

	TweenService:Create(object, TweenInfo.new(lightTime), {
		Brightness = 0
	}):Play()

	return lightTime
end

local function processSound(object : Sound)
	local DelayTime = object:GetAttribute("Delay") or object:GetAttribute("EmitDelay") or 0
	local TimePosition = object:GetAttribute("TimePos") or object.TimePosition
	local EmitDuration = object:GetAttribute("EmitDuration") or 0
	local NotInWorld: boolean = object:GetAttribute("NotInWorld") == true

	local parent = object.Parent
	if NotInWorld then
		object.Parent = SoundService
	end
	object.TimePosition = TimePosition
	object.PlaybackSpeed = math.random(object.PlaybackSpeed * 100 - 13 ,object.PlaybackSpeed * 100 + 13)/100

	if typeof(DelayTime) == "string" then
		DelayTime = tonumber(DelayTime) or 0
	end

	if DelayTime > 0 then
		task.delay(DelayTime, function()
			if not object.IsLoaded then
				object.Loaded:Wait()
			end
			object:Play()

			if EmitDuration > 0 then
				task.delay(EmitDuration, function()
					object:Stop()
				end)
			end
		end)
	else
		task.spawn(function()
			if not object.IsLoaded then
				object.Loaded:Wait()
			end
			object:Play()

			if EmitDuration > 0 then
				task.delay(EmitDuration, function()
					object:Stop()
				end)
			end
		end)
	end

	local lifetime = getSoundDuration(object)
	if NotInWorld then
		task.delay(lifetime, function()
			if parent.Parent ~= nil then
				object.Parent = parent
			else
				object:Destroy()
			end
		end)
	end
	return lifetime
end

function module.getDuration(effect: Instance, attachmentFilter : {string}?): number
	local maxTime = 2

	for _, Attachment in ipairs(effect:GetChildren()) do
		if Attachment:IsA("Weld") or Attachment:IsA("WeldConstraint") then
			continue
		end

		if attachmentFilter and not table.find(attachmentFilter, Attachment.Name) then
			continue
		end

		for _, object in pairs(Attachment:GetDescendants()) do
			if object:IsA("ParticleEmitter") then
				maxTime = math.max(maxTime, getParticleDuration(object))

			elseif object:IsA("PointLight") then
				maxTime = math.max(maxTime, getLightDuration(object))

			elseif object:IsA("Sound") then
				maxTime = math.max(maxTime, getSoundDuration(object))
			end
		end

		maxTime = math.max(maxTime, VESEffect.getDuration(Attachment))
	end
	
	return maxTime
end

function module.play(effect: Instance, position: Vector3?, attachmentFilter : {string}?): number
	local GlobalMaxTime = 2
	
	if effect:IsA("BasePart") then
		if position then
			effect.Position = position
		end
	else
		effect.Parent = workspace.Terrain
		if not position then
			error("Effect is not a BasePart, 'position' parameter cannot be nil!")
		end
	end

	for _, Attachment in ipairs(effect:GetChildren()) do
		if Attachment:IsA("Weld") or Attachment:IsA("WeldConstraint") then
			continue
		end

		local MaxTime = 2

		if attachmentFilter and not table.find(attachmentFilter, Attachment.Name) then
			continue
		end
	
		if not effect:IsA("BasePart") then
			Attachment.Position = position
		end

		if effect:IsA("BasePart") or effect:IsA("Attachment") then
			local OriginalCFrame = if effect:IsA("Attachment") then effect.WorldCFrame else effect.CFrame

			for _, object in pairs(Attachment:GetDescendants()) do
				if object:IsA("BasePart") then
					local Offset = object.CFrame * OriginalCFrame:Inverse()
					object.CFrame = Attachment.CFrame * Offset
					object.Anchored = true
				end
			end
		end

		for _, object in pairs(Attachment:GetDescendants()) do
			if object:IsA("ParticleEmitter") then
				MaxTime = processParticle(object)

			elseif object:IsA("PointLight") then
				MaxTime = processLight(object)

			elseif object:IsA("Sound") then
				MaxTime = processSound(object)
			end
		end

		local OtherMaxTime = VESEffect.play(Attachment)

		MaxTime = math.max(MaxTime, OtherMaxTime)

		GlobalMaxTime = math.max(GlobalMaxTime, MaxTime)
	end
	
	return GlobalMaxTime
end

return module