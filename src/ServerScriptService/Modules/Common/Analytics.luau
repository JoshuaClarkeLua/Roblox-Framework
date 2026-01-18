local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Promise = require(ReplicatedStorage.Packages.Promise)
local Analytics = {}
local calls: {
	[Player]: {
		promise: Promise.PromiseAny,
		queue: { { string | any } }, -- { { fn: string, ...: any } }
	},
} =
	{}
local eventBatches: { [Player]: { [string]: number } } = {}

local MAX_CALLS_PER_MINUTE = 20
local CALL_RATE_LIM = 60 / (MAX_CALLS_PER_MINUTE - 5) -- seconds

local function getCalls(player: Player): { Promise.PromiseAny }?
	return calls[player]
end

local _call
_call = Promise.promisify(function(player: Player, fn: string, ...: any): ()
	print(player, fn, ...)
	return AnalyticsService[fn](AnalyticsService, player, ...)
end)

local function addCall(fn: string, player: Player, ...: any): ()
	local data = getCalls(player)
	if data then
		table.insert(data.queue, { fn, ... })
	else
		local queue = { { fn, ... } }
		local p = Promise.try(function()
			while #queue > 0 do
				local args = table.remove(queue, 1)
				local success, err = _call(player, table.unpack(args)):await()
				if not success then
					warn(err)
				end
				task.wait(CALL_RATE_LIM)
			end
		end)
		data = {
			promise = p,
			queue = queue,
		}
		calls[player] = data
		p:finally(function()
			if calls[player] and calls[player] == data then
				calls[player] = nil
			end
		end)
	end
end

local function logBatchEvents(): ()
	for player, events in pairs(eventBatches) do
		for event, count in pairs(events) do
			Analytics.LogCustomEvent(player, event, count)
		end
		eventBatches[player] = nil
	end
end

function Analytics.LogCustomEvent(
	player: Player,
	name: string,
	value: number?,
	fields: { [Enum.AnalyticsCustomFieldKeys]: string | number }?
): ()
	return addCall("LogCustomEvent", player, name, value, fields)
end

function Analytics.LogEconomyEvent(
	player: Player,
	currencyType: string,
	amount: number,
	endingBalance: number,
	transactionType: string,
	itemSku: string?,
	fields: { [Enum.AnalyticsCustomFieldKeys]: string | number }?
): ()
	return addCall(
		"LogEconomyEvent",
		player,
		amount < 0 and Enum.AnalyticsEconomyFlowType.Sink or Enum.AnalyticsEconomyFlowType.Source,
		currencyType,
		math.abs(amount),
		endingBalance,
		transactionType,
		itemSku,
		fields
	)
end

function Analytics.LogFunnelStepEvent(
	player: Player,
	funnelName: string,
	funnelSessionId: string?,
	step: number?,
	stepName: string?,
	fields: { [Enum.AnalyticsCustomFieldKeys]: string | number }?
): ()
	return addCall("LogFunnelStepEvent", player, funnelName, funnelSessionId, step, stepName, fields)
end

function Analytics.LogOnboardingFunnelStepEvent(
	player: Player,
	step: number,
	stepName: string?,
	fields: { [Enum.AnalyticsCustomFieldKeys]: string | number }?
): ()
	return addCall("LogOnboardingFunnelStepEvent", player, step, stepName, fields)
end

function Analytics.LogProgressionCompleteEvent(
	player: Player,
	progressionPathName: string,
	level: number,
	levelName: string?,
	fields: { [Enum.AnalyticsCustomFieldKeys]: string | number }?
): ()
	return addCall("LogProgressionCompleteEvent", player, progressionPathName, level, levelName, fields)
end

function Analytics.LogProgressionEvent(
	player: Player,
	progressionPathName: string,
	status: Enum.AnalyticsProgressionType,
	level: number,
	levelName: string?,
	fields: { [Enum.AnalyticsCustomFieldKeys]: string | number }?
): ()
	return addCall("LogProgressionEvent", player, progressionPathName, status, level, levelName, fields)
end

function Analytics.LogProgressionFailEvent(
	player: Player,
	progressionPathName: string,
	level: number,
	levelName: string?,
	fields: { [Enum.AnalyticsCustomFieldKeys]: string | number }?
): ()
	return addCall("LogProgressionFailEvent", player, progressionPathName, level, levelName, fields)
end

function Analytics.LogProgressionStartEvent(
	player: Player,
	progressionPathName: string,
	level: number,
	levelName: string?,
	fields: { [Enum.AnalyticsCustomFieldKeys]: string | number }?
): ()
	return addCall("LogProgressionStartEvent", player, progressionPathName, level, levelName, fields)
end

function Analytics.LogCustomEventBatch(player: Player, name: string) 
	local events = eventBatches[player]
	if not events then
		events = {}
		eventBatches[player] = events
	end
	local count = events[name] or 0
	events[name] = count + 1
end

do
	local batchThread = task.spawn(function()
		while true do
			task.wait(30)
			logBatchEvents()
		end
	end)
	game:BindToClose(function()
		if coroutine.status(batchThread) == "suspended" then
			coroutine.close(batchThread)
		end
		if RunService:IsStudio() then
			return
		end
		CALL_RATE_LIM = 30/MAX_CALLS_PER_MINUTE
		logBatchEvents()
		local promises = {}
		for player, data in pairs(calls) do
			table.insert(promises, data.promise)
		end
		Promise.all(promises):await()
	end)
end
return Analytics
