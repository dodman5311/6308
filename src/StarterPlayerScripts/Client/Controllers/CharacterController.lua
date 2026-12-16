local module = {}

--// Services
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local lighting = game:GetService("Lighting")

--// Instances
local Globals = require(ReplicatedStorage.Shared.Globals)
local Player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local assets = ReplicatedStorage.Assets
local sounds = assets.Sounds

--// Modules
local Acts = require(Globals.Vendor.Acts)
local ChanceService = require(Globals.Vendor.ChanceService)
local DropService = require(ReplicatedStorage.Shared.DropService)
local Gifts = require(ReplicatedStorage.Shared.Gifts)
local MusicService = require(Globals.Client.Services.MusicService)
local Timer = require(ReplicatedStorage.Vendor.Timer)
local UIService = require(Globals.Client.Services.UIService)
local ViewmodelService = require(Globals.Vendor.ViewmodelService)
local cameraShaker = require(Globals.Vendor.CameraShaker)
local cardService = require(Globals.Client.Services.CardService)
local codexService = require(Globals.Client.Services.CodexService)
local comboService = require(Globals.Client.Services.ComboService)
local explosionService = require(Globals.Client.Services.ExplosionService)
local giftService = require(Globals.Client.Services.GiftsService)
local kiosk = require(ReplicatedStorage.Gui.Kiosk)
local net = require(Globals.Packages.Net)
local perkPacks = require(ReplicatedStorage.PerkPacks)
local signals = require(Globals.Signals)
local soulsService = require(Globals.Client.Services.SoulsService)
local util = require(Globals.Vendor.Util)
local weaponService = require(Globals.Client.Controllers.WeaponController)

--// Values
local logHealth = 0
local logArmor = 0
local collectedBlood = 0
local isPaused = false
local lastOnGroundPosition = Vector3.zero
local mouse = Player:GetMouse()

local mouseTarget = Instance.new("ObjectValue")

--// Fucntions

local function ShakeCamera(shakeCf)
	if not isPaused then
		module.shakeCFrame = shakeCf
	end

	camera.CFrame = camera.CFrame * shakeCf
end

module.camShake = cameraShaker.new(Enum.RenderPriority.Camera.Value + 3, ShakeCamera)
module.camShake:Start()

local function PlayHitEffect()
	if util.getSetting("Damage Feedback").Value == 0 then
		return
	end
	UIService.doUiAction("HUD", "DamagePulse")
	module.camShake:Shake(cameraShaker.Presets["Hit"])
end

function module.attemptPause(index)
	if not Acts:checkAct("DeathPause", "MenuPause", "RegPause", "EndPause") then
		signals.PauseGame:Fire()

		SoundService.Music.MuffleEffect.Enabled = true
	end

	Acts:createAct(index)
end

function module.attemptResume(index)
	Acts:removeAct(index)

	if Acts:checkAct("DeathPause", "MenuPause", "RegPause", "EndPause") then
		return
	end

	SoundService.Music.MuffleEffect.Enabled = false
	signals.ResumeGame:Fire()
end

local function loadSaveData(upgradeIndex, gameState, gameSettings, codex, inventory, retryAllowed)
	if not Player.Character then
		Player.CharacterAdded:Wait()
	end

	soulsService.AddSoul(gameState["Souls"] or 0)

	weaponService.critChances = gameState["critChances"]
		or {
			AR = 1,
			Pistol = 1,
			Shotgun = 1,
			Melee = 1,
		}

	ChanceService.luck = gameState["Luck"] or 0
	kiosk.tickets = gameState["PerkTickets"] or 0

	for index, value in pairs(inventory or {}) do
		if not value then
			continue
		end

		local perkPack = perkPacks[index]

		workspace:SetAttribute(
			"FunValueReduction",
			workspace:GetAttribute("FunValueReduction") + perkPack.Config.FunValueReduction
		)

		if perkPack["Inferior"] then
			for perkName, perkData in pairs(perkPack.Inferior) do
				Gifts.Perks[perkName] = perkData
			end
		end

		if perkPack["Superior"] then
			for perkName, perkData in pairs(perkPack.Superior) do
				Gifts.Upgrades[perkName] = perkData
			end
		end
	end

	for _, perkName in ipairs(gameState["PerkList"] or {}) do
		giftService.AddGift(perkName, true)
	end

	Player:SetAttribute("RetryAllowed", retryAllowed)
	workspace:SetAttribute("FunValue", gameState.FunValue or 0)

	-- if gameState["MaxHealth"] and Player.Character:WaitForChild("Humanoid") then
	-- 	Player.Character.Humanoid.MaxHealth = gameState.MaxHealth
	-- end
end

local hollowHealthTimer = Timer:new("HollowHealth", 5, function()
	local character = Player.Character
	if not character then
		return
	end

	net:RemoteEvent("Damage"):FireServer(Player.Character, -1)
	UIService.doUiAction("HUD", "ActivateGift", "Hollow_Health")
end)

function module:OnSpawn(character, humanoid)
	DropService.ClearDrops()

	task.delay(1, function()
		UIService.doUiAction(
			"Notify",
			"ShowTip",
			"Press <b>TAB</b> to open the menu!",
			true,
			Player:GetAttribute("furthestLevel") <= 1
		)
	end)

	UIService.doUiAction("HUD", "Cleanup", humanoid.Health, humanoid.MaxHealth)

	UIService.doUiAction("Kiosk", "resetCost")
	UIService.doUiAction("Kiosk", "resetDOTD")
	UIService.doUiAction("HUD", "UpdatePlayerHealth", humanoid.Health, humanoid.MaxHealth)
	UIService.doUiAction(
		"HUD",
		"UpdatePlayerHealth",
		humanoid:GetAttribute("Armor"),
		humanoid:GetAttribute("MaxArmor"),
		true
	)

	local rootPart = character:WaitForChild("HumanoidRootPart")
	rootPart:WaitForChild("Died"):Destroy()
	rootPart:WaitForChild("Running"):Destroy()
	rootPart:WaitForChild("Jumping"):Destroy()
	rootPart:WaitForChild("Landing"):Destroy()
	rootPart:WaitForChild("FreeFalling"):Destroy()
	rootPart:WaitForChild("Climbing"):Destroy()
	rootPart:WaitForChild("GettingUp"):Destroy()
	rootPart:WaitForChild("Swimming"):Destroy()

	logHealth = humanoid.Health
	logArmor = humanoid:GetAttribute("Armor")

	humanoid:GetAttributeChangedSignal("Armor"):Connect(function()
		UIService.doUiAction(
			"HUD",
			"UpdatePlayerHealth",
			humanoid:GetAttribute("Armor"),
			humanoid:GetAttribute("MaxArmor"),
			true
		)

		local armor = humanoid:GetAttribute("Armor")

		if armor < logArmor and giftService.CheckGift("Blueberry_Currant") then
			explosionService.createExplosion(
				character:GetPivot().Position,
				35,
				1,
				Player,
				nil,
				"Elemental",
				"Electricity",
				30
			)
			UIService.doUiAction("HUD", "ActivateGift", "Blueberry_Currant")
		end

		logArmor = armor
	end)

	humanoid.HealthChanged:Connect(function(health)
		UIService.doUiAction("HUD", "UpdatePlayerHealth", health, humanoid.MaxHealth)

		UIService.doUiAction("HUD", "UpdateGiftProgress", "Take_Two", health / Player:GetAttribute("MaxHealth"))

		if health < logHealth then
			if giftService.CheckGift("Haven") then
				UIService.doUiAction("HUD", "ShowInvincible", 1)

				UIService.doUiAction("HUD", "ActivateGift", "Haven")
				UIService.doUiAction("HUD", "CooldownGift", "Haven", 1)
			end

			if giftService.CheckGift("Lead_Vampire") and ChanceService.checkChance(40, true) then
				weaponService.AddAmmo(1)
			end

			if giftService.CheckGift("Hollow_Health") then
				hollowHealthTimer:Cancel()
				hollowHealthTimer:Run()
			end

			PlayHitEffect()
			local comboTier = workspace:GetAttribute("Combo_Tier")
			local comboPenalty = comboTier >= 1 and 1 or 2

			if
				weaponService.weaponData
				and weaponService.weaponData.Effect == "Parrying"
				and giftService.CheckGift("Chronos")
			then
				comboPenalty += 1
			end

			comboService.ReduceCombo(comboPenalty)
		end

		logHealth = health
	end)

	if giftService.CheckGift("SpeedRunner") then
		humanoid.WalkSpeed += 3
	end

	if giftService.CheckGift("SpeedDemon") then
		humanoid.WalkSpeed += 6
	end

	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)

	if workspace:GetAttribute("IsInReq") then --workspace:GetAttribute("TotalScore") > (workspace:GetAttribute("DeathCount") + 1) * 200 and hasDied then -- req check
		local stageState = net:RemoteFunction("GetStageState"):InvokeServer()
		loadSaveData(0, stageState)
	end
end

local function deathEffect()
	sounds.Death:Play()
	module.attemptPause("DeathPause")

	local viewModel = ViewmodelService.viewModels[1].Model
	local impactCorrection = lighting.ImpactCorrection

	local highlight = viewModel.Highlight
	highlight.FillColor = Color3.new(0)
	highlight.FillTransparency = 0

	impactCorrection.TintColor = Color3.new(1)
	impactCorrection.Enabled = true
	task.wait(0.075)

	impactCorrection.TintColor = Color3.new(0)
	highlight.FillColor = Color3.new(1)
	task.wait(0.075)

	highlight.FillTransparency = 1
	impactCorrection.Enabled = false

	module.attemptResume("DeathPause")
end

function module:OnDied()
	cardService:ClearCards()

	if workspace:GetAttribute("TotalScore") >= (workspace:GetAttribute("DeathCount") + 1) * 400 then -- req check
		workspace:SetAttribute("IsInReq", true) -- client reading
	else
		kiosk.tickets = 0
		ChanceService.luck = 0
	end

	deathEffect()
	UIService.doUiAction("HUD", "HideBossBar")

	if Player:GetAttribute("RetryAllowed") then
		UIService.doUiAction("HUD", "ActivateGift", "That Won't Work")
		UIService.doUiAction("ThatWontWork", "ShowScreen")
		Player:SetAttribute("RetryAllowed", false)
		net:RemoteEvent("ProceedToNextLevel"):FireServer(nil, false, math.ceil(workspace:GetAttribute("Level") - 1))
		return
	end

	UIService.doUiAction("DeathScreen", "ShowDeathScreen")
	net:RemoteEvent("OnPlayerDied"):FireServer()
end

local function onGiftAdded(gift, loaded)
	if not Player.Character then
		return
	end

	local humanoid = Player.Character:WaitForChild("Humanoid")
	if not humanoid then
		return
	end

	if gift == "SpeedRunner" then
		humanoid.WalkSpeed += 3.75
	end

	if gift == "SpeedDemon" then
		humanoid.WalkSpeed += 6.25
	end

	if gift == "That Won't Work" and not loaded then
		Player:SetAttribute("RetryAllowed", true)
	end
end

local function checkForHeal()
	collectedBlood += 1

	if collectedBlood >= 20 then
		collectedBlood = 0
		util.PlaySound(assets.Sounds.BloodFuel, script, 0.1)
		net:RemoteEvent("Damage"):FireServer(Player.Character, -1)
		UIService.doUiAction("HUD", "ActivateGift", "Sauce_Is_Fuel")
	end

	UIService.doUiAction("HUD", "UpdateGiftProgress", "Sauce_Is_Fuel", collectedBlood / 20)
end

mouseTarget.Changed:Connect(function(value)
	if not value then
		return
	end

	local model = value:FindFirstAncestorOfClass("Model")

	if not model then
		return
	end

	local throwWeaponGui = Player.PlayerGui.ThrowWeaponGui

	if weaponService.HasHitMachine or not weaponService.currentWeapon then
		throwWeaponGui.Enabled = false
	end

	if model:HasTag("VendingMachine") then
		signals.AddEntry:Fire("Vending Machines")

		if not weaponService.HasHitMachine and weaponService.currentWeapon then
			throwWeaponGui.Enabled = true
			throwWeaponGui.Adornee = model.PrimaryPart

			if workspace:GetAttribute("GlobalInputType") == "Xbox" then
				throwWeaponGui.TextLabel.Text = "B to throw weapon"
			elseif workspace:GetAttribute("GlobalInputType") == "Ps4" then
				throwWeaponGui.TextLabel.Text = "Circle to throw weapon"
			else
				throwWeaponGui.TextLabel.Text = "X to throw weapon"
			end
		end
	end

	if model.Name == "Kiosk" then
		signals.AddEntry:Fire("The Kiosk")
	end
end)

local teleporting = false

RunService.Heartbeat:Connect(function()
	mouseTarget.Value = mouse.Target

	if not Player.Character then
		return
	end

	local humanoid = Player.Character:FindFirstChild("Humanoid")

	if not humanoid then
		return
	end

	local rainPart = workspace:FindFirstChild("RainPart")
	if workspace:GetAttribute("Stage") == 3 then
		if not rainPart then
			rainPart = assets.Effects.RainPart:Clone()
			rainPart.Parent = workspace
		end

		local characterPosition = Player.Character:GetPivot()
		rainPart.CFrame = characterPosition * CFrame.new(0, 25, 0)

		local raycast =
			workspace:Raycast(characterPosition.Position + Vector3.new(0, 5, 0), characterPosition.UpVector * 500)

		if raycast then
			rainPart.Emitter1.Enabled = false
			rainPart.Emitter2.Enabled = false
			rainPart.Emitter3.Enabled = false
		else
			rainPart.Emitter1.Enabled = true
			rainPart.Emitter2.Enabled = true
			rainPart.Emitter3.Enabled = true
		end
	elseif rainPart then
		rainPart:Destroy()
	end

	if giftService.CheckGift("Heavenly_Fortune") and humanoid.FloorMaterial == Enum.Material.Air then
		ChanceService.airluck = true
	else
		ChanceService.airluck = false
	end

	local playerPivot = Player.Character:GetPivot()

	local inDamageZone = nil
	for _, damagePart in ipairs(CollectionService:GetTagged("DamageZone")) do
		local distance = ((playerPivot.Position * Vector3.new(1, 0, 1)) - (damagePart.Position * Vector3.new(1, 0, 1))).Magnitude
		if distance > damagePart.Size.Z / 2 then
			continue
		end

		inDamageZone = damagePart.Color
	end

	if inDamageZone then
		UIService.doUiAction("HUD", "showDanger", inDamageZone)
	else
		UIService.doUiAction("HUD", "hideDanger")
	end

	local tpPosition = workspace:GetAttribute("TeleportYLevel")

	if playerPivot.Position.Y < tpPosition and not teleporting then
		teleporting = true

		UIService.doUiAction("HUD", "DoTeleportFade", 0.25)
		Player.Character:PivotTo(CFrame.new(lastOnGroundPosition))
		teleporting = false
	end

	local rp = RaycastParams.new()
	rp.FilterDescendantsInstances = { Player.Character }
	rp.RespectCanCollide = true

	local raycast = workspace:Raycast(playerPivot.Position, playerPivot.UpVector * -3, rp)
	if raycast then
		lastOnGroundPosition = playerPivot.Position
	end

	if not giftService.CheckGift("Sauce_Is_Fuel") then
		return
	end

	local rp_0 = RaycastParams.new()
	rp_0.CollisionGroup = "Blood"

	local bloodcast = workspace:Raycast(playerPivot.Position, playerPivot.UpVector * -4, rp_0)
	if not bloodcast then
		return
	end

	local hitBlood = bloodcast.Instance

	if not hitBlood:HasTag("Blood") then
		return
	end

	local Blood = hitBlood:FindFirstChildOfClass("Decal")

	if not Blood then
		return
	end

	hitBlood.CollisionGroup = "Default"

	checkForHeal()

	local ti = TweenInfo.new(0.5, Enum.EasingStyle.Linear)
	util.tween(Blood, ti, { Transparency = 1 }, true)
	hitBlood:Destroy()
end)

local function playLevelTrack()
	local plusStage = (workspace:GetAttribute("Stage") - 1) * 5
	local totalLevel = plusStage + workspace:GetAttribute("Level")

	MusicService.playMusic(math.floor(totalLevel))
end

local function enterLevel()
	task.delay(1, function()
		playLevelTrack()
	end)

	local stage = workspace:GetAttribute("Stage")

	local maxHealth = 5
	local character = Player.Character
	if character then
		local humanoid = character:FindFirstChild("Humanoid")
		if humanoid then
			maxHealth = humanoid.MaxHealth
		end
	end

	local gameState = {
		Stage = stage,
		Level = workspace:GetAttribute("Level"),
		Souls = soulsService.Souls,
		TotalScore = workspace:GetAttribute("TotalScore"),

		IsLapping = workspace:GetAttribute("IsLapping"),

		critChances = weaponService.critChances,

		Luck = ChanceService.luck,
		PerkTickets = kiosk.tickets,

		PerkList = giftService.AquiredGifts,
		MaxHealth = maxHealth,
	}

	comboService.ResetCombo()
	net:RemoteEvent("SaveGameState"):FireServer(gameState)
end

local function exitS2(extraSouls, level, stageBoss, miniBoss)
	module.attemptResume("EndPause")

	soulsService.AddSoul(extraSouls)

	if giftService.CheckGift("Paladin's_Faith") then
		net:RemoteEvent("CreateShield"):FireServer()
		signals.DoUiAction:Fire("HUD", "ActivateGift", "Paladin's_Faith")
	end

	-- add requiem shop entry
	if workspace:GetAttribute("Stage") == 1 then
		codexService.AddEntry("The Suburbs")
	elseif workspace:GetAttribute("Stage") == 2 then
		codexService.AddEntry("The Sewers")
	end

	if workspace:GetAttribute("IsInReq") then
		MusicService.playTrack("Reqiuem")
	end

	task.spawn(function()
		local wasInReq = false
		while workspace:GetAttribute("IsInReq") do
			wasInReq = true
			task.wait()
		end

		if level == 5 then
			MusicService.stopMusic()
			local onBiHidden = UIService.doUiAction("BossIntro", "ShowIntro", stageBoss)
			onBiHidden:Once(function()
				net:RemoteEvent("SpawnBoss"):FireServer("MainBoss")

				if soulsService.Souls < 3 then
					soulsService.AddSoul(3 - soulsService.Souls)
					UIService.doUiAction("HUD", "UpdateSouls", 3)

					UIService.doUiAction(
						"Notify",
						"ShowTip",
						[[<font color="#FF7800">Here's some souls.</font> You might need it to take this guy.]],
						true
					)
				end
			end)
		elseif level == 2 then
			net:RemoteEvent("SpawnBoss"):FireServer("MiniBoss")
			if soulsService.Souls < 1 then
				soulsService.AddSoul(1)
				UIService.doUiAction("HUD", "UpdateSouls", 1)

				UIService.doUiAction(
					"Notify",
					"ShowTip",
					[[<font color="#FF7800">Here's a soul.</font> You might need it.]],
					true
				)
			end

			MusicService.playTrack(miniBoss)
		else
			enterLevel()
			if not wasInReq then
				task.delay(2, function()
					UIService.doUiAction("Notify", "ShowLevelDisplay")
				end)
			end
		end
	end)

	net:RemoteEvent("SaveFurthestLevel"):FireServer()

	camera.FieldOfView = 1000
	local ti = TweenInfo.new(1, Enum.EasingStyle.Exponential)

	util.tween(camera, ti, { FieldOfView = util.getSetting("Field of View").Value }, false, function()
		-- if not giftService.CheckGift("Spiked_Sabatons") then
		-- 	return
		-- end

		-- for _, model in ipairs(CollectionService:GetTagged("WallrunModel")) do
		-- 	for _, part in ipairs(model:GetChildren()) do
		-- 		part.Transparency = 0
		-- 		part.CanCollide = true
		-- 		part.CanQuery = true
		-- 		part.CanTouch = true
		-- 	end
		-- end
	end)

	local gunPointIcon = workspace.Map:FindFirstChild("GunPointIcon")

	if gunPointIcon then
		gunPointIcon:Destroy()
	end
end

local function ExitSequence(levelData, level, stageBoss, miniBoss, stage, toReq: boolean?)
	UIService.doUiAction("HUD", "HideRCoins")

	module.attemptPause("EndPause")

	DropService.ClearDrops()

	local extraSouls = UIService.doUiAction("LevelEnd", "ShowLevelEnd", levelData)
	local onHidden

	if level <= 5 and level ~= 2.5 then
		onHidden = UIService.doUiAction("DeliveryUi", "ShowScreen", extraSouls)

		onHidden:Once(function()
			exitS2(extraSouls, level, stageBoss, miniBoss)
			UIService.doUiAction("HUD", "HideBossBar")
		end)
	else
		UIService.doUiAction("DeliveryUi", "fakeScreen")
		task.delay(1, exitS2, extraSouls, level, stageBoss, miniBoss)
	end

	if toReq then
		net:RemoteEvent("ProceedToNextLevel"):FireServer(nil, true)
	else
		net:RemoteEvent("ProceedToNextLevel"):FireServer()
	end

	if giftService.CheckGift("That Won't Work") then
		Player:SetAttribute("RetryAllowed", true)
	end
end

signals.LoadSavedDataFromClient:Connect(loadSaveData)

signals.PauseGame:Connect(function()
	if not isPaused then
		net:RemoteEvent("PauseGame"):FireServer()
		isPaused = true
	end

	local character = Player.Character

	if not character then
		return
	end

	for _, part in ipairs(character:GetDescendants()) do
		if not part:IsA("BasePart") then
			continue
		end

		part.Anchored = true
	end

	for _, particle in ipairs(CollectionService:GetTagged("Particle")) do
		particle.TimeScale = 0
	end
end)

signals.ResumeGame:Connect(function()
	if isPaused then
		net:RemoteEvent("ResumeGame"):FireServer()
		isPaused = false
	end

	local character = Player.Character

	if not character then
		return
	end

	for _, part in ipairs(character:GetDescendants()) do
		if not part:IsA("BasePart") then
			continue
		end

		part.Anchored = false
	end

	for _, particle in ipairs(CollectionService:GetTagged("Particle")) do
		particle.TimeScale = 1
	end
end)

signals.AddFunBucks:Connect(function()
	local funValue = 5
	net:RemoteEvent("RecieveFunBucks")
		:FireServer(math.round(funValue - (funValue * (workspace:GetAttribute("FunValueReduction") / 100))))
end)

giftService.OnGiftAdded:Connect(onGiftAdded)
net:Connect("StartExitSequence", ExitSequence)

net:Connect("ArenaBegun", function(isAmbush)
	if isAmbush then
		UIService.doUiAction("Notify", "AmbushBegun")
	else
		UIService.doUiAction("Notify", "ArenaBegun")

		local heartCards = giftService.CheckCardStack("10_of_Hearts")
		if heartCards > 0 then
			signals.AddArmor:Fire(heartCards)
		end
	end
end)

net:Connect("ArenaEnd", function(result)
	UIService.doUiAction("Notify", "ArenaComplete", ChanceService.checkChance(15, true), result)
end)

net:Connect("OpenKiosk", function()
	UIService.doUiAction("Kiosk", "ShowScreen", soulsService.Souls)
end)

--net:Connect("EnterLevel", enterLevel)

net:Connect("OpenRequiem", function()
	UIService.doUiAction("Requiem", "ShowRequiemShop")
end)

UserInputService.InputBegan:Connect(function(input, gpe)
	if not UserInputService.GamepadEnabled and gpe then
		return
	end

	if
		input.KeyCode == Enum.KeyCode.Tab
		or input.KeyCode == Enum.KeyCode.M
		or input.KeyCode == Enum.KeyCode.ButtonSelect
	then
		GuiService.SelectedObject = nil
		signals.DoUiAction:Fire("Menu", "Toggle")
	end
end)

signals.ToggleMenu:Connect(function()
	signals.DoUiAction:Fire("Menu", "Toggle")
end)

GuiService.MenuOpened:Connect(function()
	StarterGui:SetCore("ResetButtonCallback")

	module.attemptPause("RegPause")
	UIService.doUiAction("Paused", "Pause", true)
end)

GuiService.MenuClosed:Connect(function()
	module.attemptResume("RegPause")
	UIService.doUiAction("Paused", "Pause", false)
end)

Player:GetAttributeChangedSignal("RetryAllowed"):Connect(function(value)
	UIService.doUiAction("HUD", "UpdateGiftProgress", "That Won't Work", Player:GetAttribute("RetryAllowed") and 1 or 0)
	net:RemoteEvent("SaveData"):FireServer("RetryAllowed", Player:GetAttribute("RetryAllowed"))
end)

return module
