local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Signal = require(ReplicatedStorage.Packages.Signal)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)
local Util = require(ReplicatedStorage.Utils.Util)

local NOTIFICATIONS_SCREEN = ReplicatedStorage.Assets.Interface.NotificationsHud
local ERROR_LABEL = NOTIFICATIONS_SCREEN.Frame.error
local SUCCESS_LABEL = NOTIFICATIONS_SCREEN.Frame.success
ERROR_LABEL.Parent = nil
SUCCESS_LABEL.Parent = nil

local labels = {
	error = ERROR_LABEL,
	success = SUCCESS_LABEL,
}

local function getLabel(msg: string, type: "error" | "success"): TextLabel
	local label = labels[type]
	if not label then
		error(`Invalid notification type '{type}'`)
	end
	label = label:Clone()
	label.Text = msg
	return label
end

return function(scope: FusionUtil.ScopeFusion)
	local player = Players.LocalPlayer
	local gui = player.PlayerGui
	return function(props: {
		Visible: Fusion.UsedAs<boolean>,
		onNotify: Signal.Signal<string, "error" | "success">,
		playSound: (type: "error" | "success") -> (),
	})
		local screen = NOTIFICATIONS_SCREEN:Clone()
		local frame = screen.Frame
		local notifList = {} :: { { msg: string, label: TextLabel } }

		scope:Hydrate(screen) {
			Parent = gui,
			Enabled = props.Visible,
		}

		--[[ local function onNotify(msg: string, type: ("error" | "success")?): ()
			if type == "success" then
				SoundService.SFX.quest_progress:Play()
			else
				SoundService.SFX.error_notif:Play()
			end
			
			local first = notifList[#notifList]
			if first and first.msg == msg then
				first.n += 1
				first.label.Text = `{msg} (x{first.n})`
			else
				-- 1. Remove old notifications if there are already 3
				if #notifList >= 3 then
					local old = table.remove(notifList, 1)
					if old then
						for i, info in ipairs(notifList) do
							info.label.LayoutOrder = i
						end
						old.label:Destroy()
					end
				end
				-- 2. Add new notification
				local label = getLabel(msg, type or "success")
				local info = {
					msg = msg,
					label = label,
					n = 1,
				}
				table.insert(notifList, info)
				local thread
				thread = task.defer(function()
					if Util.isDestroyed(label) then
						return
					end
					local conn = label.Destroying:Connect(function()
						task.cancel(thread)
					end)
					label.LayoutOrder = #notifList + 1
					label.Parent = frame
					task.wait(3)
					conn:Disconnect()
					label:Destroy()
					for i, info in ipairs(notifList) do
						if info.msg == msg then
							table.remove(notifList, i)
							break
						end
					end
				end)
			end
		end ]]
		local function onNotify(msg: string, type: ("error" | "success")?): ()
			if type == "success" then
				props.playSound("success")
			else
				props.playSound("error")
			end
			
			-- 1. Remove old notifications if there are already 3
			if #notifList >= 20 then
				local old = table.remove(notifList, 1)
				if old then
					for i, info in ipairs(notifList) do
						info.label.LayoutOrder = i
					end
					old.label:Destroy()
				end
			end
			-- 2. Add new notification
			local label = getLabel(msg, type or "success")
			local info = {
				msg = msg,
				label = label,
			}
			table.insert(notifList, info)
			local thread
			thread = task.defer(function()
				if Util.isDestroyed(label) then
					return
				end
				local conn = label.Destroying:Connect(function()
					task.cancel(thread)
				end)
				label.LayoutOrder = #notifList + 1
				label.Parent = frame
				task.wait(3)
				conn:Disconnect()
				local i = table.find(notifList, info)
				if i then
					table.remove(notifList, i)
				end
				label:Destroy()
			end)
		end

		props.onNotify:Connect(onNotify)
		return screen
	end
end