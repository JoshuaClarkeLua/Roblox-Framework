local TouchButton = {}
TouchButton.__index = TouchButton

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Util = require(ReplicatedStorage.Utils.Util)

function TouchButton.new(button: BasePart | Model, onPressed: ((char: Model) -> ())?, onReleased: ((char: Model) -> ())?): ()
	local self = setmetatable({}, TouchButton)
	local trove = Trove.new()
	self.Trove = trove
	self.Pressed = trove:Add(Signal.new())
	self.Released = trove:Add(Signal.new())
	local debounce = {}

	local parts
	if button:IsA("BasePart") then
		parts = {button}
	else
		parts = Util.getDescendantsWithFilter(button, function(inst: Instance)
			return inst:IsA("BasePart")
		end)
	end

	local touching = {}
	local function removeChar(char: Model): ()
		if not touching[char] then return end
		touching[char].conn:Disconnect()
		touching[char] = nil
		if onReleased then
			onReleased(char)
		end
		self.Released:Fire(char)
	end
	local function addChar(char: Model): ()
		if touching[char] or not char.Parent then return end
		if debounce[char] then return end
		debounce[char] = task.delay(.5, function()
			debounce[char] = nil
		end)
		touching[char] = {
			parts = 1,
			conn = char.AncestryChanged:Connect(function()
				if not char.Parent then
					removeChar(char)
				end
			end)
		}
		if onPressed then
			onPressed(char)
		end
		self.Pressed:Fire(char)
	end
	for _, part in ipairs(parts) do
		trove:Connect(part.Touched, function(hit: BasePart)
			local char = hit.Parent
			local humanoid = char:FindFirstChildWhichIsA("Humanoid")
			if not humanoid or humanoid.Health <= 0 then return end
			if touching[char] then
				touching[char].parts += 1
			else
				addChar(char)
			end
		end)
		trove:Connect(part.TouchEnded, function(hit: BasePart)
			local char = hit.Parent
			if not touching[char] then return end
			if touching[char].parts == 1 then
				removeChar(char)
			else
				touching[char].parts -= 1
			end
		end)
	end

	return self
end

function TouchButton:Destroy(): ()
	self.Trove:Destroy()
end

return TouchButton