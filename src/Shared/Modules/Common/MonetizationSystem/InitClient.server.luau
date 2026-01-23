local Gamepass = require(script.Parent.Config.Gamepass)
local Product = require(script.Parent.Config.Product)
local system = require(script.Parent)

local function addProducts(products): ()
	for _, id in pairs(products) do
		if typeof(id) == "number" then
			system:AddProduct(id)
		else
			addProducts(id)
		end
	end
end
local function addGamepasses(gamepasses): ()
	for _, id in pairs(Gamepass) do
		if typeof(id) == "number" then
			system:AddGamepass(id)
		else
			addGamepasses(id)
		end
	end
end

-- Add products and gamepasses
addProducts(Product)
addGamepasses(Gamepass)
-- Initialize the system
task.defer(system.init)