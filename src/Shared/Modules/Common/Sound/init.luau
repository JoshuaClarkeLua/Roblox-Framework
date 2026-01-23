local Sound = {}
Sound.__index = Sound

-- Services
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

-- Variables
local initialized = false
local playSoundRemote: RemoteEvent

-- Types
export type SoundProps = {
	Parent: Instance?,
	Volume: number?,
	PlaybackSpeed: number?,
	RollOffMaxDistance: number?,
	RollOffMinDistance: number?,
	RollOffMode: Enum.RollOffMode?,
	TimePosition: number?,
	PlaybackRegionsEnabled: boolean?,
	Looped: boolean?,
	SoundGroup: (SoundGroup | string)?,
}

local function playSound(sound: Sound, props: (Instance | SoundProps)?): ()
	local delay = sound:GetAttribute("Delay") or sound:GetAttribute("EmitDelay") or 0
	local timePos = sound:GetAttribute("TimePos") or sound.TimePosition
	local emitDuration = sound:GetAttribute("EmitDuration")
	local notInWorld = sound:GetAttribute("NotInWorld") == true
	sound.TimePosition = timePos
	if notInWorld then
		sound.Parent = SoundService
	end
	if props ~= nil then
		if typeof(props) == "Instance" then
			sound.Parent = props
		else
			for key, val in pairs(props) do
				sound[key] = val
			end
		end
	end
	task.spawn(function()
		if not sound.IsLoaded then
			sound.Loaded:Wait()
		end
		task.delay(sound.TimeLength - sound.TimePosition + 1 + delay, function()
			sound:Destroy()
		end)
		if delay > 0 then
			task.delay(delay, sound.Play, sound)
		else
			sound:Play()
		end
		if emitDuration ~= nil then
			task.delay(emitDuration, function()
				sound:Stop()
			end)
		end
	end)
end

function Sound.initServer(): ()
	if initialized then
		return
	end
	initialized = true

	playSoundRemote = Instance.new("RemoteEvent")
	playSoundRemote.Name = "PlaySound"
	playSoundRemote.Parent = script
end

function Sound.initClientAsync(): ()
	if not RunService:IsClient() then
		error("initClientAsync() is client-only!")
	end
	if initialized then
		return
	end
	initialized = true

	playSoundRemote = script:WaitForChild("PlaySound") :: RemoteEvent
end

function Sound.new(sound: string | Sound | Instance, props: (SoundProps | SoundGroup)?, parent: Instance?)
	Sound.init()
	local _sound
	local overrides = {}
	if typeof(props) == "table" then
		overrides = props
	elseif typeof(props) == "Instance" and props:IsA("SoundGroup") then
		overrides = {
			SoundGroup = props,
		}
	else
		overrides = {}
	end
	if typeof(sound) == "string" then
		_sound = Instance.new("Sound")
		_sound.SoundId = sound
	else
		_sound = sound:Clone()
	end

	local self = {
		sound = _sound,
	}
	setmetatable(self, Sound)

	if typeof(overrides.SoundGroup) == "string" then
		overrides.SoundGroup = SoundService:FindFirstChild(overrides.SoundGroup)
		if not overrides.SoundGroup then
			error(`Invalid SoundGroup: '{overrides.SoundGroup}' does not exist! (Must be a child of SoundService!)`)
		end
	end

	for key, val in pairs(overrides) do
		self.sound[key] = val
	end
	self.sound.Parent = parent or SoundService
	return self
end

function Sound.waitStop(sound: Sound): ()
	local thread = coroutine.running()
	local connections = {
		sound.Ended:Connect(function()
			pcall(task.spawn, thread)
		end),
		sound.Stopped:Connect(function()
			pcall(task.spawn, thread)
		end),
		sound.Paused:Connect(function()
			pcall(task.spawn, thread)
		end),
		sound.AncestryChanged:Connect(function()
			if not sound.Parent then
				pcall(task.spawn, thread)
			end
		end)
	}
	coroutine.yield()
	for _, conn in ipairs(connections) do
		conn:Disconnect()
	end
end

function Sound.playLocally(player: Player, sound: Sound): ()
	playSoundRemote:FireClient(player, sound)
end

function Sound.listenForLocalSound(listener: (sound: Sound, clone: boolean?) -> ()): ()
	if RunService:IsServer() then
		error("listenForLocalSound() is client-only!")
	end
	if not initialized then
		error("Sound module not initialized!")
	end
	return playSoundRemote.OnClientEvent:Connect(listener)
end

function Sound:Play(props: (Instance | SoundProps)?): ()
	local sound = self.sound
	self.sound = sound:Clone()
	self.sound.Parent = sound.Parent

	if typeof(props) == "table" and props.Parent == nil then
		props.Parent = sound.Parent
	end

	if sound:IsA("Sound") then
		playSound(sound, props)
	end
	for _, childSound in ipairs(sound:GetDescendants()) do
		if childSound:IsA("Sound") then
			playSound(childSound, props or sound.Parent)
		end
	end
end

function Sound:Destroy(): ()
	self.sound:Destroy()
end

return Sound