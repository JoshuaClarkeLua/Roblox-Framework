local module = {}

local HttpService = game:GetService("HttpService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Assert = require(script.Parent.Assert)
local LuaUtils = require(script.Parent.LuaUtils)

export type Controls = {
	controllers: { { [any]: any } },
	activeControlModule: ModuleScript?,
	activeController: { [any]: any }?,
	touchJumpController: { [any]: any }?,
	moveFunction: (walkDirection: Vector3, relativeToCamera: boolean?) -> (),
	humanoid: Humanoid?,
	lastInputType: Enum.UserInputType,
	controlsEnabled: boolean,
	humanoidSeatedConn: RBXScriptConnection?,
	vehicleController: { [any]: any }?,
	touchControlFrame: Frame?,
	currentTorsoAngle: number,
	inputMoveVector: Vector3?,
	playerGui: PlayerGui?,
	touchGui: GuiObject?,
	playerGuiAddedConn: RBXScriptConnection?,

	GetMoveVector: (self: Controls) -> Vector3,
	GetEstimatedVRTorsoFrame: (self: Controls) -> CFrame,
	GetActiveController: (self: Controls) -> any,
	UpdateActiveControlModuleEnabled: (self: Controls) -> (),
	Enable: (self: Controls, enabled: boolean) -> (),
	Disable: (self: Controls) -> (),
	SelectComputerMovementModule: (self: Controls) -> (any, boolean),
	SelectTouchModule: (self: Controls) -> (any, boolean),
	calculateRawMoveVector: (self: Controls, humanoid: Humanoid, cameraRelativeMoveVector: Vector3) -> Vector3,
	OnRenderStepped: (self: Controls, dt: number) -> (),
	updateVRMoveVector: (self: Controls, moveVector: Vector3) -> Vector3,
	OnHumanoidSeated: (self: Controls, active: boolean, currentSeatPart: BasePart) -> (),
	OnCharacterAdded: (self: Controls, character: Model) -> (),
	OnCharacterRemoving: (self: Controls, character: Model) -> (),
	UpdateTouchGuiVisibility: (self: Controls) -> (),
	SwitchToController: (self: Controls, controlModule: any) -> (),
	UpdateMovementMode: (self: Controls) -> (),
	OnLastInputTypeChanged: (self: Controls, newLastInputType: Enum.UserInputType) -> (),
	OnComputerMovementModeChange: (self: Controls) -> (),
	OnTouchMovementModeChange: (self: Controls) -> (),
	CreateTouchGuiContainer: (self: Controls) -> (),
	GetClickToMoveController: (self: Controls) -> any,
}
export type PlayerModule = {
	cameras: { [any]: any },
	controls: Controls,

	GetCameras: (self: PlayerModule) -> { [any]: any },
	GetControls: (self: PlayerModule) -> Controls,
	GetClickToMoveController: (self: PlayerModule) -> any,
}
export type PartVisibilityProperties = {
	Transparency: boolean,
	CastShadow: boolean,
	CanCollide: boolean,
	CanTouch: boolean,
	CanQuery: boolean,
	EnableFluidForces: boolean,
	AudioCanCollide: boolean,
}
export type AgentParameters = {
	AgentRadius: number?, -- integer
	AgentHeight: number?, -- integer
	AgentCanJump: boolean?,
	AgentCanClimb: boolean?,
	WaypointSpacing: number?,
	Costs: { [string]: number }?,
}
export type ScreenRayProps = {
	Depth: number?,
	Distance: number?,
	IgnoreInsets: boolean?,
}
export type ScreenHitProps = {
	Depth: number?,
	Distance: number?,
	IgnoreInsets: boolean?,
	RaycastParams: RaycastParams?,
	CastFunction: ((origin: Vector3, direction: Vector3) -> RaycastResult?)?,
}
export type RaycastParamsProps = {
	FilterType: Enum.RaycastFilterType?,
	FilterDescendantsInstances: { Instance }?,
	CollisionGroup: string?,
	IgnoreWater: boolean?,
	RespectCanCollide: boolean?,
	BruteForceAllSlow: boolean?,
}

--LIMITS------------------------------------------
local LIMITS = {}
do
	-- Roblox engine minimum part size
	LIMITS.MIN_PART_SIZE = 0.001
	-- Roblox engine minimum part collider size
	LIMITS.MIN_PART_COLLIDER = 0.05
end

--HUMANOID CHARACTER------------------------------------------
do
	local HEAD_OFFSET = Vector3.new(0, 1.5, 0)
	local R15_HEAD_OFFSET = Vector3.new(0, 1.5, 0)
	local R15_HEAD_OFFSET_NO_SCALING = Vector3.new(0, 2, 0)
	local HUMANOID_ROOT_PART_SIZE = Vector3.new(2, 2, 1)

	function module.getHumanoidCharacterHeightOffset(character: Model): Vector3
		local humanoid = character:FindFirstChildWhichIsA("Humanoid")
		if not humanoid then
			error("No humanoid found in character")
		end
		local heightOffset: Vector3
		local bodyPartToFollow = humanoid.RootPart
		if humanoid.RigType == Enum.HumanoidRigType.R15 then
			if humanoid.AutomaticScalingEnabled then
				heightOffset = R15_HEAD_OFFSET

				local rootPart = humanoid.RootPart
				if bodyPartToFollow == rootPart then
					local rootPartSizeOffset = (rootPart.Size.Y - HUMANOID_ROOT_PART_SIZE.Y) / 2
					heightOffset = heightOffset + Vector3.new(0, rootPartSizeOffset, 0)
				end
			else
				heightOffset = R15_HEAD_OFFSET_NO_SCALING
			end
		else
			heightOffset = HEAD_OFFSET
		end
		return heightOffset
	end

	function module.isHumanoidCharacterAlive(character: Model): boolean
		local humanoid = character:FindFirstChildWhichIsA("Humanoid")
		return humanoid and humanoid.Parent ~= nil and humanoid.Health > 0
	end
end

--PLAYER------------------------------------------
do
	function module.observePlayerCharacter(player: Player, observer: (character: Model) -> ()): RBXScriptConnection
		local function onCharacterAdded(character: Model): ()
			character:WaitForChild("Humanoid")
			character:WaitForChild("HumanoidRootPart")
			if character.Parent == nil or not character:IsDescendantOf(workspace) or player.Parent ~= Players then
				return
			end
			observer(character)
		end
		if player.Character then
			task.spawn(onCharacterAdded, player.Character)
		end
		return player.CharacterAdded:Connect(onCharacterAdded)
	end
	
	function module.observePlayerBackpack(player: Player, observer: (backpack: Backpack) -> ()): RBXScriptConnection
		local backpack = player:FindFirstChildWhichIsA("Backpack")
		if backpack then
			task.spawn(observer, backpack)
		end
		return player.ChildAdded:Connect(function(inst: Instance)
			if inst:IsA("Backpack") then
				observer(inst)
			end
		end)
	end
	
	function module.observePlayerBackpackTools(player: Player, observer: (tool: Tool) -> ()): () -> ()
		local toolConn
		local backpackConn = module.observePlayerBackpack(player, function(backpack: Backpack): ()
			for _, tool in ipairs(backpack:GetChildren()) do
				if tool:IsA("Tool") then
					task.spawn(observer, tool)
				end
			end
			toolConn = backpack.ChildAdded:Connect(function(inst: Instance)
				if inst:IsA("Tool") then
					observer(inst)
				end
			end)
		end)
		return function()
			backpackConn:Disconnect()
			if toolConn then
				toolConn:Disconnect()
			end
		end
	end
end

--ANIMATION------------------------------------------
do
	function module.animationLoaded(track: AnimationTrack): boolean
		return track.Length > 0
	end

	function module.animationLoadedWait(track: AnimationTrack, timeout: number?): boolean
		if module.animationLoaded(track) then
			return true
		end
		local timeoutTime = os.clock() + (timeout or 30)
		repeat
			if os.clock() > timeoutTime then
				warn("animationLoadedWait() timed out")
				return false
			end
			task.wait()
		until module.animationLoaded(track)
		return true
	end

	function module.loadAnimation(animator: Animator, anim: Animation, timeout: number?): AnimationTrack
		local track = animator:LoadAnimation(anim)
		if not module.animationLoadedWait(track, timeout) then
			error("loadAnimation() failed to load animation")
		end
		return track
	end

	function module.loadAnimations<K>(
		animator: Animator,
		anims: { [K]: Animation },
		timeout: number?
	): { [K]: AnimationTrack }
		local tracks = {}
		for k, anim in pairs(anims) do
			tracks[k] = animator:LoadAnimation(anim)
		end
		for k, track in pairs(tracks) do
			if not module.animationLoadedWait(track, timeout) then
				error("loadAnimations() failed to load all animations")
			end
		end
		return tracks
	end
end

--DEBUG------------------------------------------
do
	local WAYPOINTS_FOLDER = Instance.new("Folder")
	WAYPOINTS_FOLDER.Name = "DebugWaypoints"
	WAYPOINTS_FOLDER.Parent = workspace.CurrentCamera
	local DEBUG_FOLDER = Instance.new("Folder")
	DEBUG_FOLDER.Name = "DebugInstances"
	DEBUG_FOLDER.Parent = workspace.CurrentCamera

	local function drawWaypoint(pos: Vector3): BasePart
		local p = Instance.new("Part")
		p.Position = pos
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one
		p.Transparency = 0.5
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = WAYPOINTS_FOLDER
		return p
	end

	function module.debugDrawRay(origin: Vector3, direction: Vector3, autoDestroy: boolean?, thickness: number?)
		local p = Instance.new("Part")
		p.Size = Vector3.new(thickness or 0.1, thickness or 0.1, direction.Magnitude)
		p.CFrame = CFrame.new(origin, origin + direction) * CFrame.new(0, 0, -p.Size.Z / 2)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 0.5
		task.defer(function()
			p.Parent = DEBUG_FOLDER
			if autoDestroy then
				task.delay(0.1, function()
					p:Destroy()
				end)
			end
		end)
		return p
	end

	function module.debugDrawPath(path: Path | { PathWaypoint }, autoDestroy: (number | boolean)?): Folder
		local folder = Instance.new("Folder")
		folder.Name = "Path"
		folder.Parent = WAYPOINTS_FOLDER
		for _, i in ipairs(folder:GetChildren()) do
			i:Destroy()
		end
		local wp = typeof(path) == "table" and path or path:GetWaypoints()
		for i, wp: PathWaypoint in ipairs(wp) do
			local p = drawWaypoint(wp.Position)
			p.Name = tostring(i)
			p.Parent = folder
		end
		if autoDestroy then
			if type(autoDestroy) == "number" then
				task.delay(autoDestroy, function()
					folder:Destroy()
				end)
			else
				task.delay(0.1, function()
					folder:Destroy()
				end)
			end
		end
		return folder
	end

	--[=[
		@function debugGetFunctionLevel
		@within CommonUtils
	
		Returns the level of the function's last call in the call stack.
		If it was not called previously, returns nil.
	
		@param fn ((...any) -> ...any) -- The function to search for.
		@param fromLevel? number -- The level to start searching from. Defaults to 0.
		@return number? -- The level of the function's last call in the call stack, or nil if it was not called at or above fromLevel.
	]=]
	function module.debugGetFunctionLevel(fn: (...any) -> ...any, fromLevel: number?): number?
		assert(
			not fromLevel or (fromLevel >= 0 and math.floor(fromLevel) == fromLevel),
			"Invalid parameter #2: 'fromLevel' must be a positive integer."
		)
		local thread = coroutine.running()
		local _level = 1
		if fromLevel then
			_level += fromLevel
		end
		local _fn
		repeat
			_level += 1
			_fn = debug.info(thread, _level, "f")
		until _fn == nil or _fn == fn
		return _fn and _level - 1 or nil
	end

	function module.debugDrawPart(cf: CFrame, size: Vector3, autoDestroy: boolean?): Part
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 0.5
		p.Color = Color3.new(1, 0, 0)
		task.defer(function()
			p.Parent = DEBUG_FOLDER
			if autoDestroy then
				task.delay(0.1, function()
					p:Destroy()
				end)
			end
		end)
		return p
	end
end

--ROBLOX CORE------------------------------------------
do
	function module.getPlayerModuleAsync(): PlayerModule
		if not RunService:IsClient() then
			error("getPlayerModuleAsync() is client only")
		end
		local player = Players.LocalPlayer
		local PlayerScripts = player:WaitForChild("PlayerScripts")
		return require(PlayerScripts:FindFirstChild("PlayerModule") :: any) :: PlayerModule
	end
end

--PART------------------------------------------
do
	--[=[
		@within RobloxUtils
		@function weldParts
	
		Welds one part to another
	
		@param part0: BasePart - The part to weld to
		@param part1: BasePart - The part to weld
		@param C0 CFrame? - Offset of part 1 from part 0
		@param C1 CFrame? - C1 is subtracted from C0 to give the final offset
		@return Weld - The weld
	]=]
	function module.weldParts(part0: BasePart, part1: BasePart, C0: CFrame?, C1: CFrame?): Weld
		local weld = Instance.new("Weld")
		local p0Name = part0.Name
		local p1Name = part1.Name
		weld.Name = `{p1Name} -> {p0Name}`
		weld.Part0 = part0
		weld.Part1 = part1
		weld.Parent = part1
		if C0 then
			weld.C0 = C0
		end
		if C1 then
			weld.C1 = C1
		end
		return weld
	end

	--[=[
		@within RobloxUtils
		@function weldConstraintParts
	
		Welds one part to another using a 'WeldConstraint'
	
		@param part0: BasePart - The part to weld to
		@param part1: BasePart - The part to weld
		@return WeldConstraint - The weld
	]=]
	function module.weldConstraintParts(part0: BasePart, part1: BasePart): WeldConstraint
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part0
		weld.Part1 = part1
		weld.Name = `{part0.Name} -> {part1.Name}`
		weld.Parent = part0
		return weld
	end

	--[=[
		@within RobloxUtils
		@function hidePart
	
		Sets the part to be invisible, non-collidable and non-detectable by raycasts.
	
		@param part: BasePart - The part to hide
	]=]
	function module.hidePart(part: BasePart, props: PartVisibilityProperties?): ()
		local setTransparency = not props or props.Transparency ~= false
		local setCastShadow = not props or props.CastShadow ~= false
		local setCanCollide = not props or props.CanCollide ~= false
		local setCanTouch = not props or props.CanTouch ~= false
		local setCanQuery = not props or props.CanQuery ~= false
		local setEnableFluidForces = not props or props.EnableFluidForces ~= false
		local setAudioCanCollide = not props or props.AudioCanCollide ~= false
		if setTransparency then
			if not part:GetAttribute("OriginalTransparency") then
				part:SetAttribute("OriginalTransparency", part.Transparency)
			end
			part.Transparency = 1
		end
		if setCastShadow then
			if not part:GetAttribute("OriginalCastShadow") then
				part:SetAttribute("OriginalCastShadow", part.CastShadow)
			end
			part.CastShadow = false
		end
		if setCanCollide then
			if not part:GetAttribute("OriginalCanCollide") then
				part:SetAttribute("OriginalCanCollide", part.CanCollide)
			end
			part.CanCollide = false
		end
		if setCanTouch then
			if not part:GetAttribute("OriginalCanTouch") then
				part:SetAttribute("OriginalCanTouch", part.CanTouch)
			end
			part.CanTouch = false
		end
		if setCanQuery then
			part:SetAttribute("OriginalCanQuery", part.CanQuery)
			if not part:GetAttribute("OriginalCanQuery") then
				part:SetAttribute("OriginalCanQuery", part.CanQuery)
			end
			part.CanQuery = false
		end
		if setEnableFluidForces then
			if not part:GetAttribute("OriginalEnableFluidForces") then
				part:SetAttribute("OriginalEnableFluidForces", part.EnableFluidForces)
			end
			part.EnableFluidForces = false
		end
		if setAudioCanCollide then
			if not part:GetAttribute("OriginalAudioCanCollide") then
				part:SetAttribute("OriginalAudioCanCollide", part.AudioCanCollide)
			end
			part.AudioCanCollide = false
		end
	end

	--[=[
		@within RobloxUtils
		@function showPart
	
		Sets the part to be visible, collidable and detectable by raycasts.
	
		@param part: BasePart - The part to show
	]=]
	function module.showPart(part: BasePart): ()
		local originalTransparency = part:GetAttribute("OriginalTransparency")
		if originalTransparency then
			part.Transparency = originalTransparency
		end
		local originalCastShadow = part:GetAttribute("OriginalCastShadow")
		if originalCastShadow then
			part.CastShadow = originalCastShadow
		end
		local originalCanCollide = part:GetAttribute("OriginalCanCollide")
		if originalCanCollide then
			part.CanCollide = originalCanCollide
		end
		local originalCanTouch = part:GetAttribute("OriginalCanTouch")
		if originalCanTouch then
			part.CanTouch = originalCanTouch
		end
		local originalCanQuery = part:GetAttribute("OriginalCanQuery")
		if originalCanQuery then
			part.CanQuery = originalCanQuery
		end
		local originalEnableFluidForces = part:GetAttribute("OriginalEnableFluidForces")
		if originalEnableFluidForces then
			part.EnableFluidForces = originalEnableFluidForces
		end
		local originalAudioCanCollide = part:GetAttribute("OriginalAudioCanCollide")
		if originalAudioCanCollide then
			part.AudioCanCollide = originalAudioCanCollide
		end
	end
end

--MODEL------------------------------------------
do
	function module.setModelNetworkOwner(model: Model, owner: Player?): ()
		local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		part.AssemblyRootPart:SetNetworkOwner(owner)
	end

	function module.assignModelPrimaryPart(model: Model): ()
		if model.PrimaryPart ~= nil then
			return
		end
		local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		local rootPart = part.AssemblyRootPart
		model.PrimaryPart = rootPart or part
	end

	function module.getModelPivotCFrame(model: Model, cf: CFrame): CFrame
		return cf + model:GetPivot().Position - model:GetBoundingBox().Position
	end

	function module.setModelBoundingBoxCFrame(model: Model, cframe: CFrame): ()
		model:PivotTo(module.getModelPivotCFrame(model, cframe))
	end

	function module.convertToolToModel(tool: Tool): Model
		local model = Instance.new("Model")
		model.Name = tool.Name
		model:PivotTo(tool:GetPivot())
		model.ModelStreamingMode = tool.ModelStreamingMode
		local primaryPart = tool.PrimaryPart
		for _, child in ipairs(tool:GetChildren()) do
			child.Parent = model
		end
		if primaryPart then
			model.PrimaryPart = primaryPart
		end
		tool:Destroy()
		return model
	end

	function module.wrapPartsInModel(parts: { BasePart }): Model
		local model = Instance.new("Model")
		for _, part in ipairs(parts) do
			part.Parent = model
		end
		return model
	end

	function module.weldModelParts(model: Model): () -> ()
		local primaryPart = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		if not primaryPart then
			error("Model has no parts to weld")
		end
		local welds = {}
		for _, inst in ipairs(model:GetDescendants()) do
			if inst:IsA("BasePart") and inst ~= primaryPart then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = inst
				weld.Part1 = primaryPart
				weld.Parent = primaryPart
				weld.Name = `{inst.Name} -> {primaryPart.Name}`
				weld:SetAttribute("PartWasAnchored", inst.Anchored)
				inst.Anchored = false
				table.insert(welds, weld)
			end
		end
		return function()
			for _, weld in ipairs(welds) do
				weld.Part1.Anchored = weld:GetAttribute("PartWasAnchored") == true
				weld:Destroy()
			end
		end
	end

	function module.makeModelTweenable(model: Model): ()
		module.assignModelPrimaryPart(model)
		module.weldModelParts(model)
	end

	function module.hideModel(model: Model, props: PartVisibilityProperties?): ()
		for _, inst in ipairs(model:GetDescendants()) do
			if inst:IsA("BasePart") then
				module.hidePart(inst, props)
			end
		end
	end

	function module.showModel(model: Model): ()
		for _, inst in ipairs(model:GetDescendants()) do
			if inst:IsA("BasePart") then
				module.showPart(inst)
			end
		end
	end
end

--PATHFINDING------------------------------------------
do
	function module.newPathfindingPath(agent: AgentParameters): Path
		if not Assert.isValid(agent.AgentRadius, "nil", "number", Assert.isInt) then
			error("AgentRadius must be an integer")
		end
		if not Assert.isValid(agent.AgentHeight, "nil", "number", Assert.isInt) then
			error("AgentHeight must be an integer")
		end
		if not Assert.isValid(agent.WaypointSpacing, "nil", "number") then
			error("WaypointSpacing must be a number")
		end
		if not Assert.isValid(agent.Costs, "nil", "table") then
			error("Costs must be a table")
		end
		if not Assert.isValid(agent.AgentCanJump, "nil", "boolean") then
			error("AgentCanJump must be a boolean")
		end
		if not Assert.isValid(agent.AgentCanClimb, "nil", "boolean") then
			error("AgentCanClimb must be a boolean")
		end
		return PathfindingService:CreatePath(agent)
	end

	function module.computePathfindingPathAsync(path: Path, start: Vector3, goal: Vector3): { PathWaypoint }
		path:ComputeAsync(start, goal)
		local waypoints: { PathWaypoint }
		if path.Status == Enum.PathStatus.Success then
			waypoints = path:GetWaypoints()
		else
			error("Failed to compute path")
		end
		return waypoints
	end
end

--DATASTORE------------------------------------------
do
	local function _checkValue(val: unknown): (boolean, string?)
		local _type = type(val)
		if _type == "number" then
			-- Check for NaN numbers
			if val ~= val or math.abs(val :: number) == math.huge then
				return false, "Invalid number"
			end
		elseif _type == "string" then
			-- Check for invalid characters
			for _, code in ipairs({ (val :: string):byte(1, (val :: string):len()) }) do
				if code < LuaUtils.LIMITS.ASCII_MIN or code > LuaUtils.LIMITS.ASCII_MAX then
					return false, "Invalid character"
				end
			end
		elseif _type == "table" then
			-- Check for invalid tables (only way to check for cyclic tables is to convert to JSON)
			local success, res = pcall(HttpService.JSONEncode, HttpService, val)
			if success then
				local check = HttpService:JSONDecode(res)
				-- Check for non-serializable keys or non-sequential arrays to prevent data loss
				for k, v in pairs(val :: { [any]: any }) do
					if check[k] == nil then
						return false, `Invalid table key: '{k} ({typeof(k)})'`
					end
				end
			else
				return false, "Invalid table"
			end
		elseif _type ~= "nil" and _type ~= "boolean" then
			return false, "Invalid value type"
		end
		return true
	end

	function module.isValidDataStoreValue(...: unknown): (boolean, string?)
		local n = select("#", ...)
		if n == 0 then
			error("No arguments provided")
		end
		local i = 1
		local val
		repeat
			val = select(i, ...)
			local success, err = _checkValue(val)
			if not success then
				return false, `Cannot store {err} '{val}'`
			end
			i += 1
		until i > n
		return true
	end
end

--INSTANCE------------------------------------------
do
	local function _getAttribute(instance: Instance, attribute: string, ...: Assert.Validate)
		Assert.param(instance, "Instance")(attribute, "string")
		local value = instance:GetAttribute(attribute)
		local success, err = Assert.isValid(value, ...)
		if not success then
			error(`Invalid attribute '{attribute}': {err}`, 3)
		end
		return value
	end

	local function _waitForAttribute(instance: Instance, attribute: string, ...: Assert.Validate)
		Assert.param(instance, "Instance")(attribute, "string")
		local thread = coroutine.running()
		local value = instance:GetAttribute(attribute)
		local yield = false
		if value == nil and instance:IsDescendantOf(game) then
			local err
			local conn = instance:GetAttributeChangedSignal(attribute):Connect(function()
				coroutine.resume(thread, instance:GetAttribute(attribute))
			end)
			local remConn = instance.AncestryChanged:Connect(function()
				if not instance:IsDescendantOf(game) then
					err = "Instance is no longer descendant of game"
					coroutine.resume(thread)
				end
			end)
			local waitT = task.delay(15, function()
				err = "Timeout"
				coroutine.resume(thread)
			end)
			yield = true
			value = coroutine.yield()
			conn:Disconnect()
			remConn:Disconnect()
			if coroutine.status(waitT) == "suspended" then
				coroutine.close(waitT)
			end
			if value == nil then
				task.spawn(error, debug.traceback(thread, `Attribute wait failed: {err}`, 2))
				error("")
			end
		end
		local success, err = Assert.isValid(value, ...)
		if not success then
			if yield then
				task.spawn(error, debug.traceback(thread, `Invalid attribute '{attribute}': {err}`, 2))
				error("")
			else
				error(`Invalid attribute '{attribute}': {err}`, 2)
			end
		end
		return value
	end

	function module.expectAncestor(
		instance: Instance,
		filter: string | (inst: Instance) -> boolean,
		...: Assert.Validate
	): Instance
		local inst
		if type(filter) == "function" then
			local parent = instance.Parent
			while parent do
				if filter(parent) then
					break
				end
				parent = parent.Parent
			end
			inst = parent
		else
			inst = instance:FindFirstAncestor(filter)
			if not inst then
				error(`Expected ancestor missing: {instance:GetFullName()}.{filter}`)
			end
		end
		local success, err = false, "Matching instance not found"
		if inst then
			success, err = Assert.isValid(inst, ...)
		end
		if not success then
			error(`Expected ancestor missing: {err}`)
		end
		return inst
	end

	function module.expectChild(instance: Instance, name: string, ...: Assert.Validate): Instance
		local child = instance:FindFirstChild(name)
		if not child then
			error(`Expected child missing: {instance:GetFullName()}.{name}`)
		end
		local success, err = Assert.isValid(child, ...)
		if not success then
			error(`Invalid child {instance:GetFullName()}.{name}: {err}`)
		end
		return child
	end

	function module.expectDescendant(instance: Instance, name: string, ...: Assert.Validate): Instance
		local child = instance:FindFirstChild(name, true)
		if not child then
			error(`Expected descendant missing: {instance:GetFullName()}.{name}`)
		end
		local success, err = Assert.isValid(child, ...)
		if not success then
			error(`Invalid child {instance:GetFullName()}.{name}: {err}`)
		end
		return child
	end

	function module.getAttribute(
		instance: Instance,
		attribute: string | { string | Assert.Validate },
		...: Assert.Validate
	): any
		if type(attribute) == "table" then
			_getAttribute(instance, table.unpack(attribute :: any))
		end
		return _getAttribute(instance :: Instance, attribute :: string, ...)
	end

	function module.waitForDescendant(instance: Instance, name: string?, ...: Assert.Validate): Instance
		if instance.Parent == nil then
			error("Instance.Parent is nil")
		end
		for _, inst in ipairs(instance:GetDescendants()) do
			if (not name or inst.Name == name) and Assert.isValid(inst, ...) then
				return inst
			end
		end
		local destroyConn, descAddedConn
		local thread = coroutine.running()
		destroyConn = instance.AncestryChanged:Connect(function()
			if instance.Parent == nil then
				pcall(coroutine.resume, thread)
			end
		end)
		descAddedConn = instance.DescendantAdded:Connect(function(inst)
			pcall(coroutine.resume, thread, inst)
		end)
		local inst
		repeat
			inst = coroutine.yield()
		until (inst and (not name or inst.Name == name) and Assert.isValid(inst, ...)) or instance.Parent == nil
		destroyConn:Disconnect()
		descAddedConn:Disconnect()
		if instance.Parent == nil then
			error("Instance.Parent is nil")
		end
		return inst
	end

	function module.waitForAttribute(
		instance: Instance,
		attribute: string | { string | Assert.Validate },
		...: Assert.Validate
	): any
		if type(attribute) == "table" then
			_waitForAttribute(instance, table.unpack(attribute :: any))
		end
		return _waitForAttribute(instance :: Instance, attribute :: string, ...)
	end

	function module.observeProperty(
		instance: Instance,
		property: string,
		observer: (value: any) -> ()
	): RBXScriptConnection
		task.spawn(observer, instance[property])
		return instance:GetPropertyChangedSignal(property):Connect(function()
			task.spawn(observer, instance[property])
		end)
	end

	function module.observeAttribute(
		instance: Instance,
		attribute: string,
		observer: (value: any) -> (),
		...: Assert.Validate
	): RBXScriptConnection
		local traceback = debug.traceback("", 2)
		local function onAttributeChanged(...): ()
			local success, val = pcall(module.getAttribute, instance, attribute, ...)
			if not success then
				warn(val, "\ntraceback:", traceback)
				return
			end
			observer(val)
		end
		onAttributeChanged(...)
		local validate = { ... }
		return instance:GetAttributeChangedSignal(attribute):Connect(function()
			onAttributeChanged(table.unpack(validate))
		end)
	end

	function module.getDescendantWithFilter(inst: Instance, filter: (desc: Instance) -> boolean): Instance?
		for _, desc in ipairs(inst:GetDescendants()) do
			if filter(desc) then
				return desc
			end
		end
		return
	end

	function module.getChildWithFilter(inst: Instance, filter: (desc: Instance) -> boolean): Instance?
		for _, child in ipairs(inst:GetChildren()) do
			if filter(child) then
				return child
			end
		end
		return
	end

	function module.getAncestorWithFilter(inst: Instance, filter: (ancestor: Instance) -> boolean): Instance?
		local ancestor = inst.Parent
		while ancestor ~= nil do
			if filter(ancestor) then
				return ancestor
			end
			ancestor = ancestor.Parent
		end
		return
	end

	function module.getDescendantsWithFilter(inst: Instance, filter: (desc: Instance) -> boolean): { any }
		local descendants = {}
		for _, desc in ipairs(inst:GetDescendants()) do
			if filter(desc) then
				table.insert(descendants, desc)
			end
		end
		return descendants
	end
end

--OTHER------------------------------------------
do
	local GENERIC_OBJECT_CLEANUP_METHODS = {
		"Destroy",
		"Disconnect",
		"Cancel",
		"DoCleanup",
	}
	function module.tween(object: Instance, tweenInfo: TweenInfo, properties: { [any]: any }): ()
		local thread = coroutine.running()
		local function resumeThread(): ()
			pcall(task.spawn, thread)
		end
		local tween: Tween = TweenService:Create(object, tweenInfo, properties)
		local completeConn, destroyConn
		completeConn = tween.Completed:Connect(resumeThread)
		destroyConn = object.Destroying:Connect(resumeThread)
		tween:Play()
		coroutine.yield()
		completeConn:Disconnect()
		destroyConn:Disconnect()
		tween:Cancel()
		tween:Destroy()
	end

	function module.cleanup(object: any, cleanupMethod: string?): ()
		if object ~= nil then
			local t = typeof(object)
			if cleanupMethod then
				object[cleanupMethod](object)
			elseif t == "Instance" then
				object:Destroy()
			elseif t == "function" then
				task.spawn(object)
			elseif t == "thread" then
				task.cancel(object)
			elseif t == "RBXScriptConnection" then
				object:Disconnect()
			elseif t == "table" then
				for _, genericCleanupMethod in GENERIC_OBJECT_CLEANUP_METHODS do
					if typeof(object[genericCleanupMethod]) == "function" then
						object[genericCleanupMethod](object)
						break
					elseif typeof(object[genericCleanupMethod:lower()]) == "function" then
						object[genericCleanupMethod:lower()](object)
						break
					end
				end
			else
				error("Failed to get cleanup function for object " .. t .. ": " .. tostring(object))
			end
		end
	end

	function module.newProximityPrompt(parent: Instance, actionText: string?, objectText: string?, keys: { MouseKeyboard: Enum.KeyCode?, Gamepad: Enum.KeyCode? }?): ProximityPrompt
		local prompt = Instance.new("ProximityPrompt")
		if actionText then
			prompt.ActionText = actionText
		end
		if objectText then
			prompt.ObjectText = objectText
		end
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = 10
		prompt.HoldDuration = 0
		if keys then
			if keys.MouseKeyboard then
				prompt.KeyboardKeyCode = keys.MouseKeyboard
			end
			if keys.Gamepad then
				prompt.GamepadKeyCode = keys.Gamepad
			end
		end
		prompt.Parent = parent
		return prompt
	end
end

--RAYCAST------------------------------------------
do
	local function _getScreenHit(x: number, y: number, props: ScreenHitProps): RaycastResult?
		props.Distance = props.Distance or 1024
		local ray = module.screenPointToRay(x, y, props)
		local hit = props.CastFunction and props.CastFunction(ray.Origin, ray.Direction * props.Distance) or workspace:Raycast(ray.Origin, ray.Direction * props.Distance, props.RaycastParams)
		if hit then
			return hit
		end
		return
	end
	
	function module.screenPointToRay(x: number, y: number, props: ScreenRayProps): Ray
		local camera = workspace.CurrentCamera
		if props.IgnoreInsets ~= false then
			return camera:ViewportPointToRay(x, y, props.Depth)
		else
			return camera:ScreenPointToRay(x, y, props.Depth)
		end
	end
	
	function module.getScreenCenterRay(props: ScreenRayProps): Ray
		return module.screenPointToRay(workspace.CurrentCamera.ViewportSize.X / 2, workspace.CurrentCamera.ViewportSize.Y / 2, props)
	end
	
	function module.getScreenCenterRayFromFocus(props: ScreenRayProps): Ray
		local camera = workspace.CurrentCamera
		local focus = camera.Focus.Position
		local camPos = camera.CFrame.Position
		local camToFocus = focus - camPos
		local depth = camToFocus.Magnitude
		local _props = props or {}
		_props.Depth = depth
		return module.getScreenCenterRay(_props)
	end
	
	function module.raycastParams(props: RaycastParamsProps): RaycastParams
		local params = RaycastParams.new()
		params.FilterType = props.FilterType or Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = props.FilterDescendantsInstances or {}
		params.CollisionGroup = props.CollisionGroup or "Default"
		params.IgnoreWater = props.IgnoreWater or true
		params.RespectCanCollide = props.RespectCanCollide or false
		params.BruteForceAllSlow = props.BruteForceAllSlow or false
		return params
	end
	
	function module.getScreenHit(x: number, y: number, props: ScreenHitProps?): RaycastResult?
		return _getScreenHit(x, y, props or {})
	end
	
	function module.getScreenCenterHit(props: ScreenHitProps?): RaycastResult?
		return module.getScreenHit(workspace.CurrentCamera.ViewportSize.X / 2, workspace.CurrentCamera.ViewportSize.Y / 2, props)
	end
	
	function module.getScreenCenterHitFromFocus(props: ScreenHitProps?): RaycastResult?
		local camera = workspace.CurrentCamera
		local focus = camera.Focus.Position
		local camPos = camera.CFrame.Position
		local camToFocus = focus - camPos
		local depth = camToFocus.Magnitude
		local _props = props or {}
		_props.Depth = depth
		return module.getScreenCenterHit(_props)
	end
end

module.LIMITS = LIMITS
return module
