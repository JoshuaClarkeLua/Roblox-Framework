local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)

type RequiredFunctions = {
	deriveScope: typeof(Fusion.deriveScope),
	Value: typeof(Fusion.Value),
	Observer: typeof(Fusion.Observer),
}

return function<K, V, S>(
	scope: Fusion.Scope<S & RequiredFunctions>,
	t: Fusion.UsedAs<{ [K]: V }>
): Fusion.StateObject<{ [K]: Fusion.StateObject<V> }>
	local stateTable = scope:Value({})
	local scopes = {}
	local function add(key: K, value: V): ()
		local scope = scope:deriveScope()
		scopes[key] = scope
		local _stateTable = Fusion.peek(stateTable)
		_stateTable[key] = scope:Value(value)
		stateTable:set(_stateTable)
	end
	local function remove(key: K): ()
		local _stateTable = Fusion.peek(stateTable)
		if _stateTable[key] then
			_stateTable[key] = nil
			stateTable:set(_stateTable)
		end
		if scopes[key] then
			scopes[key]:Destroy()
			scopes[key] = nil
		end
	end
	local function update(key: K, value: V): ()
		local _stateTable = Fusion.peek(stateTable)
		if _stateTable[key] then
			_stateTable[key]:set(value)
		else
			add(key, value)
		end
	end
	scope:Observer(t):onBind(function(use, scope)
		for key in pairs(Fusion.peek(stateTable)) do
			if not Fusion.peek(t)[key] then
				remove(key)
			end
		end
		for key, value in pairs(Fusion.peek(t)) do
			update(key, value)
		end
	end)
	return stateTable
end
