local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Promise = require(ReplicatedStorage.Packages.Promise)
local isInt = require(ReplicatedStorage.Utils.Util.isInt)
local isValid = require(ReplicatedStorage.Utils.Util.isValid)

export type AgentParameters = {
	AgentRadius: number?; -- integer
	AgentHeight: number?; -- integer
	AgentCanJump: boolean?;
	AgentCanClimb: boolean?;
	WaypointSpacing: number?;
	Costs: { [string]: number }?;
}

local module = {}

function module.newPath(agent: AgentParameters): Path
	if not isValid(agent.AgentRadius, 'nil', 'number', isInt) then
		error("AgentRadius must be an integer")
	end
	if not isValid(agent.AgentHeight, 'nil', 'number', isInt) then
		error("AgentHeight must be an integer")
	end
	if not isValid(agent.WaypointSpacing, 'nil', 'number') then
		error("WaypointSpacing must be a number")
	end
	if not isValid(agent.Costs, 'nil', 'table') then
		error("Costs must be a table")
	end
	if not isValid(agent.AgentCanJump, 'nil', 'boolean') then
		error("AgentCanJump must be a boolean")
	end
	if not isValid(agent.AgentCanClimb, 'nil', 'boolean') then
		error("AgentCanClimb must be a boolean")
	end
	return PathfindingService:CreatePath(agent)
end

function module.compute(path: Path, start: Vector3, goal: Vector3): Promise.Promise<{ PathWaypoint }?>
	return Promise.try(function()
		path:ComputeAsync(start, goal)
		local waypoints: { PathWaypoint }?
		if path.Status == Enum.PathStatus.Success then
			waypoints = path:GetWaypoints()
		end
		return waypoints
	end):timeout(30)
end

return module