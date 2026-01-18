local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SHA256 = require(script.Parent.SHA256)
-- Allowed characters: 26 uppercase + 26 lowercase + 10 digits + "_" = 63 characters.
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_"


----------------------------------------------------------------
-- Helpers to convert a binary string into a base-63 string.
----------------------------------------------------------------
local function stringToByteTable(str)
	local bytes = {}
	for i = 1, #str do
		bytes[i] = str:byte(i)
	end
	return bytes
end

-- Returns true if every element in the table is zero.
local function isZero(arr)
	for i = 1, #arr do
		if arr[i] ~= 0 then
			return false
		end
	end
	return true
end

-- Removes any leading zero(s) from the array of “digits.”
local function trimLeadingZeros(arr)
	local i = 1
	while i <= #arr and arr[i] == 0 do
		i = i + 1
	end
	if i > #arr then
		return {}
	end
	local newArr = {}
	for j = i, #arr do
		newArr[#newArr + 1] = arr[j]
	end
	return newArr
end

-- Reverse the elements of a table in place.
local function reverse(tbl)
	local n = #tbl
	for i = 1, math.floor(n / 2) do
		tbl[i], tbl[n - i + 1] = tbl[n - i + 1], tbl[i]
	end
end

-- Given a table “bytes” representing a large number in base 256,
-- perform repeated division by 63 to convert it to a string in our ALPHABET.
local function base63EncodeBytes(bytes)
	local result = {}
	-- make a copy so as not to modify the original table
	local value = {}
	for i = 1, #bytes do
		value[i] = bytes[i]
	end
	-- Repeatedly divide the big number by 63.
	while #value > 0 and not isZero(value) do
		local remainder = 0
		for i = 1, #value do
			local current = remainder * 256 + value[i]
			local digit = math.floor(current / 63)
			remainder = current % 63
			value[i] = digit
		end
		-- remainder is in 0..62; map it into our alphabet (1-indexed)
		table.insert(result, ALPHABET:sub(remainder + 1, remainder + 1))
		value = trimLeadingZeros(value)
	end
	if #result == 0 then
		return ALPHABET:sub(1, 1)
	else
		reverse(result)
		return table.concat(result)
	end
end

----------------------------------------------------------------
-- Main function: generateToken
-- Given any input string, we first compute its SHA-256 (32-byte) hash,
-- then convert that binary hash into a base-63 string.
-- (Because 2^256 < 63^100, the resulting token will always be at most 100 characters.)
----------------------------------------------------------------
local function generateToken(input)
	-- Get the 32-byte binary SHA-256 digest.
	local hashStr = SHA256(input)
	-- Convert the binary string into a table of byte values.
	local bytes = stringToByteTable(hashStr)
	-- Base-63 encode the 256-bit number.
	local token = base63EncodeBytes(bytes)
	return token
end

--[[
----------------------------------------------------------------
-- Example usage:
----------------------------------------------------------------
local testInput = "Hello, world!"
local token = generateToken(testInput)
print("Token for input:", testInput, "is", token)

When you run this code, the same input string (e.g. "Hello, world!") will always produce
the same 43‐character token, and (for all practical purposes) two different input strings
will never yield the same token.
]]

return generateToken