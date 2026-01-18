local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Signal = require(ReplicatedStorage.Packages.Signal)

--[=[ 
	@class TimeUtil
	@tag Util

	Contains time related utility functions.
]=]
local Util = {}
local OnDayChanged = Signal.new()

--[=[
	@within TimeUtil

	Returns the current unix timestamp.
	Not synced between servers and clients.

	@return number -- The unix timestamp
]=]
function Util.time()
	return time()
end

--[=[
	@function syncTime
	@within TimeUtil

	Returns the current unix timestamp.
	Synced between servers and clients.

	@return number -- The unix timestamp
]=]
function Util.syncTime()
	return workspace:GetServerTimeNow()
end

function Util.getPingAdjustedTime()
	local t = Util.syncTime()
	if RunService:IsClient() then
		t += Players.LocalPlayer:GetNetworkPing()
	end
	return t
end

--[=[
	@method getWeek
	@within TimeUtil

	Returns the week number of the given unix timestamp.
	Current week if no timestamp is given.

	@param t number -- The unix timestamp
	@return number -- The week number
]=]
function Util.getWeek(t: number?)
	t = t or Util.syncTime()
	return math.floor((t - Util.SECONDS.DAY * 3) / Util.SECONDS.WEEK) + 1
end

--[=[
	@method getDay
	@within TimeUtil

	Returns the day number of the given unix timestamp.
	Current day if no timestamp is given.

	@param t number -- The unix timestamp
	@return number -- The day number
]=]
function Util.getDay(t: number?)
	t = t or Util.syncTime()
	return math.floor(t / Util.SECONDS.DAY)
end

--[=[
	@method getDayStart
	@within TimeUtil

	Returns the unix timestamp of the start of the given day.
	Current day if no day number is given.

	@param day number? -- The day number
	@return number -- The unix timestamp
]=]
function Util.getDayStart(day: number?)
	day = day or Util.getDay()
	return day * Util.SECONDS.DAY
end

--[=[
	@method getWeekStart
	@within TimeUtil

	Returns the unix timestamp of the start of the given week.
	Current week if no week number is given.

	@param week number? -- The week number
	@return number -- The unix timestamp
]=]
function Util.getWeekStart(week: number?)
	week = week or Util.getWeek()
	return (week :: number - 1) * Util.SECONDS.WEEK + Util.SECONDS.DAY * 3
end

--[=[
	@method getWeekDay
	@within TimeUtil

	Returns the week day number (0 = Sunday, 6 = Saturday) of the given unix timestamp.
	Current day if no timestamp is given.

	@param t number? -- The unix timestamp
	@return number -- The day number
]=]
function Util.getWeekDay(t: number?)
	t = t or Util.syncTime()
	t -= Util.getWeekStart(Util.getWeek(t))
	return math.floor(t / Util.SECONDS.DAY)
end

--[=[
	@method getWeekDayStart
	@within TimeUtil

	Returns the unix timestamp of the start of the given week day.
	Current week day if no week day number is given.

	@param weekDay number? -- The week day number
	@return number -- The unix timestamp
]=]
function Util.getWeekDayStart(weekDay: number, t: number?)
	return Util.getWeekStart(t) + Util.SECONDS.DAY * weekDay
end

--[=[
	@method getWeekInterval
	@within TimeUtil

	Returns the interval number of the given unix timestamp.
	Current interval if no timestamp is given.

	Ex: If interval is 86400 (1 day), then the interval number is the day number.
		If interval is 3600 (1 hour), then the interval number is the number of hours since the start of the week.

	@param interval number -- The interval in seconds
	@param t number? -- The unix timestamp
	@return number -- The interval number
]=]
function Util.getWeekInterval(interval: number, t: number?)
	t = t or time
	t -= Util.getWeekStart(Util.getWeek(t))
	return math.floor(t :: number / interval)
end

--[=[
	@method getWeekIntervalStart
	@within TimeUtil

	Returns the unix timestamp of the start of the given interval.
	Current interval if no interval number is given.

	@param interval number -- The interval in seconds
	@param intervalNum number? -- The interval number
	@param t number? -- The unix timestamp
	@return number -- The unix timestamp
]=]
function Util.getWeekIntervalStart(interval: number, intervalNum: number?, t: number?)
	intervalNum = intervalNum or Util.getWeekInterval(interval)
	return Util.getWeekStart(t) + interval * intervalNum :: number
end

function Util.format(fmt: string, s: number)
	local d,h,m = 
		fmt:match("%%d"),
		fmt:match("%%h"),
		fmt:match("%%m")
	local str
	if d then
		local d = math.floor(s / Util.SECONDS.DAY)
		fmt = fmt:gsub("%%d", string.format("%d", d))
		s -= d * Util.SECONDS.DAY
	end
	if h then
		local h = math.floor(s / Util.SECONDS.HOUR)
		str = string.format("%02d", h)
		fmt = fmt:gsub("%%h", d and str or string.format("%d", h))
		s -= h * Util.SECONDS.HOUR
	end
	if m then
		local m = math.floor(s / 60)
		str = string.format("%02d", m)
		fmt = fmt:gsub("%%m", h and str or string.format("%d", m))
		s -= m * 60
	end
	if s % 60 ~= 0 then
		str = string.format("%02d", math.ceil(s))
		fmt = fmt:gsub("%%s", m and str or string.format("%d", s))
	else
		fmt = fmt:gsub("%%ss", "")
	end
	return fmt
end

function Util.formatTimer(s: number)
	if s < 0 then
		return "00s"
	end
	local fmt
	if s < 60 then
		fmt = "%ss"
	elseif s < Util.SECONDS.HOUR then
		fmt = "%mm %ss"
	elseif s < Util.SECONDS.DAY then
		fmt = "%hh %mm %ss"
	else
		fmt = "%dd %hh %mm %ss"
	end
	return Util.format(fmt, s)
end


do
	local lastT = Util.syncTime()
	local function onUpdate(): ()
		local t = Util.syncTime()
		local dt = t - lastT

		-- Check if day changed
		local lastDay = Util.getDay(lastT)
		local currentDay = Util.getDay(t)
		if lastDay ~= currentDay then
			OnDayChanged:Fire(currentDay)
		end

		lastT = t
	end
	RunService.Heartbeat:Connect(onUpdate)
end

Util.SECONDS = {
	HOUR = 3600,
	DAY = 86400,
	WEEK = 604800,
}
Util.OnDayChanged = OnDayChanged
return Util