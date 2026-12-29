local module = {}
--// Services
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

--// Instances
local client = Players.LocalPlayer.PlayerScripts.Client
local ChanceService = require(ReplicatedStorage.Vendor.ChanceService)
local GiftsService = require(client.Services.GiftsService)
local Globals = require(ReplicatedStorage.Shared.Globals)
local UIService = require(client.Services.UIService)
local camera = workspace.CurrentCamera

local assets = ReplicatedStorage.Assets
local sounds = assets.Sounds

--// Modules
local Signals = require(Globals.Shared.Signals)
local SoulsService = require(Globals.Client.Services.SoulsService)
local UiAnimator = require(Globals.Vendor.UIAnimationService)
local acts = require(Globals.Vendor.Acts)
local util = require(Globals.Vendor.Util)

local ComboValue = Instance.new("IntValue")
local EnemiesValue = Instance.new("IntValue")
local ItemsValue = Instance.new("IntValue")
local TimeValue = Instance.new("IntValue")
local MaxScoreValue = Instance.new("IntValue")

--// Values

local soulsAwarded = 0

--// Functions
local function Format(Int)
	return string.format("%02i", Int)
end

local function tweenColor(frame, color: Color3, timeOv)
	timeOv = timeOv or 1

	local ti = TweenInfo.new(timeOv, Enum.EasingStyle.Quart)

	util.tween(frame.Combo.Amount, ti, { TextColor3 = color })
	util.tween(frame.Enemies.Amount, ti, { TextColor3 = color })
	util.tween(frame.Items.Amount, ti, { TextColor3 = color })
	util.tween(frame.Score.Amount, ti, { TextColor3 = color })
	util.tween(frame.MapName.Completed, ti, { TextColor3 = color })
	util.tween(frame.Skull.Image, ti, { ImageColor3 = color })
end

local function convertToHMS(Seconds)
	local Minutes = (Seconds - Seconds % 60) / 60
	Seconds = Seconds - Minutes * 60
	local Hours = (Minutes - Minutes % 60) / 60
	Minutes = Minutes - Hours * 60
	return Format(Hours) .. ":" .. Format(Minutes) .. ":" .. Format(Seconds)
end

local function AddToMaxScore(number, frame)
	local ti = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	local scoreAmount = frame.Score.Amount
	frame.Score.Size = UDim2.fromScale(0.5, 0.1)
	frame.Score.Rotation = -5

	scoreAmount.Text += number
	util.tween(frame.Score, ti, { Size = UDim2.fromScale(0.422, 0.075), Rotation = 0 }, true)
end

local function awardSouls(frame, value, threshold)
	if value < threshold then
		return
	end
	tweenColor(frame, Color3.fromRGB(200, 255, 245))

	local amount = math.floor((value - threshold) / 100) + 1

	soulsAwarded += amount
	frame.Score.SoulAwarded.Count.Text = "+" .. amount
	frame.Score.SoulAwarded.Visible = true

	util.PlaySound(sounds.SoulDrop, script)
	util.PlaySound(sounds.SoulDropVoices, script)
end

function module.Init(player, ui, frame)
	frame.Gui.Enabled = false

	local SLock = false

	frame.FunBucks.Count.Text = player:GetAttribute("FunBucks")

	ComboValue.Changed:Connect(function(value)
		frame.Combo.Amount.Text = "X" .. value

		if not SLock then
			util.PlaySound(sounds.BorusFire, script)

			SLock = true
			task.wait(0.05)
			SLock = false
		end
	end)

	EnemiesValue.Changed:Connect(function(value)
		frame.Enemies.Amount.Text = value .. "%"

		if not SLock then
			util.PlaySound(sounds.BorusFire, script)

			SLock = true
			task.wait(0.05)
			SLock = false
		end
	end)

	ItemsValue.Changed:Connect(function(value)
		frame.Items.Amount.Text = value .. "%"

		if not SLock then
			util.PlaySound(sounds.BorusFire, script)

			SLock = true
			task.wait(0.05)
			SLock = false
		end
	end)

	TimeValue.Changed:Connect(function(value)
		util.PlaySound(sounds.Click, script)
		frame.MapTime.Text = convertToHMS(value)
	end)

	MaxScoreValue.Changed:Connect(function(value: number)
		util.PlaySound(sounds.Click, script)
		local scoreAmount = frame.Score.Amount
		scoreAmount.Text = value
	end)
end

function module.Cleanup(player, ui, frame) end

function module.ShowLevelEnd(player, ui, frame, levelData)
	ChanceService.luckyFiveStacks = 0

	if SoulsService.Souls == 0 and workspace:GetAttribute("Souls_Tier") >= 1 then
		Signals.AddSoul:Fire(1)
	end

	tweenColor(frame, Color3.fromRGB(255, 0, 0), 0)

	frame.Gui.Enabled = true
	frame.Frame.GroupTransparency = 1
	soulsAwarded = 0

	if not levelData then
		levelData = {
			Name = "NO DATA",
			TimeTaken = 120,
			EnemiesKilled = 100,
			ArenasCompleted = 100,
			MaxCombo = 30,
		}
	end

	if levelData.Name == "The Requiem" then
		frame.Combo.Visible = false
		frame.Enemies.Visible = false
		frame.Items.Visible = false
	else
		frame.Combo.Visible = true
		frame.Enemies.Visible = true
		frame.Items.Visible = true
	end

	frame.MapName.Text = levelData.Name

	TimeValue.Value = 0
	EnemiesValue.Value = 0
	ItemsValue.Value = 0
	ComboValue.Value = 0

	frame.Score.Amount.Text = 0
	frame.Combo.Amount.Text = "X0"
	frame.Enemies.Amount.Text = "0%"
	frame.Items.Amount.Text = "0%"
	frame.MapTime.Text = convertToHMS(0)

	frame.SoulAwarded.Visible = false

	local ti = TweenInfo.new(0.5, Enum.EasingStyle.Linear)
	local ti_0 = TweenInfo.new(0.5, Enum.EasingStyle.Linear)

	UiAnimator.PlayAnimation(frame.Skull, 0.045, true)
	UiAnimator.PlayAnimation(frame.Score.RCoin, 0.1, true)

	util.tween(frame.Frame, ti_0, { GroupTransparency = 0 }, true)

	if levelData.Name == "The Requiem" then
		MaxScoreValue.Value = levelData.MaxCombo

		task.wait(1)

		util.tween(MaxScoreValue, ti, { Value = 0 }, true)
		AddToMaxScore(0, frame)

		task.wait(2)

		frame.Frame.GroupTransparency = 1
		frame.Gui.Enabled = false
		UiAnimator.StopAnimation(frame.Skull)
		UiAnimator.StopAnimation(frame.Score.RCoin)

		return 0
	end

	task.wait(1)

	util.tween(TimeValue, ti, { Value = levelData.TimeTaken }, true)

	task.wait(0.5)

	util.tween(EnemiesValue, ti, { Value = levelData.EnemiesKilled }, true)
	util.PlaySound(sounds.RCoinsSmall, script, 0.05)
	AddToMaxScore(EnemiesValue.Value, frame)

	if GiftsService.CheckGift("That Should Work") and levelData.EnemiesKilled == 100 then
		task.wait(0.25)
		UIService.doUiAction("HUD", "ActivateGift", "That Should Work")
		util.PlaySound(sounds.RCoinsSmall, script, 0.05)
		AddToMaxScore(100, frame)
	end

	task.wait(0.5)

	util.tween(ItemsValue, ti, { Value = levelData.ArenasCompleted }, true)
	util.PlaySound(sounds.RCoinsSmall, script, 0.05)
	AddToMaxScore(ItemsValue.Value, frame)

	task.wait(0.5)

	util.tween(ComboValue, ti, { Value = levelData.MaxCombo }, true)
	util.PlaySound(sounds.RCoins, script)
	tweenColor(frame, Color3.fromRGB(127, 63, 206))
	AddToMaxScore(ComboValue.Value * 10, frame)

	task.wait(1)

	awardSouls(frame, tonumber(frame.Score.Amount.Text), 300)

	if levelData.FunBucks > 0 then
		local ti_14 = TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

		frame.FunBucks.Size = UDim2.fromScale(0.15, 0.15)
		frame.FunBucks.Rotation = -5

		frame.FunBucks.AddedAmount.Text = "+" .. levelData.FunBucks
		frame.FunBucks.AddedAmount.TextTransparency = 0
		frame.FunBucks.AddedAmount.UIStroke.Transparency = 0

		frame.FunBucks.Count.Text = player:GetAttribute("FunBucks")

		util.tween(frame.FunBucks.AddedAmount, TweenInfo.new(2), { TextTransparency = 1 })
		util.tween(frame.FunBucks.AddedAmount.UIStroke, TweenInfo.new(2), { Transparency = 1 })
		util.tween(frame.FunBucks, ti_14, { Size = UDim2.fromScale(0.115, 0.115), Rotation = 0 }, true)
	end

	task.wait(1.5)

	task.delay(0.5, function()
		frame.Frame.GroupTransparency = 1
		frame.Gui.Enabled = false
		UiAnimator.StopAnimation(frame.Skull)
		UiAnimator.StopAnimation(frame.Score.RCoin)
	end)

	return soulsAwarded
end

return module
