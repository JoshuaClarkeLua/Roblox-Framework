--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local ViewportModel = require(ReplicatedStorage.Packages.ViewportModel)
local FusionUtil = require(ReplicatedStorage.Modules.Utils.FusionUtil)

local function update(viewportModel, newCamera: Camera, model: Model, minimumFit: boolean, cameraOrientation: CFrame, cameraOffset: Vector3): ()
	viewportModel:Calibrate()
	if minimumFit then
		newCamera.CFrame = (viewportModel:GetMinimumFitCFrame(cameraOrientation) :: CFrame) * CFrame.new(cameraOffset)
	else
		local cf = model:GetPivot()
		local distance = viewportModel:GetFitDistance(model:GetPivot().Position)
		newCamera.CFrame = cf * cameraOrientation.Rotation * CFrame.new(0, 0, distance) * CFrame.new(cameraOffset)
	end
end

return function (scope: FusionUtil.ScopeFusion, model: Model)
	return function(props: {
		cameraOrientation: Fusion.UsedAs<CFrame>?,
		cameraOffset: Fusion.UsedAs<Vector3>?,
		minimumFit: boolean?,
	})
		local viewport: ViewportFrame = scope:New("ViewportFrame") {
			Size = UDim2.fromScale(1,1),
			BackgroundTransparency = 1,
		} :: ViewportFrame
	
		local newCamera = Instance.new("Camera")
		newCamera.Parent = viewport
		newCamera:PivotTo(CFrame.identity)
	
		viewport.CurrentCamera = newCamera
	
		model.Parent = viewport
	
		local viewportModel = ViewportModel.new(viewport, newCamera)
		viewportModel:SetModel(model)
	
		task.defer(update, viewportModel, newCamera, model, props.minimumFit == true, Fusion.peek(props.cameraOrientation) or CFrame.identity, Fusion.peek(props.cameraOffset) or Vector3.zero)
		return viewport, function(cameraOrientation: CFrame?, cameraOffset: Vector3?)
			update(viewportModel, newCamera, model, props.minimumFit == true, cameraOrientation or Fusion.peek(props.cameraOrientation) or CFrame.identity, cameraOffset or Fusion.peek(props.cameraOffset) or Vector3.zero)
		end
	end
end
