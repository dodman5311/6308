local module = {}
--// Services

local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// Instances
local Globals = require(ReplicatedStorage.Shared.Globals)

--// Modules

local util = require(Globals.Vendor.Util)

--// Values

--// Functions

function module.Init(player, ui, frame)
	frame.Gui.Enabled = false
end

function module.Cleanup(player, ui, frame) end

function module.ShowScreen(player, ui, frame)
	frame.Gui.Enabled = true

	local ti = TweenInfo.new(1)

	frame.Frame.BackgroundTransparency = 0
	task.wait(1)

	util.tween(frame.Label, ti, { TextTransparency = 0 }, true)
	task.wait(2)
	util.tween(frame.Label, ti, { TextTransparency = 1 }, true)
	util.tween(frame.Frame, ti, { BackgroundTransparency = 1 }, true)
	frame.Gui.Enabled = false
end

return module
