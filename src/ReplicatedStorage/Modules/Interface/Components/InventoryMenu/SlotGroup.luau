local ReplicatedStorage = game:GetService("ReplicatedStorage")

local paramAssert = require(ReplicatedStorage.Utils.Util.paramAssert)
local SlotGroup = {}
SlotGroup.__index = SlotGroup

function SlotGroup.new(slots: { GuiObject }?)
	local self = setmetatable({}, SlotGroup)
	self.Slots = {}
	self._OnSlotMoved = Instance.new("BindableEvent")

	if slots then
		for _, slot in ipairs(slots) do
			self:AddSlot(slot)
		end
	end
	
	return self
end

function SlotGroup:Destroy()
	for _, cleanup in pairs(self.Slots) do
		cleanup()
	end
	self._OnSlotMoved:Destroy()
end

function SlotGroup:AddSlot(slot: GuiObject): ()
	paramAssert(slot, "GuiObject")
	if self.Slots[slot] then
		return
	end
	local dragDetector = slot:FindFirstChildWhichIsA("UIDragDetector", true)
	if not dragDetector then
		error("Slot does not have a UIDragDetector")
	end
	local dragEndConn = dragDetector.DragEnd:Connect(function(inputPosition: Vector2): ()
		self:_AttemptMove(slot, inputPosition)
	end)
	local destroyingConn = slot.Destroying:Once(function()
		self:RemoveSlot(slot)
	end)
	local function cleanup()
		self.Slots[slot] = nil
		dragEndConn:Disconnect()
		destroyingConn:Disconnect()
	end
	self.Slots[slot] = cleanup
end

function SlotGroup:RemoveSlot(slot: GuiObject): ()
	paramAssert(slot, "GuiObject")
	local cleanup = self.Slots[slot]
	if cleanup then
		cleanup()
	end
end

function SlotGroup:GetClosestSlotAtPosition(position: Vector2): (GuiObject?, number?)
	local best, bestDistance = nil, nil
	for slot in pairs(self.Slots) do
		if not slot:GetAttribute("DraggingEnabled") then continue end
		local slotPosition = slot.AbsolutePosition + slot.AbsoluteSize / 2
		local distance = (position - slotPosition).Magnitude
		if not best or distance < bestDistance then
			best, bestDistance = slot, distance
		end
	end
	return best, bestDistance
end

function SlotGroup:_AttemptMove(slot: GuiObject, inputPosition: Vector2): ()
	local closestSlot, closestDistance = self:GetClosestSlotAtPosition(inputPosition)
	if not closestSlot or closestSlot == slot then return end
	local maxDistance = (slot.AbsoluteSize.Magnitude + closestSlot.AbsoluteSize.Magnitude) / 2
	if closestDistance > maxDistance then return end
	self._OnSlotMoved:Fire(slot, closestSlot)
end

function SlotGroup:OnSlotMoved(callback: (fromSlot: GuiObject, toSlot: GuiObject) -> ()): RBXScriptConnection
	return self._OnSlotMoved.Event:Connect(callback)
end

return SlotGroup