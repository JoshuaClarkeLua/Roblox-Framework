local module = {}

--LIMITS------------------------------------------
local LIMITS = {}
do
	-- Max 32-bit signed integer
	LIMITS.INT32_MAX = 2147483647
	-- Min 32-bit signed integer
	LIMITS.INT32_MIN = -2147483648
	-- Max 32-bit unsigned integer
	LIMITS.UINT32_MAX = 4294967295
	-- Min 32-bit unsigned integer
	LIMITS.UINT32_MIN = 0
	-- Float (32-bit floating-point) max integer with precision
	LIMITS.FL_INT_MAX = 2^24
	-- Float (32-bit floating-point) min integer with precision
	LIMITS.FL_INT_MIN = -2^24
	-- Double (64-bit double-precision floating-point) max integer with precision
	LIMITS.DB_INT_MAX = 2^53
	-- Double (64-bit double-precision floating-point) min integer with precision
	LIMITS.DB_INT_MIN = -2^53
	-- 32-bit float epsilon
	LIMITS.FL_EPSILON = 2^(-23)
	-- Max precise 64-bit integer double
	LIMITS.INT_MAX = LIMITS.DB_INT_MAX
	-- Min precise 64-bit integer double
	LIMITS.INT_MIN = LIMITS.DB_INT_MIN
	-- Max Standard ASCII character. This is the highest ASCII character that can be saved to the Roblox datastore.
	LIMITS.ASCII_MAX = 0b1111111
	-- Max Extended ASCII character
	LIMITS.ASCII_EXT_MAX = 0b11111111
	LIMITS.ASCII_MIN = 0
	-- Vector integer precision max/min
	LIMITS.VECTOR_INT_MAX = LIMITS.FL_INT_MAX
	-- Vector integer precision min/max
	LIMITS.VECTOR_INT_MIN = LIMITS.FL_INT_MIN
end

--FUNCTION------------------------------------------
do
	local function _errorOnYield(thread: thread, fn: (...any) -> ...any, resumed: boolean, success: boolean, ...: any): ...any
		if coroutine.status(thread) == "suspended" then
			if fn == require then
				error("Module require cannot yield", 3)
			else
				error("Function cannot yield", 3)
			end
		end
		if not resumed then
			error("Failed to resume thread", 3)
		end
		if not success then
			error((...), 0)
		end
		return ...
	end
	function module.noYield(fn: (...any) -> ...any, ...: any): ...any
		local thread = coroutine.create(function(...)
			return xpcall(fn, debug.traceback, ...)
		end)
		return _errorOnYield(thread, fn, coroutine.resume(thread, ...))
	end
end

--TABLE------------------------------------------
do
	function module.freezeTable<T>(tbl: T): T
		local function Freeze(t: { [any]: any })
			for k, v in pairs(t) do
				if type(v) == "table" then
					Freeze(v)
				end
			end
			pcall(table.freeze, t)
			return t
		end
		return Freeze(tbl :: any)
	end
end

--STRING------------------------------------------
do

	--[=[
		@within StringUtil
		@function toDisplayName
	
		Converts a string to a display name.
		Separators: spaces " ", underscores "_", dashes "-", periods ".",
		colon ":" or commas ","
	
		@param str: string - The string to convert
		@return string - The converted string
	]=]
	function module.stringToDisplayName(str: string): string
		if str == "" then return str end
		--str = str:gsub("[_:,%.%-]", " "):lower()
		str = str
			:gsub("[_:%-%,%.]", " ")           -- common delimiters → space
			--:gsub("(%u)(%u%l)", "%1 %2")       -- XMLHttpRequest → XML HttpRequest
			:gsub("(%l)(%u)", "%1 %2")         -- camelCase → camel Case
			:gsub("%s+", " ")                   -- collapse multiple spaces
		local result = {}
	
		for word in str:gmatch("%S+") do
			local capitalizedWord = word:sub(1, 1):upper() .. word:sub(2)
			table.insert(result, capitalizedWord)
		end
	
		return table.concat(result, " ")
	end
	
	--[=[
		@within StringUtil
		@function getLayoutIndex
	
		Gets the layout index of a string.
		Shorter = lower index
		Longer = higher index
	
		@param str: string - The string to get the layout index of
		@return number - The layout index of the string
	]=]
	function module.getStringLayoutIndex(str: string, min: number?, max: number?): number
		local layoutVal = (LIMITS.ASCII_MAX + 1) * (#str - 1) + (min or LIMITS.UINT32_MIN)
		for i, c in ipairs(str:split("")) do
			layoutVal += string.byte(c)
		end
		return math.min(layoutVal, (max or LIMITS.UINT32_MAX))
	end
	
	function module.isStringEmpty(str: string): boolean
		return str == "" or str:gsub(" ", "") == ""
	end
end

--NUMBER------------------------------------------
do
	local NumberAbbreviations = {
		"",
		"K",
		"M",
		"B",
		"T",
		"QA",
		"QI",
		"SX",
		"SP",
		"OC",
		"NO",
		"DC",
		"UD",
		"DD",
		"TD",
		"QAD",
		"QID",
		"SXD",
		"SPD",
		"OCD",
		"NOD",
		"VG",
		"UVG",
	}
	local romanNumeralMap: { { string | number } } = {
		{ 1000000, "_M" },
		{ 500000, "_D" },
		{ 100000, "_C" },
		{ 50000, "_L" },
		{ 10000, "_X" },
		{ 5000, "_V" },
		{ 1000, "M" },
		{ 900, "CM" },
		{ 500, "D" },
		{ 400, "CD" },
		{ 100, "C" },
		{ 90, "XC" },
		{ 50, "L" },
		{ 40, "XL" },
		{ 10, "X" },
		{ 9, "IX" },
		{ 5, "V" },
		{ 4, "IV" },
		{ 1, "I" },
	}
	
	-- Front digits will always go from 1-3 no matter what minDigits is.
	function module.abbreviateNumber(n: number, minDigits: number?, trailingZeros: boolean?)
		n = math.floor(n)
		if n < 1000 then
			return string.format("%d", n)
		elseif n < 10000 then
			return module.commas(n)
		end
	
		local _minDigits = minDigits or 3
		local sign = math.sign(n) < 0 and "-" or ""
		n = math.abs(n)
		local nString = string.format("%f", n)
		local intString = nString:gsub("%..+", "")
		local frontDigits = ((#intString - 1) % 3) + 1
		local front = string.sub(intString, 1, frontDigits)
		local back = ""
		if _minDigits > frontDigits then
			local backStrLen = _minDigits - frontDigits
			local backstr = intString:sub(frontDigits + 1, math.min(_minDigits, #intString - frontDigits)):gsub("0+$", "")
			local nbackstr = tonumber(backstr)
	
			if nbackstr then
				back = "." .. backstr
			elseif trailingZeros then
				back = "."
			end
			if trailingZeros and #backstr < backStrLen then
				back ..= string.rep("0", backStrLen - #backstr)
			end
		end
		return sign .. front .. back .. NumberAbbreviations[math.floor((#intString - 1) / 3) + 1]
	end
	
	function module.formatNumberPercent(n: number, minDigits: number?, trailingZeros: boolean?): string
		local _minDigits = minDigits or 3
		local sign = math.sign(n) < 0 and "-" or ""
		n = math.abs(n)
		local nString = string.format("%f", n)
		local intString = nString:gsub("%..+", "")
	
		local d = _minDigits - #intString
		local str = intString
		if d > 0 then
			local fract = nString:gsub(".+%.", ""):gsub("0+$", "")
			local nfract = tonumber(fract)
			if nfract then
				str ..= "." .. fract:sub(1, math.min(d, #fract))
			elseif trailingZeros then
				str ..= "."
			end
			if trailingZeros and #fract < d then
				str ..= string.rep("0", d - #fract)
			end
		end
		return sign .. str
	end
	
	function module.formatNumberRoman(number: number) -- converts integers into roman numberals (12 --> XII, 9 --> IV, 129 -->CXXIX)
		local roman = ""
		while number > 0 do
			for index, v in pairs(romanNumeralMap) do
				local romanChar = v[2] :: string
				local int = v[1] :: number
				while number >= int do
					roman = roman .. romanChar
					number = number - int
				end
			end
		end
		return roman
	end
	
	-- Converts a number into a time string (1:00:00:00), only includes hours and days if necessary
	function module.formatNumberTime(number: number)
		number = math.ceil(number)
		local seconds = number % 60
		local minutes = math.floor((number / 60) % 60)
		local hours = math.floor((number / 3600) % 24)
		local days = math.floor(number / 86400)
	
		local timeString = ""
		if days > 0 then
			timeString ..= days .. ":"
		end
	
		if hours > 0 or days > 0 then
			timeString ..= string.format("%02d", hours) .. ":"
		end
	
		if minutes > 0 or hours > 0 or days > 0 then
			timeString ..= string.format("%02d", minutes) .. ":"
		end
	
		return timeString .. string.format(number >= 60 and "%02d" or "%d", seconds)
	end
	
	function module.formatNumberCommas(n: number)
		local left, num, right = string.match(n, "^([^%d]*%d)(%d*)(.-)$")
		return left .. (num:reverse():gsub("(%d%d%d)", "%1,"):reverse()) .. right
	end
end

module.LIMITS = LIMITS
return module