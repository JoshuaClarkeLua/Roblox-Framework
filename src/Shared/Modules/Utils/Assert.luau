local module = {}

export type Validate = boolean | string | ((...unknown) -> (boolean, string?))
export type AssertParamFn = (value: any, ...Validate) -> AssertParamFn

--VALIDATION------------------------------------------
local function validateClassOrType(type: string, value: any): boolean
	local _type = typeof(value)
	if type == "Instance" then
		return _type == "Instance"
	end
	if _type == 'Instance' then
		return value:IsA(type)
	end
	-- NaN always returns false
	if value ~= value then
		return false
	end
	return _type == type
end

local function getClassOrType(value: any): string
	return typeof(value) == 'Instance' and value.ClassName or typeof(value)
end

local function validateValue(value: any, ...: Validate): (boolean, string, boolean, string?)
	local i = 1
	local _type = select(i, ...)
	local classOrType = getClassOrType(value)
	local acceptsAny = true
	local status, fnFailed, fnErr = false, false, nil
	while _type do
		local __type = type(_type)
		if acceptsAny == true and __type ~= "function" then
			acceptsAny = false
		end
		if __type == "string" and validateClassOrType(_type, value) then
			status = true
		elseif __type == 'function' then
			if fnFailed == false then
				local _success, success, err = pcall(_type, value)
				if _success == false then
					fnFailed, fnErr = true, success
				elseif success ~= true then
					fnFailed, fnErr = true, err
				end
			end
		elseif __type == 'boolean' and value == _type then
			status = true
		end
		i += 1
		_type = select(i, ...)
	end
	return (acceptsAny == true or status == true), classOrType, fnFailed, fnErr
end

function module.isValid(value: any, ...: Validate): (boolean, string?)
	local typeCheckSuccess, typeOrClass, fnFailed, fnErr = validateValue(value, ...)
	if not typeCheckSuccess or fnFailed then
		local _type = typeof(value)
		local valueStr = `'{value}' ({_type}{typeOrClass ~= _type and `[{typeOrClass}]` or ""})` 
		if not typeCheckSuccess then
			local vals = {...}
			local i,v = 1, true
			while v do
				v = vals[i]
				if v == nil then
					break
				end
				local t = type(v)
				if t == "function" then
					table.remove(vals, i)
					continue
				elseif t == "boolean" then
					vals[i] = tostring(v)
				end
				i += 1
			end
			return false, `Expected '{table.concat(vals, "' or '")}', got {valueStr}`
		elseif fnFailed then
			return false, fnErr or `Assertion function failed for value {valueStr}`
		end
	end
	return true
end

function module.is(value: any, ...: Validate): ()
	local success, err = module.isValid(value, ...)
	if not success then
		error(`Invalid value: {err}`, 3)
	end
end

--PARAM------------------------------------------
local function _assertParam(value: any, index: number, ...: Validate)
	local success, err = module.isValid(value, ...)
	local _type = typeof(value)
	if not success then
		error(`Invalid parameter #{index}: {err}`, index)
	end
end

local index = 0
local function assertParam(value: any, ...: Validate): AssertParamFn
	index += 1
	_assertParam(value, index, ...)
	return assertParam
end

function module.isInt(value: any): boolean
	if type(value) ~= 'number' then
		return false
	end
	return value % 1 == 0
end

function module.param(value: any, ...: Validate): AssertParamFn
	index = 0
	return assertParam(value, ...)
end

function module.errorPrefix(prefix: string, isValid: boolean, err: string?): ()
	if isValid == false then
		error(`{prefix}{err}`)
	end
end

return module