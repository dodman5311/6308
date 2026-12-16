local module = {}
--// Services
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")

--// Instances
local AirController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.AirController)
local ChanceService = require(ReplicatedStorage.Vendor.ChanceService)
local Globals = require(ReplicatedStorage.Shared.Globals)
local Kiosk = require(script.Parent.Kiosk)
local MapIcons = require(ReplicatedStorage.Vendor.MapIcons)
local Scales = require(ReplicatedStorage.Vendor.Scales)
local UIAnimationService = require(ReplicatedStorage.Vendor.UIAnimationService)
local Util = require(ReplicatedStorage.Vendor.Util)
local ViewmodelService = require(ReplicatedStorage.Vendor.ViewmodelService)

local assets = ReplicatedStorage.Assets
local sounds = assets.Sounds
local travelingUi = assets.Gui.Traveling:Clone()

local mapCamera = Instance.new("Camera")
local weaponCamera = Instance.new("Camera")

--// Modules
local MouseOver = require(Globals.Vendor.MouseOverModule)
local Signals = require(Globals.Shared.Signals)
local SoulsService = require(Globals.Client.Services.SoulsService)
local acts = require(Globals.Vendor.Acts)
local cardService = require(Globals.Client.Services.CardService)
local characterController = require(Globals.Client.Controllers.CharacterController)
local codexService = require(Globals.Client.Services.CodexService)
local gameSettings = require(Globals.Shared.GameSettings)
local giftService = require(Globals.Client.Services.GiftsService)
local gifts = require(Globals.Shared.Gifts)
local net = require(Globals.Packages.Net)
local util = require(Globals.Vendor.Util)
local weapons = require(Globals.Client.Controllers.WeaponController)

--// Values
local mapInFocus = false
local currentMenu = "Map"
local currentCatagory = "Weapons"

local zoomDirection = 0
local zoomAmount = 0
local mouse2Down = false
local mouse1Down = false

local padDeltaLeft = Vector2.zero
local padDeltaRight = Vector2.zero

local lastMouseUp = os.clock()

local getEnemiesFunction = net:RemoteFunction("GetEnemies")

local runInfoBox
local menuLabels = {
	Arsenal = 0.125,
	Map = 0.07,
	Settings = 0.13,
	Codex = 0.1,
}

--// Functions

local weaponIcons = {
	Shotgun = "rbxassetid://18298958678",
	Pistol = "rbxassetid://18298957212",
	Melee = "rbxassetid://18298955289",
	AR = "rbxassetid://18298954616",
}

local activeMapIcons = {}

local function Lerp(num, goal, i)
	return num + (goal - num) * i
end

local function mapf(n, start, stop, newStart, newStop, withinBounds)
	local value = ((n - start) / (stop - start)) * (newStop - newStart) + newStart

	-- Returning basic value.
	if not withinBounds then
		return value
	end

	-- Returns Values constrained to exact Range.
	if newStart < newStop then
		return math.max(math.min(value, newStop), newStart)
	else
		return math.max(math.min(value, newStart), newStop)
	end
end

local function setDownSelection(frame, downSelectionButton)
	for _, v in ipairs(frame.Main.Buttons:GetChildren()) do
		v.NextSelectionDown = downSelectionButton
	end
end

local function showAttention(frame)
	frame.Codex_Lbl.Attention.Visible = false

	for _, v in ipairs(frame.Codex_Menu:GetDescendants()) do
		if v.Name == "Attention" then
			v.Visible = false
		end
	end

	for index, entry in pairs(codexService.CodexEntries) do
		if entry.Viewed then
			continue
		end

		if currentMenu ~= "Codex" then
			frame.Codex_Lbl.Attention.Visible = true
		end

		frame[entry.Category .. "_Lbl"].Attention.Visible = true

		for _, v in ipairs(frame.Codex_Menu.CodexList:GetChildren()) do
			if v.Name == index then
				v.Attention.Visible = true
			end
		end
	end
end

local function openCodexEntry(entry, entryIndex, frame)
	if not entry then
		return
	end

	frame.EntryText.Text = entry.Entry
	frame.EntryName.Text = entryIndex

	codexService.CodexEntries[entryIndex].Viewed = true

	showAttention(frame)
end

local function loadCodexCatagory(frame, catagory, setColor)
	for _, v in ipairs(frame.CodexList:GetChildren()) do
		if not v:IsA("ImageButton") then
			continue
		end

		v:Destroy()
	end

	frame.EntryText.Text = ""
	frame.EntryName.Text = ""

	if setColor then
		for _, button in ipairs(frame.Codex_Menu.Buttons:GetChildren()) do
			if button.Name == catagory then
				frame[button.Name .. "_Lbl"].ImageColor3 = Color3.fromRGB(255, 75, 75)
			else
				frame[button.Name .. "_Lbl"].ImageColor3 = Color3.fromRGB(255, 255, 255)
			end
		end
	end

	for entryName, entry in pairs(codexService.CodexEntries) do
		if entry.Category ~= catagory then
			continue
		end

		local newButton: ImageButton = frame.CodexEntry:Clone()
		newButton.Parent = frame.CodexList
		newButton.Visible = true
		newButton.EntryTitle.Text = entryName
		newButton.Name = entryName

		newButton.MouseButton1Click:Connect(function()
			openCodexEntry(entry, entryName, frame)
		end)

		local enter, leave = MouseOver.MouseEnterLeaveEvent(newButton)
		enter:Connect(function()
			local ti = TweenInfo.new(0.15, Enum.EasingStyle.Quart)

			util.tween(
				newButton,
				ti,
				{ ImageColor3 = Color3.fromRGB(135, 255, 230), Size = UDim2.fromScale(0.875, 0.125) }
			)
		end)

		leave:Connect(function()
			local ti = TweenInfo.new(0.15, Enum.EasingStyle.Quart)

			util.tween(
				newButton,
				ti,
				{ ImageColor3 = Color3.fromRGB(255, 255, 255), Size = UDim2.fromScale(0.85, 0.1) }
			)
		end)
	end

	showAttention(frame)
end

local function catagoryButtonLeft(button, player, ui, frame)
	if currentCatagory == button.Name then
		return
	end

	local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

	util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(255, 255, 255) })
end

local function catagoryButtonAction(button, player, ui, frame)
	loadCodexCatagory(frame, button.Name)

	local lastCatagory = currentCatagory
	currentCatagory = button.Name

	if not lastCatagory or lastCatagory == currentCatagory then
		return
	end

	catagoryButtonLeft(frame.Codex_Menu.Buttons:FindFirstChild(lastCatagory), player, ui, frame)
end

local function catagoryButtonEntered(button, player, ui, frame)
	local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

	util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(255, 75, 75) })
end

local function setBoolToValue(buttonFrame, value)
	local ti = TweenInfo.new(0.15, Enum.EasingStyle.Quart)

	local endPos = value and UDim2.fromScale(0.11, 0) or UDim2.fromScale(0, 0)
	local endColor = value and Color3.fromRGB(160, 255, 175) or Color3.fromRGB(170, 70, 70)

	util.tween(buttonFrame.Switch, ti, { Position = endPos })
	util.tween(buttonFrame.ValueColor, ti, { ImageColor3 = endColor })

	buttonFrame.Value.Text = tostring(value)
end

local function setSliderToValue(barFrame, input, maxValue, correctionOverride)
	local alphaValue = 0

	if typeof(input) == "number" then
		alphaValue = math.round(input * 100) / 100
	else
		local mousePosition = Vector2.new(input.Position.X, input.Position.Y)
		local xPosition = (mousePosition.X - barFrame.AbsolutePosition.X) / barFrame.AbsoluteSize.X
		alphaValue = math.round(xPosition * 100) / 100
	end

	if not correctionOverride then
		if alphaValue >= 0.98 then
			alphaValue = 1
		elseif alphaValue <= 0.02 then
			alphaValue = 0
		end
	else
		alphaValue = math.clamp(alphaValue, 0, 1)
	end

	--local value = alphaValue * maxValue

	local value = Lerp(maxValue.Min, maxValue.Max, alphaValue)

	barFrame.Parent.Value.Text = math.round(value)
	barFrame.Bar.Size = UDim2.fromScale(alphaValue, 1)

	return value
end

local function showMenuDisplayLabel(frame, menuName: string, color: Color3)
	local image = frame.MenuDisplayImage
	local label = image.MenuNameLabel

	label.Text = menuName

	local ti = TweenInfo.new(0.1)
	util.tween(
		image,
		ti,
		{ Size = UDim2.fromScale(menuLabels[menuName], 1), Position = UDim2.fromScale(0, 0), ImageColor3 = color }
	)
end
local function hideMenuDisplayLabel(frame)
	local image = frame.MenuDisplayImage

	local ti = TweenInfo.new(0.2)
	util.tween(image, ti, { Position = UDim2.fromScale(0, -1), ImageColor3 = Color3.fromRGB(255, 255, 255) })
end

local sortOrder = {
	"Time",
	"Rank",
	"Category",
}
local rankOrder = {
	Special = 0,
	Superior = 1,
	Inferior = 2,
}
local catagoryOrder = {
	Arsenal = 0,
	Tactical = 1,
	Soul = 2,
	Luck = 3,
}

local currentSortIndex = 1

local function applyPerkSorting(frame)
	local sortingStyle = sortOrder[currentSortIndex]

	for _, button in (frame.PerkList:GetChildren()) do
		if not button:IsA("ImageButton") then
			continue
		end

		if sortingStyle == "Time" then
			button.LayoutOrder = button:GetAttribute("Index")
		elseif sortingStyle == "Rank" then
			local rank = button:GetAttribute("Rank")
			button.LayoutOrder = rankOrder[rank]
		elseif sortingStyle == "Category" then
			local catagory = button:GetAttribute("Category")
			button.LayoutOrder = catagoryOrder[catagory]
		end
	end
end

local buttonFunctions = {
	Map = {
		Action = function(button, player, ui, frame)
			module.openMap(player, ui, frame)
		end,

		Entered = function(button, player, ui, frame)
			showMenuDisplayLabel(frame.MenuNameDisplay, "Map", Color3.fromRGB(135, 255, 135))
			local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

			util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(135, 255, 135) })
		end,

		Left = function(button, player, ui, frame)
			hideMenuDisplayLabel(frame.MenuNameDisplay)
			local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

			util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(255, 255, 255) })
		end,
	},

	Arsenal = {
		Action = function(button, player, ui, frame)
			module.openArsenal(player, ui, frame)
		end,

		Entered = function(button, player, ui, frame)
			showMenuDisplayLabel(frame.MenuNameDisplay, "Arsenal", Color3.fromRGB(255, 135, 135))
			local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

			util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(255, 135, 135) })
		end,

		Left = function(button, player, ui, frame)
			hideMenuDisplayLabel(frame.MenuNameDisplay)
			local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

			util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(255, 255, 255) })
		end,
	},

	Settings = {
		Action = function(button, player, ui, frame)
			module.openSettings(player, ui, frame)
		end,

		Entered = function(button, player, ui, frame)
			showMenuDisplayLabel(frame.MenuNameDisplay, "Settings", Color3.fromRGB(135, 153, 255))
			local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

			util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(135, 153, 255) })
		end,

		Left = function(button, player, ui, frame)
			hideMenuDisplayLabel(frame.MenuNameDisplay)
			local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

			util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(255, 255, 255) })
		end,
	},

	Codex = {
		Action = function(button, player, ui, frame)
			module.openCodex(player, ui, frame)
		end,

		Entered = function(button, player, ui, frame)
			showMenuDisplayLabel(frame.MenuNameDisplay, "Codex", Color3.fromRGB(135, 255, 230))
			local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

			util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(135, 255, 230) })
		end,

		Left = function(button, player, ui, frame)
			hideMenuDisplayLabel(frame.MenuNameDisplay)
			local ti = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

			util.tween(frame[button.Name .. "_Lbl"], ti, { ImageColor3 = Color3.fromRGB(255, 255, 255) })
		end,
	},

	SortOrder = {
		Action = function(button, player, ui, frame)
			currentSortIndex += 1
			if currentSortIndex > #sortOrder then
				currentSortIndex = 1
			end

			applyPerkSorting(frame)

			button.Text = "SORT BY : " .. sortOrder[currentSortIndex]
		end,

		Entered = function(button, player, ui, frame)
			local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quart)

			util.tween(button, ti, { TextColor3 = Color3.fromRGB(0, 255, 225) })
		end,

		Left = function(button, player, ui, frame)
			local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quart)

			util.tween(button, ti, { TextColor3 = Color3.fromRGB(185, 240, 255) })
		end,
	},

	PerksPage = {
		Action = function(button, player, ui, frame)
			frame.Perks_Page.Visible = true
			frame.Combat_Page.Visible = false
			Signals.DoUiAction:Fire("Requiem", "HideRequiemShop")
		end,

		Entered = function(button, player, ui, frame)
			local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quart)

			util.tween(
				frame[button.Name .. "_Lbl"],
				ti,
				{ ImageColor3 = Color3.fromRGB(0, 255, 225), Size = UDim2.fromScale(1.01, 1.01) }
			)
		end,

		Left = function(button, player, ui, frame)
			local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quart)

			util.tween(
				frame[button.Name .. "_Lbl"],
				ti,
				{ ImageColor3 = Color3.fromRGB(170, 255, 225), Size = UDim2.fromScale(1, 1) }
			)
		end,
	},

	CombatPage = {
		Action = function(button, player, ui, frame)
			frame.Perks_Page.Visible = false
			frame.Combat_Page.Visible = true
			Signals.DoUiAction:Fire("Requiem", "HideRequiemShop")
		end,

		Entered = function(button, player, ui, frame)
			local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quart)

			util.tween(
				frame[button.Name .. "_Lbl"],
				ti,
				{ ImageColor3 = Color3.fromRGB(255, 115, 0), Size = UDim2.fromScale(1.01, 1.01) }
			)
		end,

		Left = function(button, player, ui, frame)
			local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quart)

			util.tween(
				frame[button.Name .. "_Lbl"],
				ti,
				{ ImageColor3 = Color3.fromRGB(255, 170, 145), Size = UDim2.fromScale(1, 1) }
			)
		end,
	},

	RequiemPage = {
		Action = function(button, player, ui, frame)
			frame.Perks_Page.Visible = false
			frame.Combat_Page.Visible = false
			Signals.DoUiAction:Fire("Requiem", "ShowRequiemShop", "InMenu")
		end,

		Entered = function(button, player, ui, frame)
			local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quart)

			util.tween(
				frame[button.Name .. "_Lbl"],
				ti,
				{ ImageColor3 = Color3.fromRGB(175, 0, 255), Size = UDim2.fromScale(1.01, 1.01) }
			)
		end,

		Left = function(button, player, ui, frame)
			local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quart)

			util.tween(
				frame[button.Name .. "_Lbl"],
				ti,
				{ ImageColor3 = Color3.fromRGB(225, 170, 255), Size = UDim2.fromScale(1, 1) }
			)
		end,
	},

	Areas = {
		Action = catagoryButtonAction,

		Entered = catagoryButtonEntered,

		Left = catagoryButtonLeft,
	},

	Bosses = {
		Action = catagoryButtonAction,

		Entered = catagoryButtonEntered,

		Left = catagoryButtonLeft,
	},

	Enemies = {
		Action = catagoryButtonAction,

		Entered = catagoryButtonEntered,

		Left = catagoryButtonLeft,
	},

	Misc = {
		Action = catagoryButtonAction,

		Entered = catagoryButtonEntered,

		Left = catagoryButtonLeft,
	},

	Weapons = {
		Action = catagoryButtonAction,

		Entered = catagoryButtonEntered,

		Left = catagoryButtonLeft,
	},
}

function module.Init(player: Player, ui, frame)
	frame.Gui.Enabled = false
	travelingUi.Parent = frame.Gui.Parent

	if player:GetAttribute("furthestLevel") > 1 then
		ui.HUD.OpenMenuPrompt_T.Visible = false
	end

	for _, button in ipairs(frame.Gui:GetDescendants()) do
		if not button:IsA("TextButton") then
			continue
		end

		local enter, leave = MouseOver.MouseEnterLeaveEvent(button)
		local buttonFunction = buttonFunctions[button.Name]
		if not buttonFunction then
			continue
		end

		button.MouseButton1Click:Connect(function()
			buttonFunction.Action(button, player, ui, frame)
		end)

		enter:Connect(function()
			buttonFunction.Entered(button, player, ui, frame)
		end)

		leave:Connect(function()
			buttonFunction.Left(button, player, ui, frame)
		end)
	end

	frame.Restart.MouseButton1Click:Connect(function()
		if frame.ConfirmRestartFrame.Visible or frame.ConfirmReturnFrame.Visible then
			return
		end

		frame.ConfirmRestartFrame.Visible = true
	end)

	frame.Return.MouseButton1Click:Connect(function()
		if frame.ConfirmReturnFrame.Visible or frame.ConfirmRestartFrame.Visible then
			return
		end

		frame.ConfirmReturnFrame.Visible = true
	end)

	frame.ConfirmRestart.MouseButton1Click:Connect(function()
		frame.ConfirmRestartFrame.Visible = false
		module.Close(player, ui, frame)

		SoulsService.RemoveSoul(SoulsService.Souls)
		net:RemoteEvent("Restart"):FireServer()
	end)

	frame.CancelRestart.MouseButton1Click:Connect(function()
		frame.ConfirmRestartFrame.Visible = false
	end)

	frame.ConfirmReturn.MouseButton1Click:Connect(function()
		local loadingScreen = ReplicatedStorage.LoadingScreen:Clone()
		loadingScreen.Parent = player.PlayerGui

		loadingScreen.Background.BackgroundTransparency = 1
		util.tween(loadingScreen.Background, TweenInfo.new(0.5), { BackgroundTransparency = 0 })

		loadingScreen.Enabled = true

		TeleportService:SetTeleportGui(ReplicatedStorage.LoadingScreen)
		TeleportService:Teleport(16281075967, player)
	end)

	frame.CancelReturn.MouseButton1Click:Connect(function()
		frame.ConfirmReturnFrame.Visible = false
	end)

	local focusButton: TextButton = frame.FocusMap

	focusButton.MouseButton1Click:Connect(function()
		GuiService.SelectedObject = nil
		mapInFocus = true
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
		if UserInputService.GamepadEnabled and frame.Gui.Enabled then
			if input.KeyCode == Enum.KeyCode.ButtonL1 then
				local label: GuiButton = frame.Main.Buttons[currentMenu]
				local nextButton = label.NextSelectionLeft

				GuiService.SelectedObject = nextButton
				buttonFunctions[nextButton.Name].Action(nextButton, player, ui, frame)
			end

			if input.KeyCode == Enum.KeyCode.ButtonR1 then
				local label: GuiButton = frame.Main.Buttons[currentMenu]
				local nextButton = label.NextSelectionRight

				GuiService.SelectedObject = nextButton
				buttonFunctions[nextButton.Name].Action(nextButton, player, ui, frame)
			end
		end
	end)
end

UserInputService.InputChanged:Connect(function(input, gameProcessedEvent)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		zoomAmount -= input.Position.Z
	end

	if mapInFocus and input.KeyCode == Enum.KeyCode.Thumbstick1 then
		if input.Position.Magnitude > 0.25 then
			padDeltaLeft = (input.Position * Vector3.new(1, -1)) * 2
		else
			padDeltaLeft = Vector2.zero
		end
	end

	if mapInFocus and input.KeyCode == Enum.KeyCode.Thumbstick2 then
		if input.Position.Magnitude > 0.25 then
			padDeltaRight = input.Position
		else
			padDeltaRight = Vector2.zero
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
	if input.KeyCode == Enum.KeyCode.ButtonA and mapInFocus then
		mapInFocus = false
		GuiService:Select(Players.LocalPlayer.PlayerGui)
	end

	if input.KeyCode == Enum.KeyCode.ButtonL2 then
		zoomDirection = 1
	end

	if input.KeyCode == Enum.KeyCode.ButtonR2 then
		zoomDirection = -1
	end

	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		mouse2Down = true
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouse1Down = true
	end

	if input.UserInputType == Enum.UserInputType.Touch then
		if os.clock() - lastMouseUp <= 0.1 then
			mouse2Down = true
			mouse1Down = false
		else
			mouse1Down = true
		end
	end
end)

local lastTouchScale

UserInputService.TouchPinch:Connect(function(pos, scale, velocity, state)
	if state == Enum.UserInputState.Change or state == Enum.UserInputState.End then
		local difference = scale - lastTouchScale
		zoomAmount -= (difference * 10)

		mouse1Down = false
	end

	lastTouchScale = scale
end)

UserInputService.InputEnded:Connect(function(input, gameProcessedEvent)
	if input.KeyCode == Enum.KeyCode.ButtonL2 then
		zoomDirection = 0
	end

	if input.KeyCode == Enum.KeyCode.ButtonR2 then
		zoomDirection = 0
	end

	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		mouse2Down = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		mouse1Down = false
		lastMouseUp = os.clock()
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end

	if input.UserInputType == Enum.UserInputType.Touch then
		mouse2Down = false
	end
end)

local cameraPosition = CFrame.new()
local function processCamera(frame)
	local map = frame.MapViewport:FindFirstChild("Map")
	if not map then
		return
	end

	local mapCenter = map:GetBoundingBox()
	cameraPosition = mapCenter

	local character = Players.LocalPlayer.Character
	if character then
		cameraPosition = character:GetPivot().Position
	end

	mapCamera.Parent = frame.Gui
	mapCamera.CameraType = Enum.CameraType.Scriptable
	mapCamera.FieldOfView = 50

	zoomAmount = 15

	local zoomSensitivity = 3
	local moveSensitivity = 1
	local turnSensitivity = 1

	local cameraOffset = CFrame.new()
	local camAngleX = 45
	local camAngleY = 45

	local lerpedZoom = 0
	local lerpedOffset = CFrame.new()
	local lerpedAngle = Vector2.new()

	RunService:BindToRenderStep("ProcessMapCamera", Enum.RenderPriority.Camera.Value, function(delta)
		if mapInFocus then
			zoomAmount += (zoomDirection * delta) * zoomSensitivity
		end

		if mouse2Down or mouse1Down then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
			local delta = UserInputService:GetMouseDelta()

			if mouse1Down then
				cameraOffset *= CFrame.new(delta.X * moveSensitivity, -delta.Y * moveSensitivity, 0)
			end

			if mouse2Down then
				camAngleX += delta.X * turnSensitivity
				camAngleY += delta.Y * turnSensitivity
			end
		end

		if UserInputService.GamepadEnabled then
			cameraOffset *= CFrame.new(padDeltaLeft.X * moveSensitivity, -padDeltaLeft.Y * moveSensitivity, 0)
			camAngleX += padDeltaRight.X * turnSensitivity
			camAngleY += padDeltaRight.Y * turnSensitivity
		end

		lerpedOffset = lerpedOffset:Lerp(cameraOffset, 0.1)
		lerpedAngle = lerpedAngle:Lerp(Vector2.new(camAngleX, camAngleY), 0.25)

		mapCamera.CFrame = CFrame.new(cameraPosition)
			* CFrame.Angles(0, math.rad(-lerpedAngle.X), 0)
			* CFrame.Angles(math.rad(-lerpedAngle.Y), 0, 0)
			* lerpedOffset

		lerpedZoom = Lerp(lerpedZoom, zoomAmount, 0.1)
		mapCamera.CFrame *= CFrame.new(0, 0, (lerpedZoom * 10) * zoomSensitivity)
	end)
end

local scrollingImages = {
	"rbxassetid://99247837182149",
	"rbxassetid://117857629893773",
}

local function showTraveling(travelSeconds: number): boolean
	local scene = travelingUi.Group.Scene
	if UIAnimationService.CheckPlaying(scene.WalkingAnimation) then
		return false
	end

	UIAnimationService.PlayAnimation(scene.WalkingAnimation, 0.025, true)

	local ti = TweenInfo.new(1)
	local scrollingTi = TweenInfo.new(25, Enum.EasingStyle.Linear)

	travelingUi.Group.GroupTransparency = 1
	scene.ScrollingBackground.Position = UDim2.fromScale(0, 0.5)
	travelingUi.Enabled = true

	Util.tween(travelingUi.Group, ti, { GroupTransparency = 0 })
	scene.ScrollingBackground.Image = scrollingImages[workspace:GetAttribute("Stage")]
	local scrollingTween = Util.tween(scene.ScrollingBackground, scrollingTi, { Position = UDim2.fromScale(-4, 0.5) })

	task.delay(travelSeconds, function()
		Util.tween(travelingUi.Group, ti, { GroupTransparency = 1 }, true)

		travelingUi.Enabled = false

		scrollingTween:Destroy()
		UIAnimationService.StopAnimation(scene.WalkingAnimation)
	end)

	return true
end

local function hideAllMenus(frame)
	for _, mapIcon in ipairs(activeMapIcons) do
		mapIcon:Destroy()
	end

	mapInFocus = false
	RunService:UnbindFromRenderStep("ProcessMapCamera")
	RunService:UnbindFromRenderStep("RotateWeapon")
	RunService:UnbindFromRenderStep("ResizeScrollBar")
	Signals.DoUiAction:Fire("Requiem", "HideRequiemShop")

	local ti = TweenInfo.new(0.1, Enum.EasingStyle.Linear)

	util.tween(frame.Map_Menu, ti, { GroupTransparency = 1 }, false, function()
		frame.Map_Menu.Visible = false
	end, Enum.PlaybackState.Completed)
	util.tween(frame.Codex_Menu, ti, { GroupTransparency = 1 }, false, function()
		frame.Codex_Menu.Visible = false
	end, Enum.PlaybackState.Completed)
	util.tween(frame.Arsenal_Menu, ti, { GroupTransparency = 1 }, false, function()
		frame.Arsenal_Menu.Visible = false
	end, Enum.PlaybackState.Completed)
	util.tween(frame.Settings_Menu, ti, { GroupTransparency = 1 }, false, function()
		frame.Settings_Menu.Visible = false
	end, Enum.PlaybackState.Completed)

	showAttention(frame)
end

local mapIconIds = {
	Altar = "139969827236299",
	Exit = "16872427753",
	Kiosk = "16874460885",
	Start = "77987180697847",
	GunPoint = "125410874774878",
	Player = "125265901862813",
	Arena = "",
	Elite = "120818331765177",
	VendingMachine = "",
	AR = "",
	Pistol = "",
	Shotgun = "",
	Melee = "",
}

local function formatAssetId(idNumber)
	return "rbxassetid://" .. idNumber
end

local function createTeleportIcon(frame, adornee: Model, icon): MapIcons.MapIcon
	local newIcon = MapIcons.new(frame.Map_Menu, formatAssetId(icon), adornee)
	newIcon.InteractTime = 0

	newIcon.InteractCompleted:Connect(function()
		if workspace:GetAttribute("EnemiesInCombat") > 0 or workspace:GetAttribute("IsInReq") then
			if workspace:GetAttribute("IsInReq") then
				frame.DeniedFastTravel.Text = "Cannot fast travel while in Requiem"
			else
				frame.DeniedFastTravel.Text = "Cannot fast travel while in combat"
			end

			util.tween(frame.DeniedFastTravel.UIStroke, TweenInfo.new(0), { Transparency = 0 })
			util.tween(frame.DeniedFastTravel, TweenInfo.new(0), { TextTransparency = 0 }, false, function()
				util.tween(frame.DeniedFastTravel, TweenInfo.new(2), { TextTransparency = 1 })
				util.tween(frame.DeniedFastTravel.UIStroke, TweenInfo.new(2), { Transparency = 1 })
			end)

			return
		end

		local travelTime = 4

		if not showTraveling(travelTime) then
			return
		end

		task.wait(1)

		local teleportPart = adornee:FindFirstChild("Notice")
		if string.match(adornee.Name, "Start") then
			teleportPart = workspace:WaitForChild("SpawnLocation")
		end
		Players.LocalPlayer.Character:PivotTo(teleportPart:GetPivot())

		Players.LocalPlayer.Character.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
		AirController.change()

		task.wait(travelTime - 1)

		module.Close(Players.LocalPlayer, nil, frame)
	end)

	newIcon.PromptMessage = "FAST TRAVEL"

	return newIcon
end

local function createDisplayIcon(frame, adornee: Model, icon: string, promptMessage: string?): MapIcons.MapIcon
	local newIcon = MapIcons.new(frame.Gui, formatAssetId(icon), adornee)
	newIcon.PromptMessage = promptMessage or ""
	newIcon.FrameImage = ""

	return newIcon
end

local function loadMapIcons(frame, map)
	for _, model: Model in ipairs(map:GetChildren()) do
		if not model:IsA("Model") then
			continue
		end

		if model.Name == "Exit" and model:GetAttribute("Discovered") then
			table.insert(activeMapIcons, createTeleportIcon(frame, model, mapIconIds.Exit))
		elseif model.Name == "Altar" and model:GetAttribute("Discovered") then
			table.insert(activeMapIcons, createTeleportIcon(frame, model, mapIconIds.Altar))
		elseif model.Name == "Start_" .. workspace:GetAttribute("Stage") then
			table.insert(activeMapIcons, createTeleportIcon(frame, model, mapIconIds.Start))
		elseif model.Name == "Kiosk" and model:GetAttribute("Discovered") then
			table.insert(activeMapIcons, createTeleportIcon(frame, model, mapIconIds.Kiosk))
		elseif model.Name == "GunPoint" then
			table.insert(activeMapIcons, createTeleportIcon(frame, model, mapIconIds.GunPoint))
		end
	end
end

local function displayEnemy(enemyDisplayLabel, displayIcon, enemyObject)
	for _, v in ipairs(enemyDisplayLabel.WorldModel:GetChildren()) do
		v:Destroy()
	end

	enemyDisplayLabel.Parent = displayIcon.Instance
	enemyDisplayLabel.Visible = true

	local newEnemyModel = enemyObject:Clone()
	newEnemyModel.Parent = enemyDisplayLabel.WorldModel
	newEnemyModel.PrimaryPart.Anchored = true

	enemyDisplayLabel.EnemyName.Text = enemyObject.Name

	enemyDisplayLabel.CurrentCamera.CFrame =
		CFrame.lookAt((newEnemyModel:GetPivot() * CFrame.new(0, 0, -100)).Position, newEnemyModel:GetPivot().Position)

	newEnemyModel.Humanoid.Animator:LoadAnimation(newEnemyModel.Animations.Idle):Play(0)
end

local enemyDisplayScale = Scales.new("EnemyMapDisplay")

local function loadMap(player, frame)
	local viewport = frame.MapViewport

	if viewport:FindFirstChild("Map") then
		viewport.Map:Destroy()
	end

	local enemyDisplayLabel = assets.Gui.EnemyDisplayLabel:Clone()
	local enemyDisplayCamera = Instance.new("Camera")
	enemyDisplayCamera.Parent = enemyDisplayLabel
	enemyDisplayLabel.CurrentCamera = enemyDisplayCamera
	enemyDisplayCamera.FieldOfView = 4
	enemyDisplayLabel.Visible = false

	local map = ReplicatedStorage:FindFirstChild("Map"):Clone()
	map:PivotTo(CFrame.new())

	for _, v in ipairs(map:GetDescendants()) do
		if v:IsA("Texture") then
			v:Destroy()
		end
		if v:IsA("Decal") then
			v:Destroy()
		end

		if v:IsA("UnionOperation") then
			v.UsePartColor = true
		end

		if v:IsA("MeshPart") then
			v.TextureID = ""
		end

		if v:IsA("SurfaceAppearance") then
			v:Destroy()
		end

		if string.match(v.Name, "Arena_") then
			v.Name = "Arena"
		end

		if v:IsA("BasePart") then
			v.Material = Enum.Material.ForceField

			if v:FindFirstAncestor("Start_" .. workspace:GetAttribute("Stage")) then
				v.Color = Color3.fromRGB(50, 255, 0)
			elseif v:FindFirstAncestor("Altar") then
				v.Color = Color3.fromRGB(255, 255, 255)
				v.Size *= 3
				v.Material = Enum.Material.Neon
			elseif v:FindFirstAncestor("Exit") then
				v.Color = Color3.fromRGB(255, 0, 0)
			elseif v:FindFirstAncestor("Kiosk") then
				v.Color = Color3.fromRGB(0, 255, 175)
			elseif v:FindFirstAncestor("Arena") then
				local getArenaStatus = v:FindFirstAncestor("Arena"):GetAttribute("Status")

				if getArenaStatus == "Completed" then
					v.Color = Color3.fromRGB(150, 150, 150)
				elseif getArenaStatus == "Failed" then
					v.Color = Color3.fromRGB(255, 0, 0)
				else
					v.Color = Color3.fromRGB(255, 0, 255)
				end
			elseif v:FindFirstAncestor("GunPoint") then
				v.Material = Enum.Material.Neon
				v.Color = Color3.new(1)
			else
				v.Color = Color3.fromRGB(255, 200, 0)
			end
		end

		if v:IsA("ParticleEmitter") then
			v:Destroy()
		end
	end

	local cframes = getEnemiesFunction:InvokeServer()
	for _, enemy in pairs(cframes) do
		local newPart = Instance.new("Part")
		newPart.Color = Color3.new(1)
		newPart.Anchored = true
		newPart.Material = Enum.Material.Neon
		newPart.CFrame = enemy.CFrame
		newPart.Size = Vector3.new(2, 4, 2)
		newPart.Name = "Enemy"
		newPart.Parent = map

		local enemyObject = ReplicatedStorage.Enemies:FindFirstChild(enemy.Name, true)

		if enemyObject:GetAttribute("SpawnChance") and enemyObject:GetAttribute("SpawnChance") <= 40 then
			local displayIcon = createDisplayIcon(frame, newPart, mapIconIds.Elite, enemy.Name)
			enemyDisplayLabel.Parent = displayIcon.Instance
			displayIcon.PromptMessage = ""

			displayIcon.MouseEntered:Connect(function()
				enemyDisplayScale:Add()
				enemyDisplayLabel.DangerDisplay.Visible = true
				displayEnemy(enemyDisplayLabel, displayIcon, enemyObject)
			end)

			displayIcon.MouseLeft:Connect(function()
				enemyDisplayScale:Remove()

				if not enemyDisplayScale:Check() then
					enemyDisplayLabel.Visible = false
				end
			end)

			table.insert(activeMapIcons, displayIcon)
		end
	end

	for _, weapon in ipairs(CollectionService:GetTagged("Weapon")) do
		local newPart = Instance.new("Part")
		newPart.Color = Color3.new(1, 0.921568, 0.341176)
		newPart.Anchored = true
		newPart.Material = Enum.Material.Neon
		newPart.CFrame = weapon:GetPivot()
		newPart.Size = Vector3.one * 3
		newPart.Name = "Weapon"
		newPart.Parent = map
	end

	for _, machine in ipairs(CollectionService:GetTagged("VendingMachine")) do
		local newPart = ReplicatedStorage.MapVendingMachine:Clone()
		newPart.Color = machine:GetAttribute("Color")
		newPart.CFrame = machine:GetPivot()

		newPart.Parent = map
	end

	if player.Character then
		local playerPart = ReplicatedStorage.MapPlayer:Clone()
		playerPart.CFrame = player.Character:GetPivot() * CFrame.Angles(math.rad(90), 0, 0)
		playerPart.Parent = map

		--table.insert(activeMapIcons, createDisplayIcon(frame, playerPart, mapIconIds.Player, "You"))
	end

	map.Parent = viewport

	viewport.CurrentCamera = mapCamera

	loadMapIcons(frame, map)
end

local function createPerkIcon(frame, index, gift, isCard: boolean?)
	local button = frame.PerkButton:Clone()
	button.Name = gift
	button.Parent = frame.PerkList
	button.Visible = true

	local giftData

	local perkFrame = "rbxassetid://101931562667620"

	if gifts.Perks[gift] then
		giftData = gifts.Perks[gift]
		button:SetAttribute("Rank", "Inferior")
	elseif gifts.Upgrades[gift] then
		giftData = gifts.Upgrades[gift]
		perkFrame = "rbxassetid://134687378511090"
		button:SetAttribute("Rank", "Superior")
	elseif gifts.Specials[gift] then
		giftData = gifts.Specials[gift]
		perkFrame = "rbxassetid://104412971367754"
		button:SetAttribute("Rank", "Special")

		local ti_glint = TweenInfo.new(2, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut, -1, false, 0.5)
		util.tween(button.UIGradient, ti_glint, { Offset = Vector2.new(1.5, 0) })
	end

	button.Icon.Image = giftData.Icon
	button.Icon.ImageColor3 = Color3.new(1, 1, 1)
	button.Image = perkFrame

	local colors = {
		Tactical = Color3.fromRGB(255, 230, 130),
		Luck = Color3.fromRGB(135, 255, 130),
		Arsenal = Color3.fromRGB(255, 130, 130),
		Soul = Color3.fromRGB(0, 255, 255),

		Special = Color3.new(1, 0, 1),
		Superior = Color3.new(1, 1, 0),
		Inferior = Color3.new(1, 1, 1),
	}

	button:SetAttribute("Category", giftData.Catagories[1])
	button:SetAttribute("Index", index)

	local enter, leave = MouseOver.MouseEnterLeaveEvent(button)

	local baseColor = colors[giftData.Catagories[1]]
	local shineColor = Color3.new(1, 1, 1)

	button.UIGradient.Color = ColorSequence.new {
		ColorSequenceKeypoint.new(0, baseColor),
		ColorSequenceKeypoint.new(0.349, baseColor),
		ColorSequenceKeypoint.new(0.35, shineColor),
		ColorSequenceKeypoint.new(0.4, shineColor),
		ColorSequenceKeypoint.new(0.401, baseColor),
		ColorSequenceKeypoint.new(0.629, baseColor),
		ColorSequenceKeypoint.new(0.63, shineColor),
		ColorSequenceKeypoint.new(0.8, shineColor),
		ColorSequenceKeypoint.new(0.801, baseColor),
		ColorSequenceKeypoint.new(1, baseColor),
	}

	enter:Connect(function()
		local ti = TweenInfo.new(0.2, Enum.EasingStyle.Quart)

		util.tween(button.Icon, ti, { Size = UDim2.fromScale(0.75, 0.75) })

		if isCard then
			local desc = giftData.Desc
			local pretext = string.sub(desc, (string.find(desc, ":") or 0) + 1)
			local postText = string.sub(
				pretext,
				(string.find(pretext, [[)">]]) or 0) + 3,
				(string.find(pretext, "</font>") or 0) - 1
			)
			frame.PerkInfo.Text = postText
		else
			frame.PerkInfo.Text = giftData.Desc
		end

		frame.PerkName.Text = string.gsub(gift, "_", " ")
		frame.PerkCategory.TextColor3 = colors[giftData.Catagories[1]]
		frame.PerkCategory.Text = table.concat(giftData.Catagories, " | ")
		frame.PerkRank.TextColor3 = colors[button:GetAttribute("Rank")]
		frame.PerkRank.Text = button:GetAttribute("Rank")
		frame.PerkDisplayIcon.Image = giftData.Icon
	end)

	leave:Connect(function()
		local ti = TweenInfo.new(0.1, Enum.EasingStyle.Quad)

		util.tween(button.Icon, ti, { Size = UDim2.fromScale(0.6, 0.6) })
	end)

	return button
end

local function loadPerksList(frame)
	local getGifts = giftService.AquiredGifts

	for _, button in ipairs(frame.PerkList:GetChildren()) do
		if not button:IsA("ImageButton") then
			continue
		end

		button:Destroy()
	end

	for _, button in ipairs(frame.CardHand:GetChildren()) do
		if not button:IsA("ImageButton") then
			continue
		end

		button:Destroy()
	end

	frame.PerkInfo.Text = ""
	frame.PerkName.Text = ""
	frame.PerkCategory.Text = ""
	frame.PerkDisplayIcon.Image = ""

	for index, gift in ipairs(getGifts) do
		createPerkIcon(frame, index, gift)
	end

	for index, card in ipairs(cardService.CurrentHand) do
		local newIcon = createPerkIcon(frame, index, card.Name, true)
		newIcon.Parent = frame.CardHand
		newIcon.Size = UDim2.fromScale(0.75, 0.75)
	end

	applyPerkSorting(frame)
end

function module.UpdateStats(_, _, frame)
	local luck = frame.Player_Stats.Luck
	local deaths = frame.Player_Stats.Deaths
	local reqCost = frame.Player_Stats.RequiemCost

	local finalLuck, initialLuck = ChanceService.getLuck()

	if initialLuck < finalLuck then
		luck.Text = "Luck " .. initialLuck .. " + " .. finalLuck - initialLuck
	elseif initialLuck > finalLuck then
		luck.Text = "Luck " .. initialLuck .. " - " .. finalLuck - initialLuck
	elseif initialLuck == finalLuck then
		luck.Text = "Luck " .. finalLuck
	end

	deaths.Text = "Deaths " .. workspace:GetAttribute("DeathCount")
	reqCost.Text = "Requiem Cost " .. (workspace:GetAttribute("DeathCount") + 1) * 400

	for _, statLabel in ipairs(frame.Player_Stats:GetChildren()) do
		local crit = weapons.critChances[statLabel.Name]

		if not crit then
			continue
		end

		statLabel.Visible = crit > 0
		statLabel.Text = statLabel.Name .. " " .. crit .. "%"

		local weapon = weapons.currentWeapon
		local weaponName = "None"
		if weapon and statLabel.Name == weapons.weaponData.Type then
			weaponName = weapon.Name
		elseif not weapon and statLabel.Name == "Pistol" then
			weaponName = "Default"
		end

		local totalCrit = weapons.getCritChance(weaponName, 0, statLabel.Name)
		if totalCrit > crit then
			statLabel.Text = statLabel.Text .. " + " .. totalCrit - crit
		end
	end
end

local function loadArsenal(frame)
	local viewport = frame.WeaponViewport
	viewport.Visible = true

	local Model = viewport:FindFirstChildOfClass("Model")
	if Model then
		Model:Destroy()
	end

	local weapon = weapons.currentWeapon
	local weaponModel

	if weapon then
		weaponModel = assets.Models.Weapons:FindFirstChild(weapon.Name):Clone()
	else
		if workspace:GetAttribute("CleanseAndRepent_Tier") >= 3 then
			weaponModel = assets.Models["Forged Arms"]:Clone()
		else
			weaponModel = assets.Models["Cleanse & Repent"]:Clone()
		end
	end

	weaponModel.Parent = viewport

	weaponCamera.Parent = frame.Gui
	weaponCamera.CameraType = Enum.CameraType.Scriptable
	weaponCamera.FieldOfView = 50

	viewport.CurrentCamera = weaponCamera

	local size = weaponModel:GetExtentsSize()

	weaponModel:PivotTo(weaponCamera.CFrame * CFrame.new(0, 0, -(size.Magnitude + 1)))

	RunService:BindToRenderStep("RotateWeapon", Enum.RenderPriority.Camera.Value, function()
		weaponModel:PivotTo(weaponModel:GetPivot() * CFrame.Angles(0, math.rad(0.5), 0))

		if weaponModel.Name == "Lazerus" then
			weaponModel.Model.Fan.CFrame *= CFrame.Angles(math.rad(20), 0, 0)
		end

		local list: ScrollingFrame = frame.PerkList

		list.ScrollBarThickness = list.AbsoluteSize.X / 30
	end)

	local defaultStats = {
		Type = "Pistol",
		Damage = math.floor(1 + (0.05 * weapons.purity)),
		FireDelay = (workspace:GetAttribute("CleanseAndRepent_Tier") >= 3 and (0.2 / 1.25) or 0.2)
			/ (1 + (0.05 * weapons.purity)),
		BulletCount = 1,
		Crosshair = "Default",
		Effect = "Ballistic",
		Recoil = {
			RecoilVector = Vector3.new(-1.75, 0.3, 0),
			RandomVector = Vector3.new(0.2, 0.1, 4),
			Magnitude = (workspace:GetAttribute("CleanseAndRepent_Tier") >= 1 and 0.75 or 1)
				/ (1 + (0.05 * weapons.purity)),
			Speed = 0.75,
		},
	}

	local gunStats = defaultStats

	if weapon and ViewmodelService.viewModels[1].Model:FindFirstChild(weapon.Name, true) then
		gunStats = require(ViewmodelService.viewModels[1].Model:FindFirstChild(weapon.Name, true).Data)
	end

	local recoil = (gunStats.Recoil.RecoilVector.Magnitude * gunStats.Recoil.Magnitude) / (gunStats.Recoil.Speed / 2)
	local fireRate = (60 / gunStats.FireDelay) / 60

	local damageNum = frame.Damage_Num
	damageNum.Text = gunStats.Damage

	if gunStats["SplashDamage"] then
		damageNum.Text ..= " + " .. gunStats.SplashDamage
	end

	if gunStats.BulletCount > 1 then
		damageNum.Text ..= " x " .. gunStats.BulletCount
	end

	if gunStats["LockAmount"] then
		damageNum.Text = gunStats.Damage - (math.ceil(gunStats.LockAmount / 2) - 1) .. " - " .. damageNum.Text
	end

	local firerateDisplay = math.round(fireRate)
	if fireRate < 1 then
		firerateDisplay = math.round(fireRate * 10) / 10
	end

	frame.Recoil_Num.Text = math.round(recoil)
	frame.Speed_Num.Text = firerateDisplay
	frame.WeaponName.Text = weaponModel.Name

	local icon = weaponIcons[gunStats.Type]

	frame.WeaponIcon.Image = icon

	frame.Effect_Lbl.Text = gunStats.Effect

	if frame.Perks_Page.Visible == false and frame.Combat_Page.Visible == false then
		Signals.DoUiAction:Fire("Requiem", "ShowRequiemShop", "InMenu")
	end
end

local function loadCodex(frame)
	RunService:BindToRenderStep("ResizeScrollBar", Enum.RenderPriority.Camera.Value, function()
		local list: ScrollingFrame = frame.CodexList
		local text: TextLabel = frame.EntryText

		list.ScrollBarThickness = list.AbsoluteSize.X / 10.55
		text.TextSize = text.AbsoluteSize.X / 20
	end)
end

local function loadSettings(frame)
	local settingsMenu = frame.Settings_Menu

	for _, v in ipairs(settingsMenu.Settings:GetChildren()) do
		if v:IsA("UIListLayout") then
			continue
		end

		v:Destroy()
	end

	for index, settingTable in ipairs(gameSettings) do
		if typeof(settingTable) == "string" then
			local categoryLabel = settingsMenu.Buttons.Category:Clone()
			categoryLabel.Parent = settingsMenu.Settings
			categoryLabel.Text = settingTable
			categoryLabel.LayoutOrder = index
			categoryLabel.Visible = true
			continue
		end

		local settingsButton = settingsMenu.Buttons:FindFirstChild(settingTable.Type)

		if not settingsButton then
			continue
		end

		-- create button
		local newSettingsButton = settingsButton:Clone()

		newSettingsButton.Parent = settingsMenu.Settings
		newSettingsButton.Visible = true
		newSettingsButton.LayoutOrder = index

		if settingTable.Type == "Boolean" then
			newSettingsButton.Button.MouseButton1Click:Connect(function()
				settingTable.Value = not settingTable.Value

				setBoolToValue(newSettingsButton, settingTable.Value)
				settingTable:OnChanged(frame)
			end)

			newSettingsButton.SettingName.Text = settingTable.Name
			setBoolToValue(newSettingsButton, settingTable.Value)
		elseif settingTable.Type == "Slider" then
			newSettingsButton.Value.Text = math.round(settingTable.Value)
			newSettingsButton.SettingName.Text = settingTable.Name

			local barFrame: Frame = newSettingsButton.BarFrame
			barFrame.Bar.Size = UDim2.fromScale(
				mapf(settingTable.Value, settingTable.MaxValue.Min, settingTable.MaxValue.Max, 0, 1, false),
				1
			)

			local mouseDown = false

			barFrame.InputBegan:Connect(function(input)
				if
					input.UserInputType ~= Enum.UserInputType.MouseButton1
					and input.UserInputType ~= Enum.UserInputType.Touch
				then
					return
				end

				mouseDown = true

				settingTable.Value = setSliderToValue(barFrame, input, settingTable.MaxValue)
				settingTable:OnChanged(frame)
			end)

			barFrame.InputEnded:Connect(function(input)
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					mouseDown = false
				end
			end)

			barFrame.InputChanged:Connect(function(input)
				if
					input.UserInputType ~= Enum.UserInputType.MouseMovement
					and input.UserInputType ~= Enum.UserInputType.Touch
				then
					return
				end

				if not mouseDown then
					return
				end

				settingTable.Value = setSliderToValue(barFrame, input, settingTable.MaxValue)
				settingTable:OnChanged(frame)
			end)

			local inputChanged
			local heartbeat

			newSettingsButton.SelectionGained:Connect(function()
				local position = Vector2.zero
				inputChanged = UserInputService.InputChanged:Connect(function(input, gpe)
					if input.KeyCode ~= Enum.KeyCode.Thumbstick2 and input.KeyCode ~= Enum.KeyCode.Thumbstick1 then
						return
					end

					if math.abs(input.Position.X) >= 0.2 then
						position = input.Position
					end
				end)

				heartbeat = RunService.Heartbeat:Connect(function(delta)
					if math.abs(position.X) < 0.25 then
						position = Vector2.zero
					end

					settingTable.Value = setSliderToValue(
						barFrame,
						barFrame.Bar.Size.X.Scale + ((position.X * 1.5) * delta),
						settingTable.MaxValue,
						true
					)
					settingTable:OnChanged(frame)
				end)
			end)

			newSettingsButton.SelectionLost:Connect(function()
				inputChanged:Disconnect()
				heartbeat:Disconnect()
			end)
		end
	end
end

function module.openMap(player, ui, frame)
	if currentMenu == "Map" then
		return
	end

	hideAllMenus(frame)
	currentMenu = "Map"

	-- local unitCount = net:RemoteFunction("SetAllPersistant"):InvokeServer(true)
	-- repeat
	-- 	task.wait()
	-- until #workspace.Map:GetChildren() == unitCount

	--local storedMap = net:RemoteFunction("GetStoredMap"):InvokeServer()

	if currentMenu ~= "Map" then
		return
	end

	loadMap(player, frame)
	processCamera(frame)

	frame.LevelDisplay.Text = "Act: "
		.. workspace:GetAttribute("Stage")
		.. "  "
		.. "Level: "
		.. workspace:GetAttribute("Level")

	frame.Map_Menu.Visible = true

	setDownSelection(frame, frame.FocusMap)

	if workspace:GetAttribute("GlobalInputType") == "Keyboard" then
		frame.MapControls.Text = [[Scroll : Zoom
Left Click : Move
Right Click : Rotate]]
	elseif workspace:GetAttribute("GlobalInputType") == "Mobile" then
		frame.MapControls.Text = [[Pinch : Zoom
Tap : Move
Double Tap : Rotate]]
	else
		frame.MapControls.Text = [[Triggers : Zoom
Left Thumbstick : Move
Right Thumbstick : Rotate]]
	end

	local ti = TweenInfo.new(0.1, Enum.EasingStyle.Linear)
	util.tween(frame.Map_Menu, ti, { GroupTransparency = 0 })
	util.tween(frame.BackgroundFrame, ti, { BackgroundTransparency = 0 })
end

function module.openArsenal(player, ui, frame)
	if currentMenu == "Arsenal" then
		return
	end

	currentMenu = "Arsenal"

	hideAllMenus(frame)
	loadArsenal(frame)
	loadPerksList(frame)
	module.UpdateStats(player, ui, frame)
	local ti = TweenInfo.new(0.1, Enum.EasingStyle.Linear)
	frame.Arsenal_Menu.Visible = true

	setDownSelection(frame, frame.PerksList)

	util.tween(frame.Arsenal_Menu, ti, { GroupTransparency = 0 })
	util.tween(frame.BackgroundFrame, ti, { BackgroundTransparency = 0.25 })
end

function module.openCodex(player, ui, frame, openToLatest)
	if currentMenu == "Codex" then
		return
	end

	currentMenu = "Codex"
	hideAllMenus(frame)
	loadCodex(frame)

	local latestEntry

	if openToLatest and codexService.latestEntry then
		latestEntry = codexService.CodexEntries[codexService.latestEntry]
		currentCatagory = latestEntry.Category
	end

	loadCodexCatagory(frame, currentCatagory, true)
	showAttention(frame)
	openCodexEntry(latestEntry, codexService.latestEntry, frame)

	frame.Codex_Menu.Visible = true

	setDownSelection(frame, frame.CodexList)

	local ti = TweenInfo.new(0.1, Enum.EasingStyle.Linear)
	util.tween(frame.Codex_Menu, ti, { GroupTransparency = 0 })
	util.tween(frame.BackgroundFrame, ti, { BackgroundTransparency = 0.25 })
end

function module.openSettings(player, ui, frame)
	if currentMenu == "Settings" then
		return
	end

	currentMenu = "Settings"

	frame.ConfirmRestartFrame.Visible = false
	hideAllMenus(frame)
	loadSettings(frame)
	--loadCodexCatagory(frame, currentCatagory)

	frame.Settings_Menu.Visible = true

	setDownSelection(frame, frame.Settings)

	if workspace:GetAttribute("IsInReq") then
		frame.Restart.Interactable = false
		frame.Restart.ImageColor3 = Color3.fromRGB(100, 100, 100)
	else
		frame.Restart.Interactable = true
		frame.Restart.ImageColor3 = Color3.fromRGB(255, 50, 50)
	end

	local ti = TweenInfo.new(0.1, Enum.EasingStyle.Linear)
	util.tween(frame.Settings_Menu, ti, { GroupTransparency = 0 })
	util.tween(frame.BackgroundFrame, ti, { BackgroundTransparency = 0.25 })
end

local function saveSettings(player)
	local settingsToSave = {}
	for _, value in ipairs(gameSettings) do
		if typeof(value) == "string" then
			continue
		end

		settingsToSave[value.Name] = value.Value
	end

	net:RemoteEvent("SaveData"):FireServer("PlayerSettings", settingsToSave)
end

local function saveCodex()
	codexService.saveCurrentCodex()
end

function module.Open(player, ui, frame)
	ui.HUD.OpenMenuPrompt_T.Visible = false
	mapInFocus = false
	Signals.DoUiAction:Fire("Cursor", "Toggle", true)
	Signals["SetMobileControlsVisible"]:Fire(false)

	setDownSelection(frame)

	frame.Gui.Enabled = true
	Lighting.PauseBlur.Enabled = true

	local logCurrentMenu = currentMenu
	currentMenu = nil

	if acts:checkAct("EntryAdded") then
		module.openCodex(player, ui, frame, true)
	else
		module["open" .. logCurrentMenu](player, ui, frame)
		--module.openMap(player, ui, frame)
	end

	characterController.attemptPause("MenuPause")

	showAttention(frame)

	--GuiService.GuiNavigationEnabled = true

	runInfoBox = RunService.RenderStepped:Connect(function()
		local mousePosition = UserInputService:GetMouseLocation()
		frame.MenuNameDisplay.Position = UDim2.fromOffset(mousePosition.X + 30, mousePosition.Y + 30)
	end)

	if UserInputService.GamepadEnabled then
		GuiService:Select(frame.Main.Buttons)
	end
end

function module.Close(player, _, frame)
	hideAllMenus(frame)
	Signals["SetMobileControlsVisible"]:Fire(true)

	Signals.DoUiAction:Fire("Cursor", "Toggle", false)

	Lighting.PauseBlur.Enabled = false
	frame.Gui.Enabled = false
	mapInFocus = false

	local viewport = frame.MapViewport

	if viewport:FindFirstChild("Map") then
		viewport.Map:Destroy()
	end

	if runInfoBox then
		runInfoBox:Disconnect()
	end

	characterController.attemptResume("MenuPause")

	if UserInputService.GamepadEnabled then
		GuiService:Select(player.PlayerGui)
	end

	saveSettings(player)
	saveCodex()
end

function module.Toggle(player, ui, frame)
	if frame.Gui.Enabled then
		module.Close(player, ui, frame)
	else
		module.Open(player, ui, frame)
	end
end

return module
