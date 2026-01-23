--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Modules.Utils.FusionUtil)

return function<T>(scope: T & FusionUtil.ScopeFusion, obj: TextBox)
	return function(props: {
		value: Fusion.StateObject<number>,
		updateValue: (value: number) -> () | Fusion.Value<T, number>,
	})
		local lastText = obj.Text
		local updating = false
		
		-- Price Input
		local function getText(value: number): string?
			if obj.Text == "" then return end
			local textVal = tonumber(obj.Text)
			if textVal == nil then return "" end
			if textVal ~= value and not (value == 0 and obj.Text == "") then
				return value == 0 and "" or tostring(value)
			end
			return
		end
		local function onFocusLost()
			local value = scope.peek(props.value)
			if tonumber(lastText) ~= value then
				obj.Text = value == 0 and "" or tostring(value)
			end
		end
		
		onFocusLost()
		scope:Hydrate(obj) {
			Text = scope:Computed(function(use, scope)
				return getText(use(props.value)) or obj.Text
			end),

			[Fusion.OnChange "Text"] = function(text: string): ()
				if updating then return end
				updating = true
				local value: number
				if text == '' then
					value = 0
				else
					value = tonumber(text) or tonumber(lastText) or 0
				end
				local old = scope.peek(props.value)
				if value ~= old then
					if type(props.updateValue) == "function" then
						props.updateValue(value)
					else
						props.updateValue:set(value)
					end
				end
				local newText = getText(scope.peek(props.value))
				if newText then
					obj.Text = newText
				end
				updating = false
			end,
			
			[Fusion.OnEvent 'FocusLost'] = onFocusLost,
		}
	end
end
