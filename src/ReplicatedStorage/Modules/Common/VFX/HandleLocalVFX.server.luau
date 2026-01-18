local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VFX = require(script.Parent)

local function setCFrame(vfx: Attachment | BasePart, cf: CFrame): ()
	if vfx:IsA("Attachment") then
		vfx.WorldCFrame = cf
	else
		vfx:PivotTo(cf)
	end
end

script.Parent.PlayVFX.OnClientEvent:Connect(function(vfx: Attachment | BasePart, target: CFrame | BasePart | Attachment, offset: CFrame?): ()
	if not vfx then
		-- error("VFX is nil")
		return
	end
	if not target then
		-- error("Target is nil")
		return
	end
	local vfx = vfx:Clone()
	if typeof(target) == "CFrame" then
		setCFrame(vfx, target * (offset or CFrame.identity))
		vfx.Parent = workspace
	elseif target:IsA("BasePart") or target:IsA("Attachment") then
		if not vfx:IsA("Attachment") then
			error("VFX is not an attachment")
		end
		vfx.Parent = target
		vfx.CFrame = offset or CFrame.identity
	end
	local duration = VFX.emit(vfx)
	task.delay(duration, function()
		vfx:Destroy()
	end)
end)
