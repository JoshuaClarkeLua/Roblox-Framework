local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.Signal)

return {
	purchase_successful = Signal.new() :: Signal.Signal<number, Enum.InfoType>,
	purchase_prompt_started = Signal.new() :: Signal.Signal<>,
	purchase_prompt_finished = Signal.new() :: Signal.Signal<>,
}

--[[
	Merge all monetization stuff under MarketplaceSystem
	including all events and :Fire() calls should be internal.

]]