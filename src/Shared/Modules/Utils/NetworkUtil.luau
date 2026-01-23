local module = {}


local RATE_LIMIT = 490 -- requests / min
local REQUEST_WAIT = 60 / RATE_LIMIT

local requests = 0

function module.queueRequestAsync(func: (...any) -> ...any, ...: any)
	requests += 1
	task.wait(requests * REQUEST_WAIT)
	local vals = table.pack(pcall(function(...: any)
		return func(...)
	end, ...))
	requests -= 1
	return table.unpack(vals)
end

function module.queueRequest(callback: (...any) -> (), errorHandler: (err: any) -> (), func: (...any) -> ...any, ...: any)
	requests += 1
	task.delay(requests * REQUEST_WAIT, function(...: any)
		xpcall(function(...)
			local vals = table.pack(func(...))
			requests -= 1
			task.spawn(callback, table.unpack(vals))
		end, function(...)
			requests -= 1
			task.spawn(errorHandler, ...)
		end, ...)
	end, ...)
end

return module