local module = {
	defaultMagSize = 16,
	purity = 0,
	HasHitMachine = false,
	critChances = {
		AR = 1,
		Pistol = 1,
		Shotgun = 1,
		Melee = 1,
	},
}

--// Services
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

--// Instances
local DashController = require(script.Parent.DashController)
local DestructableService = require(StarterPlayer.StarterPlayerScripts.Client.Services.DestructableService)
local Gifts = require(ReplicatedStorage.Shared.Gifts)
local Globals = require(ReplicatedStorage.Shared.Globals)
local assets = Globals.Assets
local reloadSounds = assets.Sounds.Reloading
local camera = workspace.CurrentCamera

local player = Players.LocalPlayer

local voiceSound = Instance.new("Sound")
voiceSound.Parent = script
voiceSound.Volume = 1.5
voiceSound.SoundGroup = SoundService.Voice

--// Modules

local BloodEffects = require(Globals.Shared.BloodEffects)
local ComboService = require(Globals.Client.Services.ComboService)
local GiftsService = require(Globals.Client.Services.GiftsService)
local Janitor = require(Globals.Packages.Janitor)
local RicoshotService = require(Globals.Client.Services.RicoshotService)
local UIService = require(Globals.Client.Services.UIService)
local UiAnimationService = require(Globals.Vendor.UIAnimationService)
local WeakspotService = require(Globals.Vendor.WeakspotService)
local acts = require(Globals.Vendor.Acts)
local airController = require(Globals.Client.Controllers.AirController)
local animationService = require(Globals.Vendor.AnimationService)
local codexService = require(Globals.Client.Services.CodexService)
local dropService = require(Globals.Shared.DropService)
local elements = require(Globals.Shared.Elements)
local explosionService = require(Globals.Client.Services.ExplosionService)
local projectileService = require(Globals.Client.Services.ClientProjectiles)
local signals = require(Globals.Signals)
local soulsService = require(Globals.Client.Services.SoulsService)
local spring = require(Globals.Vendor.Spring)
local util = require(ReplicatedStorage.Vendor.Util)
local viewmodelService = require(Globals.Vendor.ViewmodelService)
local wallrunning = require(Globals.Client.Controllers.Wallrunning)

local Timer = require(ReplicatedStorage.Vendor.Timer)

local ChanceService = require(Globals.Vendor.ChanceService)
local net = require(Globals.Packages.Net)

local weaponTimer = Timer:newQueue()
local weaponReloadTimer = weaponTimer:new("WeaponReload")
local damagePerkTimer = weaponTimer:new("DamagePerkCooldown")
--local soulChanceTimer = Timer:new("critSoulChance", 1)

local daisySubject_A
local daisySubject_B

--// Values

local defaultFireRate = 0.2
local grenadeLocks = {}
local canUseDamagePerk = true
local DAMAGE_PERK_COOLDOWN = 20
local SOUL_FIRE_COOLDOWN = 15
local DEADBOLT_COOLDOWN = 1.5
local deadBoltActive = false
local onDeadBoltCooldown = false

local MAX_OVERCHARGE = 20
local OVERCHARGE_TIME = 3

local crosshairs = {
	Default = "rbxassetid://16453731677",
	Automatic = "rbxassetid://16453783301",
	Smart = "rbxassetid://16453798876",
	Accurate = "rbxassetid://16454145466",
	Melee = "rbxassetid://16453818021",
	Shotgun = "rbxassetid://16453839415",
}

local defaultIndex = 0
local viewmodel
local defaultWeapon

local currentAmmo = module.defaultMagSize
module.currentWeapon = nil
module.weaponData = nil
local lastWeaponData

local mouseButton1Down = false
local canBlock = true
local overchargeDebounce = false

local ISevenBlock = false
local hasCleaver = false

local consecutiveHits = 0
local overchargeValue = Instance.new("NumberValue")
local lastDamageSource

local rng = Random.new()
local lastBlockTime = os.clock()

local slots = {
	{
		Ammo = 0,
		CurrentWeapon = nil,
		WeaponData = nil,
		Element = nil,
		HasReloaded = false,
	},

	{
		Ammo = 0,
		CurrentWeapon = nil,
		WeaponData = nil,
		Element = nil,
		HasReloaded = false,
	},

	{
		Ammo = 0,
		CurrentWeapon = nil,
		WeaponData = nil,
		Element = nil,
		HasReloaded = false,
	},
}

local currentSlot = 1
local hitHumanoids = {}

local lockTimer = weaponTimer:new("LockOn")
local lockGuis = {}

local fireTimer = Timer:new("FireDelay", 0)
local isPaused = false

local increaseFireRate = Timer:new("IncreasedFireRate", 1)

local currentShields = nil
local iSevenBlocks = 0

local recoilSpring = spring.new(Vector3.zero)
recoilSpring.Speed = 30
recoilSpring.Damper = 0.45

--// Function

local function createDamageNumber(model, dmg)
	if not util.getSetting("Damage Numbers").Value or not model or not model.Parent then
		return
	end

	local lifeTime = 6
	local newPart = Instance.new("Part")
	newPart.Transparency = 1
	newPart.Anchored = true
	newPart.CanCollide = false
	newPart.CanQuery = false
	newPart.CanTouch = false
	newPart.Parent = workspace
	newPart.CFrame = model:GetPivot()

	local dmgUi = assets.Gui.DamageNumber:Clone()
	dmgUi.Parent = player.PlayerGui
	dmgUi.Adornee = newPart
	dmgUi.ExtentsOffset = Vector3.new(rng:NextNumber(-1, 1), 4, 0)
	dmgUi.Amnt.Text = math.round(dmg)

	Debris:AddItem(dmgUi, lifeTime)
	Debris:AddItem(newPart, lifeTime)

	local ti = TweenInfo.new(lifeTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	util.tween(dmgUi, ti, { ExtentsOffset = Vector3.new(dmgUi.ExtentsOffset.X, dmgUi.ExtentsOffset.Y + 3, 0) })
	task.delay(2, function()
		util.tween(dmgUi.Amnt, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)

	dmgUi.Enabled = true
end

local function getObjectInCenter(_, blacklist): Model
	local inCenter
	local objectsOnScreen = {}
	local leastDistance = math.huge
	local getObject

	local list = {}

	for _, model in ipairs(CollectionService:GetTagged("Enemy")) do
		table.insert(list, model)
	end

	if GiftsService.CheckGift("Ricoshot") then
		for _, model in ipairs(CollectionService:GetTagged("ThrownWeapon")) do
			table.insert(list, model)
		end
	end

	for _, model in ipairs(list) do
		if blacklist and table.find(blacklist, model) then
			continue
		end

		local hasPart = model:FindFirstChildOfClass("Part")
		if not hasPart then
			continue
		end

		if
			not model:HasTag("ThrownWeapon")
			and (not model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("Humanoid").Health <= 0)
		then
			continue
		end

		local modelPosition = model:GetPivot().Position

		local trueCenter = camera.ViewportSize / 2

		local getPosition, onScreen = camera:WorldToScreenPoint(modelPosition)

		if getPosition.Z > 100 then
			continue
		end

		local onScreenPosition = Vector2.new(getPosition.X, getPosition.Y)
		local distanceToCenter = (trueCenter - onScreenPosition).Magnitude

		local raycastParams = RaycastParams.new()
		raycastParams.FilterType = Enum.RaycastFilterType.Include
		raycastParams.FilterDescendantsInstances = { workspace.Map }

		local cameraPosition = camera.CFrame.Position
		local ray = workspace:Raycast(cameraPosition, modelPosition - cameraPosition, raycastParams)

		if ray or not onScreen then
			continue
		end

		if distanceToCenter < leastDistance then
			leastDistance = distanceToCenter
			getObject = model
		end
		objectsOnScreen[#objectsOnScreen + 1] = model
	end

	if getObject then
		inCenter = getObject
	else
		inCenter = nil
	end
	return inCenter, objectsOnScreen, leastDistance
end

local function checkOtherSlot(valueIndex, value)
	for index, slot in ipairs(slots) do
		if index == currentSlot or slot.CurrentWeapon then
			continue
		end

		return slot[valueIndex] == value, index
	end
end

local function setOtherSlot(valueIndex, value)
	for index, slot in ipairs(slots) do
		if index == currentSlot or slot.CurrentWeapon then
			continue
		end

		slot[valueIndex] = value
		return index
	end
end

function module.UpdateSlot()
	local slot = slots[currentSlot]

	slot.CurrentWeapon = module.currentWeapon
	slot.WeaponData = module.weaponData
	slot.Element = module.weaponData and module.weaponData.Element
	slot.HasReloaded = module.weaponData and module.weaponData.HasReloaded or false

	slot.Ammo = currentAmmo -- module.currentWeapon and currentAmmo or 0

	if slot.CurrentWeapon then
		return
	end

	setOtherSlot("Ammo", currentAmmo)
end

function module.UpdateAmmo(amount, muleSwitch)
	local ignoreAmmoTimer = Timer:getTimer("IgnoreAmmo")

	if
		amount < currentAmmo
		and (
			(not muleSwitch and (workspace:GetAttribute("Overcharge") ~= 2 and acts:checkAct("OverchargeActive")))
			or (ignoreAmmoTimer and ignoreAmmoTimer.IsRunning)
		)
	then
		return
	end

	amount = math.ceil(amount)
	currentAmmo = amount
	UIService.doUiAction("HUD", "UpdateAmmo", currentAmmo)

	if
		(GiftsService.CheckGift("Tacticool") or GiftsService.CheckGift("Resoul"))
		and module.currentWeapon
		and currentAmmo == 1
		and not module.weaponData.HasReloaded
	then
		UIService.doUiAction("HUD", "ToggleReloadPrompt", true)
	else
		UIService.doUiAction("HUD", "ToggleReloadPrompt", false)
	end

	module.UpdateSlot()
end

function module.AddAmmo(amount)
	module.UpdateAmmo(currentAmmo + amount)
end

local function playVoiceLine()
	if ChanceService.checkChance(1, true, true) then
		local voiceLines = assets.Sounds.VoiceLines
		local voiceLine = util.getRandomChild(voiceLines)

		voiceSound.SoundId = voiceLine.SoundId
		voiceSound:Play()
	end
end

local function applyUpgrades(weaponName, weaponData)
	if not weaponData["Tiers"] then
		return
	end

	local upgradeTier = workspace:GetAttribute(string.gsub(string.gsub(weaponName, " ", ""), "-", "") .. "_Tier")

	for tierIndex, tier in ipairs(weaponData.Tiers) do
		if tierIndex > upgradeTier then
			continue
		end

		for i, v in pairs(tier) do
			weaponData[i] = v
		end
	end
end

local randomizer = {
	Damage = NumberRange.new(0, 4),
	BulletCount = NumberRange.new(0, 3),
	SplashDamage = NumberRange.new(0, 3),
	LockAmount = NumberRange.new(0, 3),
	LockIncrement = NumberRange.new(0, 3),
	Ammo = NumberRange.new(0, 5),
	FireDelay = NumberRange.new(0, 2),
	MaxDistance = NumberRange.new(0, 3),
	AntiGib = { true, false },
	BlockTime = NumberRange.new(0, 5),
	Type = { "Pistol", "AR", "Shotgun", "Melee" },
	Crosshair = { "Automatic", "Smart", "Melee", "Shotgun", "Accurate" },
}

local function randomizeWeaponStats()
	for statName, statValue in pairs(module.weaponData) do
		local rs = randomizer[statName]
		if not rs then
			continue
		end

		if typeof(rs) == "NumberRange" then
			local number = rng:NextNumber(rs.Min, rs.Max)

			if statName == "BulletCount" or statName == "Damage" or statName == "SplashDamage" then
				module.weaponData[statName] = math.floor(module.weaponData[statName] * number)
			else
				module.weaponData[statName] *= number
			end
		else
			module.weaponData[statName] = rs[math.random(1, #rs)]
		end

		if statName == "Damage" and module.weaponData[statName] == 0 then
			module.weaponData[statName] = 0.5
		end
	end

	module.weaponData.Recoil = {
		RecoilVector = Vector3.new(rng:NextNumber(-10, 10), rng:NextNumber(-10, 10), rng:NextNumber(-10, 10)),
		RandomVector = Vector3.new(rng:NextNumber(0, 10), rng:NextNumber(0, 10), rng:NextNumber(0, 10)),
		Magnitude = rng:NextNumber(0, 1),
		Speed = rng:NextNumber(0.15, 1.5),
	}
end

function module.EquipWeapon(weaponName, pickupType, element, extraAmmo, hasReloaded)
	module.CloseDeadBolt()
	UIService.doUiAction("HUD", "hideReload")

	lockTimer:Cancel()

	if pickupType == "FakeDefault" then
		acts:waitForAct("Equipping")
	else
		acts:waitForAct("Throwing", "Equipping")
	end

	acts:createAct("Equipping")

	if pickupType ~= "SlotSwitch" and pickupType ~= "FakeDefault" then
		UIService.doUiAction("Notify", "ShowWeapon", weaponName)
	end

	if pickupType ~= "SlotSwitch" and module.currentWeapon then
		local slotIsEmpty, emptySlot = checkOtherSlot("CurrentWeapon", nil)

		if GiftsService.CheckGift("Mule_Bags") and slotIsEmpty then
			module.SwitchToSlot(emptySlot)
		else
			module.Throw(nil, true)
		end
	end

	local weapon = assets.Models.Weapons:FindFirstChild(weaponName)

	if not weapon then
		acts:removeAct("Equipping")
		return
	end

	signals.AddEntry:Fire(weaponName)
	if defaultWeapon then
		defaultWeapon:Destroy()
		defaultWeapon = nil
	end

	local newWeapon = weapon:Clone()

	-- if pickupType == "FromWorld" then
	-- 	pickupFromPoint(newWeapon, pickupCFrame)
	-- end

	newWeapon.Parent = viewmodel.Model

	module.weaponData = require(newWeapon.Data)
	if GiftsService.CheckGift("???") then
		randomizeWeaponStats()
	end

	if GiftsService.CheckGift("Dead_Bolt") and module.weaponData.Effect == "Ballistic" then
		UIService.doUiAction("HUD", "AssignDeadbolt", newWeapon)
	end

	if GiftsService.CheckGift("Chronos") and module.weaponData.Effect == "Parrying" then
		ComboService.ComboTimer:Pause("Chronos")
	elseif ComboService.ComboTimer.IsPaused then
		ComboService.ComboTimer:Resume("Chronos")
		ComboService.RestartTimer()
	end

	applyUpgrades(weaponName, module.weaponData)

	UIService.doUiAction("HUD", "SetCrosshair", crosshairs[module.weaponData.Crosshair])

	local newM6d = Instance.new("Motor6D")
	newM6d.Parent = newWeapon
	newM6d.Part0 = viewmodel.Model.RightGrip
	newM6d.Part1 = newWeapon.Grip

	local lGrip = newWeapon:FindFirstChild("LGrip", true)

	if lGrip then
		local LM6d = Instance.new("Motor6D")
		LM6d.Parent = newWeapon
		LM6d.Part0 = viewmodel.Model.LeftGrip
		LM6d.Part1 = lGrip
		LM6d.Name = "LM6D"
	end

	animationService:stopAnimation(viewmodel.Model, "Equip", 0)
	animationService:stopAnimation(viewmodel.Model, "DefaultIdle", 0)
	animationService:stopAnimation(viewmodel.Model, "DefaultEquip", 0)

	animationService:loadAnimations(viewmodel.Model, newWeapon.Animations)

	if newWeapon.Animations:FindFirstChild("Equip") then
		animationService:playAnimation(viewmodel.Model, "Equip", Enum.AnimationPriority.Action4.Value, false, 0)
	end

	animationService:playAnimation(viewmodel.Model, "Idle", Enum.AnimationPriority.Idle.Value, false, 0)

	local ammoToAdd = module.weaponData.Ammo

	if GiftsService.CheckGift("Hoarder") then
		ammoToAdd += module.weaponData.Ammo * 0.25
	end

	if GiftsService.CheckGift("War_Drums") then
		ammoToAdd += module.weaponData.Ammo * 0.75
	end

	-- if GiftsService.CheckGift("Red") then
	-- 	ammoToAdd -= module.weaponData.Ammo * 0.9
	-- end

	ammoToAdd += GiftsService.CheckCardStack("10_of_Spades")
	ammoToAdd += GiftsService.CheckCardStack("Jack_of_Spades") * 2
	ammoToAdd += GiftsService.CheckCardStack("Queen_of_Spades") * 3

	local KSStack = GiftsService.CheckCardStack("King_of_Spades")
	if KSStack > 0 then
		ComboService.AddToCombo(KSStack)
	end

	if extraAmmo then
		ammoToAdd += module.weaponData.Ammo * (extraAmmo / 100)
	end

	module.currentWeapon = newWeapon

	animationService:stopAnimation(viewmodel.Model, "Reload", 0)
	animationService:stopAnimation(viewmodel.Model, "ReloadOut", 0)

	animationService:stopAnimation(viewmodel.Model, "ForgedArmsReload", 0)
	animationService:stopAnimation(viewmodel.Model, "ForgedArmsReloadOut", 0)

	if not module.weaponData.Element then
		module.weaponData.Element = element
	end

	module.weaponData.HasReloaded = hasReloaded

	if element then
		if module.weaponData.Type == "Melee" then
			for _, effect in ipairs(assets.Effects.WeaponElements:GetChildren()) do
				if effect.Name ~= element then
					continue
				end

				effect:Clone().Parent = newWeapon.HitBox
			end
		else
			for _, effect in ipairs(assets.Effects.BarrelElements:GetChildren()) do
				if effect.Name ~= element then
					continue
				end

				effect:Clone().Parent = newWeapon.FirePart
			end
		end
	end

	if pickupType ~= "SlotSwitch" then
		module.UpdateAmmo(ammoToAdd)
		module.UpdateSlot()
	end

	signals.WeaponEquipped:Fire(weaponName, module.weaponData["BlockTime"])
	acts:removeAct("Equipping")
end

local function addPurity(value: number)
	return math.ceil((value * 0.1) * module.purity)
end

local function ReloadDefault()
	if currentAmmo >= module.defaultMagSize then
		return
	end

	local reloadTime = workspace:GetAttribute("CleanseAndRepent_Tier") >= 2 and 1.15 or 1

	if GiftsService.CheckGift("Fast_Mags") then
		reloadTime *= 1.2
	end

	reloadTime *= 1 + (0.05 * module.purity)

	local reloadAnimationName = ""

	if currentAmmo <= 0 then
		if workspace:GetAttribute("CleanseAndRepent_Tier") >= 3 then
			reloadAnimationName = "ForgedArmsReloadOut"
		else
			reloadAnimationName = "ReloadOut"
		end
	else
		if workspace:GetAttribute("CleanseAndRepent_Tier") >= 3 then
			reloadAnimationName = "ForgedArmsReload"
		else
			reloadAnimationName = "Reload"
		end
	end

	local reloadAnimation: AnimationTrack = animationService:playAnimation(
		viewmodel.Model,
		reloadAnimationName,
		Enum.AnimationPriority.Action3.Value,
		false,
		0,
		1,
		reloadTime
	)
	UIService.doUiAction("HUD", "reload", reloadAnimation.Length / reloadTime)

	reloadAnimation.Stopped:Wait()

	if module.currentWeapon then
		return
	end

	if
		GiftsService.CheckGift("Righteous_Motion")
		and workspace:GetAttribute("Righteous_Motion") >= 1
		and currentAmmo <= 0
	then
		DashController.fillDashes()
	end

	module.purity = math.max(module.purity - 1, 0)

	UIService.doUiAction("HUD", "reload", 0)
	module.UpdateAmmo(module.defaultMagSize + addPurity(module.defaultMagSize))

	module.UpdateSlot()
end

local function EquipDefault(ignoreAmmo)
	module.CloseDeadBolt()
	UIService.doUiAction("HUD", "hideReload")

	animationService:stopAnimation(viewmodel.Model, "Equip", 0)
	animationService:playAnimation(viewmodel.Model, "DefaultIdle", Enum.AnimationPriority.Core.Value, false, 0)

	animationService:playAnimation(viewmodel.Model, "DefaultEquip", Enum.AnimationPriority.Action3.Value, false, 0)

	UIService.doUiAction("HUD", "SetCrosshair", crosshairs.Default, true)

	if not defaultWeapon then
		if workspace:GetAttribute("CleanseAndRepent_Tier") >= 3 then
			defaultWeapon = assets.Models["Forged Arms"]:Clone()
		else
			defaultWeapon = assets.Models.CleanseAndRepent:Clone()
		end

		defaultWeapon.Name = "Default"

		viewmodel.Model.LeftGrip.LeftGun.Part1 = defaultWeapon.Left.GripLeft
		viewmodel.Model.RightGrip.RightGun.Part1 = defaultWeapon.Right.Grip
	end

	defaultWeapon.Parent = viewmodel.Model

	if GiftsService.CheckGift("Dead_Bolt") then
		UIService.doUiAction("HUD", "AssignDeadbolt", defaultWeapon)
	end

	if ignoreAmmo then
		task.defer(function()
			if currentAmmo <= 0 then
				ReloadDefault()
			end
		end)

		return
	end

	module.UpdateAmmo(module.defaultMagSize + addPurity(module.defaultMagSize))
	signals.WeaponEquipped:Fire("Cleanse & Repent")

	if ComboService.ComboTimer.IsPaused then
		ComboService.ComboTimer:Resume("Chronos")
		ComboService.RestartTimer()
	end
end

local function Recoil(recoilVector, randomVector, magnitude, speed)
	local randomizedVector = Vector3.new(
		rng:NextNumber(recoilVector.X + -randomVector.X, recoilVector.X + randomVector.X) * 100,
		rng:NextNumber(recoilVector.Y + -randomVector.Y, recoilVector.Y + randomVector.Y) * 100,
		rng:NextNumber(recoilVector.Z + -randomVector.Z, recoilVector.Z + randomVector.Z) * 100
	) * magnitude

	recoilSpring.Speed = 30 * speed

	recoilSpring:Impulse(randomizedVector)
end

local function showMuzzleFlash(flashPart, offset)
	if not offset then
		offset = CFrame.new()
	end

	for _, effect in ipairs(flashPart:GetChildren()) do
		if not string.match(effect.Name, "FireEffect") then
			continue
		end
		effect:Emit(5)
	end

	flashPart.FireLight.Enabled = true
	task.delay(0.05, function()
		if not flashPart.Parent then
			return
		end
		flashPart.FireLight.Enabled = false
	end)

	if module.currentWeapon ~= nil then
		return
	end

	local partClone = assets.Effects.smokePart:Clone()
	partClone.Parent = workspace.Ignore
	partClone.CFrame = flashPart.CFrame * offset
	partClone.Hit.Position = Vector3.new(0, 0, -100)
	partClone.Beam.Enabled = true

	task.spawn(function()
		for i = 0.9, 1, 0.01 do
			task.wait(0.05)
			partClone.Beam.Transparency = NumberSequence.new(i)
		end
		partClone:Destroy()
	end)
end

local function completeReload(magSize)
	task.spawn(function()
		for i = 1, 0, -0.1 do
			task.wait()
			viewmodel:UpdateOffset("ReloadOffset", CFrame.new(i, -i * 3, i))
		end
	end)

	assets.Sounds.Reload:Stop()
	module.weaponData.HasReloaded = true

	local ammoToSet = magSize

	if GiftsService.CheckGift("Hoarder") then
		ammoToSet += magSize * 0.25
	end

	if GiftsService.CheckGift("War_Drums") then
		ammoToSet += magSize * 0.75
	end

	-- if GiftsService.CheckGift("Red") then
	-- 	ammoToSet -= magSize * 0.9
	-- end

	module.UpdateAmmo(ammoToSet)
	module.UpdateSlot()

	acts:removeAct("Reloading")
end

DashController.OnLastDashUsed:Connect(function()
	if GiftsService.CheckGift("Righteous_Motion") and workspace:GetAttribute("Righteous_Motion") >= 2 then
		animationService:stopAnimation(viewmodel.Model, "Reload", 0)
	end
end)

local function reload(infiniteReloads)
	if acts:checkAct("Throwing", "Reloading") or not module.currentWeapon then
		return
	end

	if module.weaponData.HasReloaded and not infiniteReloads then
		return
	end

	acts:createAct("Reloading")

	UIService.doUiAction("HUD", "ToggleReloadPrompt", false)

	local defWeapon = assets.Models.Weapons:FindFirstChild(module.currentWeapon.Name)
	local defWeaponData = require(defWeapon.Data)
	local magSize = defWeaponData.Ammo

	local reloadMult = GiftsService.CheckGift("Fast_Mags") and 1.2 or 1
	local reloadTime = (magSize * 0.1) / reloadMult

	local reloadSound: Sound = assets.Sounds.Reload

	---reloadSound.PlaybackSpeed = reloadSound.TimeLength / reloadTime
	reloadSound:Play()

	task.spawn(function()
		for i = 0, 1, 0.1 do
			task.wait()
			viewmodel:UpdateOffset("ReloadOffset", CFrame.new(i, -i * 3, i))
		end
	end)

	UIService.doUiAction("HUD", "reload", reloadTime)

	weaponReloadTimer.WaitTime = reloadTime
	weaponReloadTimer.Function = completeReload
	weaponReloadTimer.Parameters = { magSize }

	weaponReloadTimer:Run()

	return true
end

local function checkDeadshot()
	if not GiftsService.CheckGift("Deadshot") or not ChanceService.checkChance(10, true) then
		return 0
	end
	return 1
end

local function showDeadshot(position)
	local newEffect = assets.Effects.Deadshot:Clone()
	newEffect.Parent = workspace
	Debris:AddItem(newEffect, 1)

	newEffect.Position = position
	newEffect.UI.Enabled = true

	UiAnimationService.PlayAnimation(newEffect.UI.Frame, 0.05, false, true)
end

local function showMeatgrinder(parent)
	local newEffect = assets.Effects.Meatgrinder:Clone()
	newEffect.Parent = parent
	Debris:AddItem(newEffect, 1.5)

	UiAnimationService.PlayAnimation(newEffect.Frame, 0.05, false, true)
end

local function dropAmmo(position)
	if
		not module.currentWeapon
		or not GiftsService.CheckGift("Scavenger")
		or not ChanceService.checkChance(10, true)
	then
		return
	end

	local ammoDrop = dropService.CreateDrop(position, "Ammo")
	UiAnimationService.PlayAnimation(ammoDrop.UI.Frame, 0.045, true)
end

local function dropLuck(position)
	if not module.currentWeapon or not GiftsService.CheckGift("Field_Clover") or not ChanceService.checkChance(10) then
		return
	end

	dropService.CreateDrop(position, "Luck")
end

local function dropCleaver(position)
	if not GiftsService.CheckGift("Why did I take this?") or not ChanceService.checkChance(10) then
		return
	end

	dropService.CreateDrop(position, "Cleaver")
end

local function dropCard(position)
	local baseDropChance = 10
	local jokerChance = 1
	local cards = {
		"Ace_of_Hearts",
		"Ace_of_Diamonds",
		"Ace_of_Clubs",
		"Ace_of_Spades",
		"King_of_Hearts",
		"King_of_Diamonds",
		"King_of_Clubs",
		"King_of_Spades",
		"Queen_of_Hearts",
		"Queen_of_Diamonds",
		"Queen_of_Clubs",
		"Queen_of_Spades",
		"Jack_of_Hearts",
		"Jack_of_Diamonds",
		"Jack_of_Clubs",
		"Jack_of_Spades",
		"10_of_Hearts",
		"10_of_Diamonds",
		"10_of_Clubs",
		"10_of_Spades",
	}

	for _, card in pairs(cards) do
		local chance = 0
		if GiftsService.CheckGift(card) then
			chance = baseDropChance
		end

		if GiftsService.CheckGift("Joker") then
			chance += jokerChance
		end

		if chance > 0 and ChanceService.checkChance(chance) then
			local gift = Gifts.Upgrades[card] or Gifts.Perks[card]
			local cardDrop = dropService.CreateDrop(position, "Card")
			cardDrop:SetAttribute("Value", card)
			cardDrop.UI.Icon.Image = gift.Icon
		end
	end
end

local function addToCombo(amount)
	ComboService.AddToCombo(amount)
end

local function findHumanoid(subject)
	local model = subject

	if not subject:IsA("Model") then
		model = subject:FindFirstAncestorOfClass("Model")
	end

	if not model then
		return
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")

	if not humanoid then
		return
	end

	return humanoid, model
end

local function activateOvercharge()
	acts:createAct("OverchargeActive")

	local overchargeEffect: ColorCorrectionEffect = Lighting.Overcharge

	local ti = TweenInfo.new(0.5, Enum.EasingStyle.Quart)
	local ti_0 = TweenInfo.new(0.25, Enum.EasingStyle.Linear)

	overchargeEffect.Brightness = 0
	overchargeEffect.Contrast = 0
	overchargeEffect.Saturation = 0
	overchargeEffect.TintColor = Color3.new(1, 1, 1)

	util.tween(
		overchargeEffect,
		ti,
		{ Brightness = 0.8, Contrast = 2, Saturation = -1, TintColor = Color3.fromRGB(255, 185, 85) }
	)

	task.spawn(function()
		repeat
			overchargeValue.Value -= 1
			UIService.doUiAction("HUD", "UpdateOvercharge", overchargeValue.Value / MAX_OVERCHARGE)
			task.wait(OVERCHARGE_TIME / MAX_OVERCHARGE)
		until overchargeValue.Value == 0

		acts:removeAct("OverchargeActive")

		util.tween(
			overchargeEffect,
			ti_0,
			{ Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }
		)
	end)
end

local function addToOvercharge(amount)
	if overchargeValue.Value >= MAX_OVERCHARGE or overchargeDebounce or acts:checkAct("OverchargeActive") then
		return
	end

	overchargeValue.Value += amount
	overchargeDebounce = true

	UIService.doUiAction("HUD", "UpdateOvercharge", overchargeValue.Value / MAX_OVERCHARGE)

	task.delay(0.01, function()
		overchargeDebounce = false
	end)
end

local function addToConsecutive(hit)
	if not hit or not GiftsService.CheckGift("Boring_Bullets") then
		consecutiveHits = 0
	else
		consecutiveHits += 1
	end

	if
		not overchargeDebounce
		and hit
		and GiftsService.CheckGift("Overcharge")
		and not acts:checkAct("OverchargeActive")
	then
		-- make pistol exlusive

		if not module.currentWeapon or module.weaponData.Type == "Pistol" then
			addToOvercharge(1)
		else
			if overchargeValue.Value >= MAX_OVERCHARGE then
				activateOvercharge()
			end
		end
	end

	UIService.doUiAction("HUD", "UpdateGiftProgress", "Overcharge", overchargeValue.Value / MAX_OVERCHARGE)
	UIService.doUiAction("HUD", "UpdateGiftProgress", "Boring_Bullets", consecutiveHits / 10)
end

local function createFakeWeakpoint(subject, part, position)
	if part:IsA("Model") then
		part = part:FindFirstChildOfClass("Part")
	end

	for _, partInSubject in ipairs(subject:GetChildren()) do
		if partInSubject.Name ~= "Weakspot" then
			continue
		end

		if partInSubject:HasTag("OpenWound") then
			return
		end
	end

	UIService.doUiAction("HUD", "ActivateGift", "Open_Wounds")
	local newWeakpoint = assets.Models.Weakspot:Clone()

	newWeakpoint.Parent = subject
	newWeakpoint.Position = position
	newWeakpoint.CFrame = CFrame.lookAt(newWeakpoint.Position, player.Character:GetPivot().Position)
	newWeakpoint.CFrame *= CFrame.new(0, 0, -0.5)

	newWeakpoint:AddTag("OpenWound")

	local newWeld = Instance.new("WeldConstraint")
	newWeld.Parent = newWeakpoint
	newWeld.Part0 = part
	newWeld.Part1 = newWeakpoint
end

local function awardKill(model: Model, position)
	if model and model:HasTag("Npc") then
		addToCombo(1)
	else
		ComboService.RestartTimer()
	end

	signals.AddEntry:Fire(model.Name)

	if
		GiftsService.CheckGift("Returned_Change")
		and string.match(model.Name, "Vending Machine")
		and ChanceService.checkChance(10, true)
	then
		soulsService.DropSoul(position, 1000)
		UIService.doUiAction("HUD", "ActivateGift", "Returned_Change")
	end

	local QHStacks = GiftsService.CheckCardStack("Queen_of_Hearts")
	if QHStacks > 0 then
		UIService.doUiAction("HUD", "ShowInvincible", QHStacks * 0.25)
		net:RemoteEvent("SetInvincible"):FireServer("Queen_of_Hearts", QHStacks * 0.25)
	end

	local humanoid = findHumanoid(model)

	if not humanoid or humanoid:HasTag("Souless") then
		return
	end

	dropAmmo(position)
	dropLuck(position)
	dropCard(position)
	dropCleaver(position)

	if
		GiftsService.CheckGift("Aggressive_Forgery")
		and ComboService.CurrentCombo >= 5
		and ChanceService.checkChance(10, true)
	then
		dropService.CreateDrop(position, "Armor")
		UIService.doUiAction("HUD", "ActivateGift", "Aggressive_Forgery")
	end

	local droppedFunValue = model:GetAttribute("FunValue")
	if droppedFunValue and not workspace:GetAttribute("IsLapping") then
		for i = 1, math.random(droppedFunValue.Min, droppedFunValue.Max) do
			dropService.CreateDrop(position, "FunBucks")
		end
	end

	if
		GiftsService.CheckGift("Uber_Charge")
		and model:GetAttribute("Electricity")
		and ChanceService.checkChance(25, true)
	then
		dropService.CreateDrop(position, "Armor")
		UIService.doUiAction("HUD", "ActivateGift", "Uber_Charge")
	end

	if model:GetAttribute("Soul") then
		if GiftsService.CheckGift("Burnt_Pizza") and ChanceService.checkChance(5, true) then
			soulsService.DropSoul(position, 1000)
			UIService.doUiAction("HUD", "ActivateGift", "Burnt_Pizza")
		end

		if GiftsService.CheckGift("Lucky_Lemon") then
			ChanceService.luckyFiveStacks = math.min(ChanceService.luckyFiveStacks + 1, 5)
			UIService.doUiAction("HUD", "ActivateGift", "Lucky_Lemon")
		end
	end

	if GiftsService.CheckGift("Barrel_Hunt") and ChanceService.checkChance(5, true) then
		net:RemoteEvent("SpawnEnemy"):FireServer("ExplosiveBarrel", position)
		UIService.doUiAction("HUD", "ActivateGift", "Barrel_Hunt")
	end

	if GiftsService.CheckGift("Lootr") and ChanceService.checkChance(5, true) then
		net:RemoteEvent("SpawnWeapon"):FireServer(position)
		UIService.doUiAction("HUD", "ActivateGift", "Lootr")
	end

	local ASStack = GiftsService.CheckCardStack("Ace_of_Spades")
	if ASStack > 0 then
		local snd = util.PlaySound(assets.Sounds.RCoinsSmall, script, 0.05)
		snd.Volume = 0.5
		snd.PlaybackSpeed += 0.2
		net:RemoteEvent("SetCoins"):FireServer(workspace:GetAttribute("TotalScore") + (ASStack * 5))
	end

	for _ = 1, GiftsService.CheckCardStack("Jack_of_Hearts") do
		if ChanceService.checkChance(5, true) then
			net:RemoteEvent("Damage"):FireServer(player.Character, -1)
		end
	end
end

local function checkImmunity(subject, source)
	local immunityString = subject:GetAttribute("Immunity")

	if not immunityString then
		return false
	end

	local immunities = string.split(immunityString, ",")
	for _, immunity in ipairs(immunities) do
		if immunity == source then
			return true
		end

		local sourceIsWeapon = assets.Models.Weapons:FindFirstChild(source)

		if not sourceIsWeapon then
			if source == "Default" then
				if immunity == "Pistol" then
					return true
				end
			end

			continue
		end

		local sourceData = require(sourceIsWeapon.Data)

		if immunity == sourceData.Type then
			return true
		end

		if immunity == sourceData.Effect then
			return true
		end
	end
end

function module.getCritChance(source: string?, chanceToAdd: number?, weaponTypeOverride: string?)
	local chance = 0
	if not chanceToAdd then
		chanceToAdd = 0
	end

	if module.currentWeapon and source == module.currentWeapon.Name then
		chance = module.critChances[module.weaponData.Type] + chanceToAdd
	elseif source == "Default" then
		chance = module.critChances.Pistol + chanceToAdd
		chance += addPurity(chance)
	elseif weaponTypeOverride then
		chance = module.critChances[weaponTypeOverride] + chanceToAdd
	end

	local critTimer = Timer:getTimer("BrickHookCritChance")
	if critTimer and critTimer.IsRunning then
		chance += 10
	end

	if workspace:GetAttribute("Overcharge") == 2 and acts:checkAct("OverchargeActive") then
		chance += 35
	end

	chance += GiftsService.CheckCardStack("10_of_Diamonds") * 2

	return chance
end

local function checkChainSub(a)
	return not a or not a.Parent or a.Humanoid.Health == 0
end

local function assignDaisyChain(subject: Model)
	subject = subject:IsA("Model") and subject or subject:FindFirstAncestorOfClass("Model")

	if subject.Name == "UpgradeRack" or subject.Name == "UpgradeUnit" then -- Don't fuck with upgrade units
		return
	end

	if checkChainSub(daisySubject_A) then
		daisySubject_A = subject
	elseif checkChainSub(daisySubject_B) and subject ~= daisySubject_A then
		daisySubject_B = subject
	else
		return
	end

	local beam = workspace.DaisyBeam

	if not subject.PrimaryPart then
		return
	end
	local attachment = subject.PrimaryPart:FindFirstChild("RootAttachment")
		or subject.PrimaryPart:FindFirstChildOfClass("Attachment")
	if not attachment then
		return
	end

	if not beam.Attachment0 then
		beam.Attachment0 = attachment
	elseif not beam.Attachment1 then
		beam.Attachment1 = attachment
	end
end

function module.dealDamage(cframe, subject, damage, source, element, chanceOverride, critChanceAddition, isHeadshot)
	if not subject or Players:GetPlayerFromCharacter(subject) then
		return
	end

	local humanoid, model = findHumanoid(subject)

	if DestructableService.DetectObject(subject) then
		DestructableService.DestroyObject(subject)
		ComboService.RestartTimer()
		UIService.doUiAction("HUD", "ShowHit")
	end

	if not humanoid then
		return
	end

	local isVendingMachine = string.match(model.Name, "Vending Machine")
	if isVendingMachine then
		if source ~= "ThrownWeapon" then
			return
		end

		module.HasHitMachine = true
	end

	if GiftsService.CheckGift("Glass Cannon") then
		damage += 2
	end

	if GiftsService.CheckGift("Strong_Arm") and source == "ThrownWeapon" then
		damage += 1
	end

	if
		GiftsService.CheckGift("Open_Wounds")
		and ChanceService.checkChance(10, true)
		and not isVendingMachine
		and model.Name ~= "UpgradeUnit"
	then
		createFakeWeakpoint(model, subject, cframe.Position)
	end

	if GiftsService.CheckGift("Acumen") and source == "Parry" then
		module.UpdateAmmo(currentAmmo + 1)
	end

	if GiftsService.CheckGift("Meat_Grinder") and source == "Parry" then
		local part = subject:FindFirstChild("Head") or subject
		showMeatgrinder(part)
		local position = part:GetPivot()

		task.delay(0.5, function()
			local dbs = util.PlaySound(assets.Sounds.DeadBoltAim, script)
			dbs.Volume += 2
			dbs.PlaybackSpeed -= 0.3
		end)

		task.delay(0.75, function()
			local boltSound = util.PlaySound(assets.Sounds.DeadBolt, script, 0.05)
			boltSound.Volume -= 0.2
			boltSound.PlaybackSpeed += 0.25

			local origin = CFrame.lookAt((position * CFrame.new(0, 0, -1)).Position, position.Position)

			projectileService.createFromPreset(origin, 0, "MeatGrinderSnipe", 1, {}, player, "Meat_Grinder")
		end)
	end

	if GiftsService.CheckGift("Fury") and humanoid.MaxHealth > 50 and ChanceService.checkChance(50, true) then
		damage += 1
	end

	local weakspotDamage = WeakspotService.doWeakspotHit(subject)
	local isImmune = checkImmunity(model, source)

	if weakspotDamage > 0 then
		if GiftsService.CheckGift("Refined_Marksman") then
			UIService.doUiAction("HUD", "ActivateGift", "Refined_Marksman")
			UIService.doUiAction("HUD", "CooldownGift", "Refined_Marksman", 1)
			increaseFireRate:Run()
			increaseFireRate:Reset()
		end
		ComboService.RestartTimer()
	end

	if isImmune and humanoid.Health > 0 and (weakspotDamage == 0 or model:HasTag("FullImmunity")) then
		UIService.doUiAction("HUD", "ShowImmune")
		return
	end

	local siuDamage = 0
	if source ~= lastDamageSource and GiftsService.CheckGift("Switch_It_Up") then
		UIService.doUiAction("HUD", "ActivateGift", "Switch_It_Up")
		siuDamage = 1
	end

	if
		source == "Punch"
		and module.currentWeapon
		and module.currentWeapon.Name == "Wrath Guard"
		and model:GetAttribute("Fire")
	then
		UiAnimationService.PlayAnimation(dropService.CreateDrop(cframe.Position, "Ammo").UI.Frame, 0.045, true)
	end

	if model:GetAttribute("Soul") and GiftsService.CheckGift("Soul Caliber") then
		damage += 5
	end

	local critMult = 1
	if ChanceService.checkChance(module.getCritChance(source, critChanceAddition), true) then
		critMult = 2
		util.PlaySound(assets.Sounds.Crit, script, 0.05)
		if isHeadshot then
			util.PlaySound(assets.Sounds.Headshot, script, 0.05)
		end

		if workspace:GetAttribute("Overcharge") == 3 then
			overchargeValue.Value = math.min(overchargeValue.Value + 2, MAX_OVERCHARGE)
			UIService.doUiAction("HUD", "UpdateOvercharge", overchargeValue.Value / MAX_OVERCHARGE)
		elseif workspace:GetAttribute("Overcharge") == 2 and acts:checkAct("OverchargeActive") then
			module.AddAmmo(1)
		end

		local QCStack = GiftsService.CheckCardStack("Queen_of_Clubs")
		if QCStack > 0 then
			ChanceService.UpdateLuckModifier("Queen_of_Clubs", QCStack * 10)
			Timer.delay(1, function()
				ChanceService.RemoveLuckModifier("Queen_of_Clubs")
			end)
		end

		local QDStack = GiftsService.CheckCardStack("Queen_of_Diamonds")

		if QDStack > 0 then
			explosionService.createExplosion(
				cframe.Position,
				QDStack * 10,
				QDStack,
				player,
				Color3.new(1, 1, 1),
				"Queen_Of_Diamonds"
			)
		end
	end

	local deadshotDamage = checkDeadshot()
	local boringDamage = consecutiveHits >= 10 and 1 or 0
	local subjectPosition = subject:GetPivot().Position

	local totalDamage = damage
		+ deadshotDamage
		+ weakspotDamage
		+ boringDamage
		+ siuDamage
		+ GiftsService.CheckCardStack("Ace_of_Diamonds")

	lastDamageSource = source

	totalDamage *= critMult

	if weakspotDamage > 0 and source == "50 Regret" then
		totalDamage *= 2
	end

	if isVendingMachine then
		totalDamage = 1
	end

	task.spawn(function()
		if not humanoid:HasTag("Souless") then
			BloodEffects.createSplatter(cframe)
			BloodEffects.bloodSploof(cframe, cframe.Position)
		end

		if deadshotDamage > 0 then
			showDeadshot(subjectPosition)
		end

		if humanoid.Health > 0 then
			UIService.doUiAction("HUD", "ShowHit", critMult > 1)

			if GiftsService.CheckGift("Scathed_Syphon") and subject:GetAttribute("Soul") then
				net:RemoteEvent("Damage"):FireServer(player.Character, -1)
				UIService.doUiAction("HUD", "ActivateGift", "Scathed_Syphon")
			end
		end

		if element and ChanceService.checkChance(chanceOverride or 50, true) then
			codexService.AddEntry("Elements")

			if GiftsService.CheckGift("Freeze_Heaven") and ChanceService.checkChance(10, true) then
				net:RemoteEvent("Damage"):FireServer(model, 0, "Ice")
			end
		else
			element = nil
		end

		local sourceIsWeapon = module.currentWeapon and source == module.currentWeapon.Name
			or source == "Default"
			or source == "Ricoshot"

		if GiftsService.CheckGift("Burn_Hell") and ChanceService.checkChance(10, true) then
			if not sourceIsWeapon and source ~= "ThrownWeapon" then
				net:RemoteEvent("Damage"):FireServer(model, 0, "Fire")

				if GiftsService.CheckGift("Freeze_Heaven") and ChanceService.checkChance(10, true) then
					net:RemoteEvent("Damage"):FireServer(model, 0, "Ice")
				end
			end
		end

		if workspace:GetAttribute("Overcharge") >= 1 then
			if not sourceIsWeapon and source ~= "ThrownWeapon" then
				addToOvercharge(1)
			end
		end

		if
			sourceIsWeapon
			and module.weaponData
			and module.weaponData["FireChance"]
			and module.weaponData.FireChance ~= 0
			and ChanceService.checkChance(module.weaponData.FireChance, true)
		then
			net:RemoteEvent("Damage"):FireServer(model, 0, "Fire")
		end

		if
			sourceIsWeapon
			and module.weaponData
			and module.weaponData["ElectricChance"]
			and module.weaponData.ElectricChance ~= 0
			and ChanceService.checkChance(module.weaponData.ElectricChance, true)
		then
			net:RemoteEvent("Damage"):FireServer(model, 0, "Electricity")
		end

		if
			sourceIsWeapon
			and module.weaponData
			and module.weaponData["StunChance"]
			and module.weaponData.StunChance ~= 0
			and ChanceService.checkChance(module.weaponData.StunChance, true)
		then
			net:RemoteEvent("Damage"):FireServer(model, 0, "Stun")
		end

		if
			sourceIsWeapon
			and module.weaponData
			and module.weaponData["StunChance"]
			and module.weaponData.StunChance ~= 0
			and ChanceService.checkChance(module.weaponData.StunChance, true)
		then
			net:RemoteEvent("Damage"):FireServer(model, 0, "Stun")
		end

		if sourceIsWeapon and source == "Trident" and subject:GetAttribute("Stun") then
			totalDamage *= 3
		end

		if wallrunning.onWall and ChanceService.checkChance(50, true) then
			ComboService.RestartTimer()
		end

		local serverHumanoid, preHealth, postHealth = net:RemoteFunction("Damage")
			:InvokeServer(model, totalDamage, element)

		if not serverHumanoid then
			return
		end

		createDamageNumber(model, totalDamage)
		if preHealth > 0 and postHealth <= 0 then -- kill awarded
			awardKill(model, subjectPosition)
		end
	end)

	if GiftsService.CheckGift("Gambler's_Fallacy") then
		ChanceService.repetitionLuck = math.clamp(ChanceService.repetitionLuck + 1, 0, 40)
		UIService.doUiAction("HUD", "UpdateGiftProgress", "Gambler's_Fallacy", ChanceService.repetitionLuck / 40)
	end

	if GiftsService.CheckGift("Life_Steal") and ChanceService.checkChance(20, true) and critMult > 1 then
		net:RemoteEvent("Damage"):FireServer(player.Character, -1)
		UIService.doUiAction("HUD", "ActivateGift", "Life_Steal")
	end

	if source ~= "DaisyChain" and GiftsService.CheckGift("Daisy_Chain") and not isVendingMachine then
		assignDaisyChain(model)

		if model == daisySubject_A and daisySubject_B then
			module.dealDamage(
				cframe,
				daisySubject_B,
				damage,
				"DaisyChain",
				"Electricity",
				chanceOverride,
				critChanceAddition
			)
		elseif model == daisySubject_B and daisySubject_A then
			module.dealDamage(
				cframe,
				daisySubject_A,
				damage,
				"DaisyChain",
				"Electricity",
				chanceOverride,
				critChanceAddition
			)
		end
	end

	for _ = 1, GiftsService.CheckCardStack("King_of_Hearts") do
		if ChanceService.checkChance(totalDamage, true) then
			net:RemoteEvent("Damage"):FireServer(player.Character, -1)
		end
	end

	if GiftsService.CheckGift("Leach") then
		net:RemoteEvent("Damage"):FireServer(player.Character, -totalDamage)
	end

	return humanoid, subject, totalDamage
end

local function HitPart(rayResult)
	if not rayResult then
		return
	end

	local newHitEffect = util.callFromCache(assets.Effects.BulletHole)
	util.addToCache(newHitEffect, 3)

	newHitEffect.Hole.Transparency = 0
	newHitEffect.Parent = workspace

	newHitEffect.CFrame = CFrame.new(rayResult.Position, rayResult.Position + (rayResult["Normal"] or Vector3.zero))
	newHitEffect.CFrame *= CFrame.Angles(math.rad(-90), 0, 0)

	for _, p in ipairs(newHitEffect:GetChildren()) do
		if not p:IsA("ParticleEmitter") then
			continue
		end
		p:Emit(8)
	end

	task.delay(1.5, function()
		for i = 0, 1, 0.1 do
			task.wait(0.1)
			newHitEffect.Hole.Transparency = i
		end
	end)

	return newHitEffect
end

local function placeHitEffect(position)
	local newEffect = assets.Effects.HitEffect:Clone()
	newEffect.Parent = workspace.Ignore
	newEffect.Position = position

	for _, v in ipairs(newEffect:GetChildren()) do
		v:Emit(8)
	end

	Debris:AddItem(newEffect, 0.5) -- Change
end

local function dealGibDamage(subject)
	if not GiftsService.CheckGift("Guts_And_Gas") and not GiftsService.CheckGift("Red_Eyes") or not subject then
		return
	end

	for _, enemy: Model in ipairs(CollectionService:GetTagged("Enemy")) do
		if enemy == subject then
			continue
		end

		local enemyCFrame = enemy:GetPivot()
		local enemyPosition = enemyCFrame.Position
		local subjectPosition = subject:GetPivot().Position
		local distance = (enemyPosition - subjectPosition).Magnitude

		if distance > 15 then
			continue
		end

		if GiftsService.CheckGift("Guts_And_Gas") then
			module.dealDamage(enemyCFrame, enemy, 1, "Guts and Gas")
			UIService.doUiAction("HUD", "ActivateGift", "Guts_And_Gas")
		end

		if GiftsService.CheckGift("Red_Eyes") then
			net:RemoteEvent("BlindEnemy"):FireServer(enemy)
			UIService.doUiAction("HUD", "ActivateGift", "Red_Eyes")
		end
	end
end

local function checkForGibs()
	for humanoid, data in pairs(hitHumanoids) do
		if module.weaponData and (module.weaponData.AntiGib and not GiftsService.CheckGift("Subhuman")) then
			break
		end

		if humanoid:HasTag("Souless") then
			continue
		end

		if humanoid.MaxHealth - data.Damage > -3 then
			continue
		end

		BloodEffects.gibEnemy(data.Model)
		dealGibDamage(humanoid.Parent)
		playVoiceLine()
	end
end

local function addToGib(humanoid, subject, damage)
	if not humanoid then
		return
	end

	if not hitHumanoids[humanoid] then
		hitHumanoids[humanoid] = { Model = subject, Damage = 0 }
	end

	hitHumanoids[humanoid].Damage += damage
end

local function getRecoilNumber(): number?
	local recoil = {
		RecoilVector = Vector3.new(-1.75, 0.3, 0),
		RandomVector = Vector3.new(0.2, 0.1, 4),
		Magnitude = workspace:GetAttribute("CleanseAndRepent_Tier") >= 1 and 0.75 or 1,
		Speed = 0.75,
	}
	if module.currentWeapon then
		recoil = module.weaponData.Recoil
	end
	return (recoil.RecoilVector.Magnitude * recoil.Magnitude) / (recoil.Speed / 2)
end

function module.FireRaycast(spread, distance, direction)
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = { camera, player.Character }
	raycastParams.CollisionGroup = "Bullet"

	local offset = CFrame.Angles(util.randomAngle(spread), util.randomAngle(spread), util.randomAngle(spread))
	local cf = camera.CFrame * offset

	local origin = camera.CFrame.Position
	direction = direction or cf.LookVector * distance

	local raycast = workspace:Raycast(origin, direction, raycastParams)

	if
		not raycast
		or (not util.checkForHumanoid(raycast.Instance) and not DestructableService.DetectObject(raycast.Instance))
	then
		raycast = workspace:Spherecast(origin, 1.5, direction, raycastParams)
	end

	return raycast, offset
end

function module.FireHitbox(size, cframe)
	local character = player.Character

	local hitboxResult = workspace:GetPartBoundsInBox(cframe, size)

	local targetsHit = {}
	for _, part in ipairs(hitboxResult) do
		local target, model = util.checkForHumanoid(part)
		if not target or model == character or table.find(targetsHit, target) or part:FindFirstAncestor("Camera") then
			continue
		end

		local raycast = module.FireRaycast(0, 0, model:GetPivot().Position - camera.CFrame.Position)

		return raycast
	end
end

local function createKnockback(mult)
	local character = player.Character
	if not character or workspace:GetAttribute("Master_Scouting") ~= 3 then
		return
	end

	character.PrimaryPart.AssemblyLinearVelocity += (camera.CFrame.LookVector * (-2 * mult)) + Vector3.new(
		0,
		mult / 2,
		0
	)
	airController.change()
end

function module.FireProjectile(projectileType, spread, damage, bulletIndex, element, offsetOverride, source)
	local subjectCFrame = camera.CFrame
	local offset = Vector3.zero

	if module.currentWeapon and module.currentWeapon:FindFirstChild("FirePart") then
		offset = subjectCFrame:VectorToObjectSpace(module.currentWeapon.FirePart.Position - subjectCFrame.Position)
	end

	if offsetOverride then
		offset = subjectCFrame:VectorToObjectSpace(offsetOverride - subjectCFrame.Position)
	end

	local origin = (subjectCFrame * CFrame.new(offset))

	local rp = RaycastParams.new()
	rp.FilterDescendantsInstances = { camera, player.Character }

	local cast = workspace:Raycast(subjectCFrame.Position, subjectCFrame.LookVector * 500, rp)

	if cast then
		origin = CFrame.lookAt(origin.Position, cast.Position)
	else
		origin = CFrame.lookAt(origin.Position, (subjectCFrame * CFrame.new(0, 0, -500)).Position)
	end

	local locked = nil
	if module.weaponData.LockedOn then
		locked = module.weaponData.LockedOn[bulletIndex]
	end

	local info = { Locked = locked, Element = element }

	if module.weaponData["SplashDamage"] then
		info.SplashDamage = module.weaponData.SplashDamage
	end

	projectileService.createFromPreset(
		origin,
		spread,
		projectileType,
		damage,
		info,
		player,
		source or (module.currentWeapon and module.currentWeapon.Name) or "Default"
	)
end

function module.FireBullet(damage, spread, distance, result, source, element, chanceOverride, critChanceAddition)
	spread *= 1.2
	local spreadResult

	if not result then
		if typeof(distance) == "Vector3" then
			result = module.FireHitbox(distance, camera.CFrame * CFrame.new(0, 0, -distance.Z / 1.25))
		else
			result, spreadResult = module.FireRaycast(spread, distance)
		end
	end

	if not result then
		return nil, nil, nil, spreadResult
	end

	local isHeadshot = false
	if
		(result.Instance.Name == "Head" or result.Instance:HasTag("IsHead"))
		and not module.currentWeapon
		and workspace:GetAttribute("CleanseAndRepent_Tier") >= 3
	then
		isHeadshot = true
		critChanceAddition = critChanceAddition or 0
		critChanceAddition += 50
	end

	placeHitEffect(result.Position)

	local ricoObject, isWeapon = RicoshotService.checkRicoshot(result)
	local hitCframe = CFrame.new(result.Position) * camera.CFrame.Rotation

	local hitHumanoid, subject, damageResult, spreadResult

	if ricoObject then
		local hit = RicoshotService.doRicoshot(ricoObject, player.Character, result.Position)
		hitHumanoid, subject, damageResult, spreadResult = module.FireBullet(damage + 2, 0, 0, hit, "Ricoshot", element)
	end

	if
		module.currentWeapon
		and result
		and result.Instance:FindFirstAncestorOfClass("Model")
		and module.weaponData["RicochetChance"]
		and module.weaponData.RicochetChance ~= 0
		and ChanceService.checkChance(module.weaponData.RicochetChance, true)
	then
		local hit = RicoshotService.doRicoshot(
			result.Instance:FindFirstAncestorOfClass("Model"),
			player.Character,
			result.Position
		)
		hitHumanoid, subject, damageResult, spreadResult = module.FireBullet(damage, 0, 0, hit, "Ricoshot", element)
	end

	if isWeapon then
		ricoObject:SetAttribute("Health", ricoObject:GetAttribute("Health") - 1)

		if ricoObject:GetAttribute("Health") <= 0 then
			task.delay(0.05, function()
				ricoObject:Destroy()
			end)
		end

		return hitHumanoid, subject, damageResult, spreadResult
	end

	local hitHumanoid, subject, damageResult = module.dealDamage(
		hitCframe,
		result.Instance,
		damage,
		source,
		element,
		chanceOverride,
		critChanceAddition,
		isHeadshot
	)

	if not hitHumanoid then
		HitPart(result)
	end

	return hitHumanoid, subject, damageResult, spreadResult
end

projectileService.projectileHit:Connect(function(result, projectile)
	local hitHumanoid, subject, damageResult =
		module.FireBullet(projectile.Damage, 0, nil, result, projectile.Source, projectile.Info["Element"])

	addToConsecutive(hitHumanoid)

	if not hitHumanoid then
		return
	end

	addToGib(hitHumanoid, subject, damageResult)
	checkForGibs()
end)

local function fireDeadBolt(extraBullet, bulletDamage, weaponName, element)
	module.UpdateAmmo(currentAmmo - 1)

	onDeadBoltCooldown = true
	UIService.doUiAction("HUD", "CooldownDeadBolt", DEADBOLT_COOLDOWN)
	UIService.doUiAction("HUD", "ActivateGift", "Dead_Bolt")
	UIService.doUiAction("HUD", "CooldownGift", "Dead_Bolt", DEADBOLT_COOLDOWN)

	for _ = 1, extraBullet + 1 do
		local hitHumanoid, subject, damage =
			module.FireBullet(bulletDamage + 1, 0, 500, nil, weaponName, element, nil, 50)

		addToGib(hitHumanoid, subject, damage)
		addToConsecutive(hitHumanoid)
	end

	util.PlaySound(assets.Sounds.DeadBolt, script, 0.15)

	Recoil(Vector3.new(0, 2, 0), Vector3.new(0.5, 0, 0), 2, 0.5)

	Timer.delay(DEADBOLT_COOLDOWN, function()
		onDeadBoltCooldown = false
	end)
end

local function FireDefault(extraBullet)
	if deadBoltActive and onDeadBoltCooldown then
		return
	end

	local default = viewmodel.Model:FindFirstChild("Default")
	if not default then
		return
	end
	local bulletCount = 1 + extraBullet

	if currentAmmo <= 0 then
		task.wait()
		return
	end

	local damageAmount = math.floor(1 + (0.05 * module.purity))

	createKnockback(getRecoilNumber())

	if deadBoltActive then
		fireDeadBolt(extraBullet, damageAmount, "Default")
	else
		for _ = 1, bulletCount do
			local hitHumanoid, subject, damage, spreadResult =
				module.FireBullet(damageAmount, bulletCount - 1, 500, nil, "Default")

			addToGib(hitHumanoid, subject, damage)
			addToConsecutive(hitHumanoid)

			if defaultIndex == 0 then
				showMuzzleFlash(default.Right.FirePart, spreadResult)
			else
				showMuzzleFlash(default.Left.FirePart, spreadResult)
			end
		end
	end

	checkForGibs()

	module.UpdateAmmo(currentAmmo - 1)

	if workspace:GetAttribute("CleanseAndRepent_Tier") >= 3 then
		util.PlaySound(assets.Sounds.ForgedArmsFire, script, 0.15)
	else
		util.PlaySound(assets.Sounds.Fire, script, 0.15)
	end

	local recoilVector = Vector3.new(0, 0.3, 0)
	local recoilMagnitude = workspace:GetAttribute("CleanseAndRepent_Tier") >= 1 and 0.75 or 1

	recoilMagnitude /= 1 + (0.05 * module.purity)

	if defaultIndex == 0 then
		UIService.doUiAction("HUD", "PumpCrosshair")
		task.wait(0.03)
		animationService:playAnimation(
			viewmodel.Model,
			"FireRight",
			Enum.AnimationPriority.Action2.Value,
			false,
			0,
			2,
			1
		)

		if not deadBoltActive then
			Recoil(recoilVector + Vector3.new(-1.75), Vector3.new(0.2, 0.1, 4), recoilMagnitude, 0.75)
		end

		defaultIndex = 1
	else
		UIService.doUiAction("HUD", "PumpCrosshair", true)
		task.wait(0.03)
		animationService:playAnimation(
			viewmodel.Model,
			"FireLeft",
			Enum.AnimationPriority.Action2.Value,
			false,
			0,
			2,
			1
		)

		if not deadBoltActive then
			Recoil(recoilVector + Vector3.new(1.75), Vector3.new(0.2, 0.1, 4), recoilMagnitude, 0.75)
		end

		defaultIndex = 0
	end

	fireTimer.WaitTime = defaultFireRate

	if workspace:GetAttribute("CleanseAndRepent_Tier") >= 3 then
		fireTimer.WaitTime /= 1.25
	end
	if acts:checkAct("OverchargeActive") then
		fireTimer.WaitTime /= 1.5
	end

	fireTimer.WaitTime /= 1 + (0.05 * module.purity)

	if increaseFireRate.IsRunning then
		fireTimer.WaitTime /= 1.15
	end

	fireTimer:Run()
	fireTimer.OnEnded:Wait()

	if currentAmmo <= 0 then
		ReloadDefault()
	end
end

local function createISevenShieldEffect()
	if currentShields then
		return
	end

	iSevenBlocks = 0

	local ti = TweenInfo.new(0.25, Enum.EasingStyle.Exponential)

	local weaponModel = module.currentWeapon

	local leftShield = assets.Effects.ISLeftShield:Clone()
	local rightShield = assets.Effects.ISRightShield:Clone()

	currentShields = {
		left = leftShield,
		right = rightShield,
	}

	leftShield.Parent = weaponModel
	rightShield.Parent = weaponModel

	leftShield.CFrame = weaponModel.Grip.LeftShieldPoint.WorldCFrame
	rightShield.CFrame = weaponModel.Grip.RightShieldPoint.WorldCFrame

	local leftWeld = Instance.new("WeldConstraint")
	leftWeld.Parent = leftShield
	leftWeld.Part0 = weaponModel.Grip
	leftWeld.Part1 = leftShield

	local rightWeld = Instance.new("WeldConstraint")
	rightWeld.Parent = rightShield
	rightWeld.Part0 = weaponModel.Grip
	rightWeld.Part1 = rightShield

	leftShield.Size = Vector3.new(0.001, 3, 0.001)
	rightShield.Size = Vector3.new(0.001, 3, 0.001)

	leftShield.ActivateParticle.Enabled = true
	rightShield.ActivateParticle.Enabled = true

	util.tween(leftShield, ti, { Size = Vector3.new(3, 3, 0.001) }, false, function()
		leftShield.ActivateParticle.Enabled = false
	end)
	util.tween(rightShield, ti, { Size = Vector3.new(3, 3, 0.001) }, false, function()
		rightShield.ActivateParticle.Enabled = false
	end)

	util.tween(
		module.currentWeapon.Grip.LeftWing,
		ti,
		{ C1 = CFrame.new(0, 0, -0.4) * CFrame.Angles(0, math.rad(-75), 0) }
	)
	util.tween(
		module.currentWeapon.Grip.RightWing,
		ti,
		{ C1 = CFrame.new(0, 0, -0.4) * CFrame.Angles(0, math.rad(75), 0) }
	)

	util.PlaySound(assets.Sounds.ISevenActivate, script, 0.1)
end

local function destroyISevenShieldEffect()
	if not currentShields or not module.currentWeapon then
		return
	end
	local leftShield = currentShields.left
	local rightShield = currentShields.right

	currentShields = nil

	local ti = TweenInfo.new(0.1, Enum.EasingStyle.Linear)

	util.tween(leftShield, ti, { Size = Vector3.new(0.001, 3, 0.001) }, false, function()
		leftShield:Destroy()
	end)
	util.tween(rightShield, ti, { Size = Vector3.new(0.001, 3, 0.001) }, false, function()
		rightShield:Destroy()
	end)

	util.tween(module.currentWeapon.Grip.LeftWing, ti, { C1 = CFrame.new(0, 0, -0.4) })
	util.tween(module.currentWeapon.Grip.RightWing, ti, { C1 = CFrame.new(0, 0, -0.4) })

	util.PlaySound(assets.Sounds.ISevenDeactivate, script, 0.1)
end

local function LockOn()
	local lockAmnt = module.weaponData.LockAmount
	local lockTime = module.weaponData.LockIncrement

	if not module.weaponData["LockedOn"] then
		module.weaponData.LockedOn = {}
	end

	if not lockTimer or lockTimer.Connection or #module.weaponData.LockedOn >= lockAmnt then
		return
	end

	lockTimer.WaitTime = lockTime
	lockTimer.Function = function()
		local target = getObjectInCenter(player, module.weaponData.LockedOn)
		if not target then
			return
		end

		local newGui = assets.Gui.LockGui:Clone()
		newGui.Parent = target
		newGui.Enabled = true

		UiAnimationService.PlayAnimation(newGui.Frame, 0.045, false, true)

		if #module.weaponData.LockedOn == 0 then
			module.Block()
		end

		if module.currentWeapon and module.currentWeapon.Name == "I-Seven" and not ISevenBlock then
			ISevenBlock = true
			createISevenShieldEffect()
			net:RemoteEvent("SetBlocking"):FireServer(true)
		end

		table.insert(lockGuis, newGui)
		table.insert(module.weaponData.LockedOn, target)

		assets.Sounds.Lock.PlaybackSpeed = (#module.weaponData.LockedOn + 1) / 2
		assets.Sounds.Lock:Play()
	end

	lockTimer:Run()
end

local function grenadeLockOn()
	-- if not module.weaponData["LockedOn"] then
	-- 	grenadeLocks = {}
	-- end

	-- if not grenadeLockTimer or grenadeLockTimer.IsRunning or #grenadeLocks >= 3 or not canUseDamagePerk then
	-- 	return
	-- end

	if #grenadeLocks >= 3 or not canUseDamagePerk then
		return
	end

	--grenadeLockTimer.WaitTime = 0.15
	--grenadeLockTimer.Function = function()
	local target = getObjectInCenter(player, grenadeLocks)
	if not target then
		return
	end

	local newGui = assets.Gui.LockGui:Clone()
	newGui.Parent = target
	newGui.Enabled = true

	UiAnimationService.PlayAnimation(newGui.Frame, 0.045, false, true)

	table.insert(lockGuis, newGui)
	table.insert(grenadeLocks, target)

	assets.Sounds.Lock.PlaybackSpeed = (#grenadeLocks + 1) / 2
	assets.Sounds.Lock:Play()
	--end

	--grenadeLockTimer:Run()
end

function module.Fire()
	if deadBoltActive and onDeadBoltCooldown then
		return
	end

	hitHumanoids = {}

	for _, v in ipairs(lockGuis) do
		v:Destroy()
	end

	if ISevenBlock then
		ISevenBlock = false
		destroyISevenShieldEffect()
		net:RemoteEvent("SetBlocking"):FireServer(false)
	end

	lockTimer:Cancel()

	local extraBullet = 0

	if GiftsService.CheckGift("Loose_Cannon") and ChanceService.checkChance(5, true) then
		UIService.doUiAction("HUD", "ActivateGift", "Loose_Cannon")
		extraBullet = 1
	end

	for _ = 1, GiftsService.CheckCardStack("Jack_of_Diamonds") do
		if ChanceService.checkChance(2, true) then
			extraBullet += 1
		end
	end

	for _ = 1, GiftsService.CheckCardStack("King_of_Diamonds") do
		if ChanceService.checkChance(10, true) then
			module.FireProjectile("SmartPellet", 0, 1, 0)
		end
	end

	if not module.currentWeapon then
		FireDefault(extraBullet)
		return
	end

	if acts:checkAct("IsBlocking", "Reloading") or currentAmmo == 0 then
		return
	end

	module.purity = math.max(module.purity - 1, 0)
	UIService.doUiAction("HUD", "UpdateGiftProgress", "Purity", module.purity / 20)

	UIService.doUiAction("HUD", "PumpCrosshair")

	local bulletDamage = module.weaponData.Damage
	local bulletCount = module.weaponData.BulletCount

	bulletCount += extraBullet

	if module.weaponData.LockedOn then
		bulletCount = math.clamp(#module.weaponData.LockedOn, 1, 100)
		bulletDamage -= math.ceil(bulletCount / 2) - 1
		bulletDamage = math.clamp(bulletDamage, 1, math.huge)
	end

	local equipAnimation = animationService:getAnimation(viewmodel.Model, "Equip")
	if equipAnimation and equipAnimation.IsPlaying then
		animationService:stopAnimation(viewmodel.Model, "Equip", 0)
	end

	if string.match(module.currentWeapon.Name, " Shot") and GiftsService.CheckGift("1994") then
		UIService.doUiAction("HUD", "ActivateGift", "1994")
		bulletCount += 2
	end

	local maxDistance = module.weaponData.MaxDistance or 500

	if module.currentWeapon.Name == "Shagan" and os.clock() - lastBlockTime <= 1 then
		maxDistance = 65
		player.Character.PrimaryPart.AssemblyLinearVelocity = (camera.CFrame.LookVector * 250) + Vector3.new(0, 25, 0)
		airController.change()
		task.delay(0.2, function()
			airController.change(true)
		end)
	end

	if module.currentWeapon.Name == "Mega Shot" then
		bulletDamage = 3
		bulletCount = 12
	end

	createKnockback(getRecoilNumber())

	if deadBoltActive then
		fireDeadBolt(extraBullet, bulletDamage, module.currentWeapon.Name, module.weaponData["Element"])
	else
		for index = 1, math.max(1, bulletCount) do
			local spread = index == 1 and 0 or index

			if module.currentWeapon.Name == "Mega Shot" and spread ~= 0 then
				if index <= 4 then
					module.FireProjectile("Rocket", spread, 1, index, module.weaponData["Element"])
					continue
				elseif index <= 7 then
					module.FireProjectile("SmartPellet", spread, 1, index, module.weaponData["Element"])
					continue
				elseif index <= 10 then
					module.FireProjectile("ShotgunProjectile", spread, 1, index, module.weaponData["Element"])
					continue
				end
			end

			if module.weaponData.Projectile then
				module.FireProjectile(
					module.weaponData.Projectile,
					spread,
					bulletDamage,
					index,
					module.weaponData["Element"]
				)
				continue
			end

			local hitHumanoid, subject, damage = module.FireBullet(
				bulletDamage,
				spread,
				maxDistance,
				nil,
				module.currentWeapon.Name,
				module.weaponData["Element"]
			)

			addToGib(hitHumanoid, subject, damage)
			addToConsecutive(hitHumanoid)
		end
	end

	if module.weaponData.LockedOn then
		module.weaponData.LockedOn = {}
	end

	checkForGibs()

	module.UpdateAmmo(currentAmmo - 1)

	local fireSound = module.currentWeapon.FirePart.Fire

	showMuzzleFlash(module.currentWeapon.FirePart)

	local playingAnimation
	if currentAmmo == 0 then
		playingAnimation = animationService:playAnimation(
			viewmodel.Model,
			"FireOut",
			Enum.AnimationPriority.Action3.Value,
			false,
			0,
			5,
			1
		)

		if module.currentWeapon.FirePart:FindFirstChild("FireOut") then
			fireSound = module.currentWeapon.FirePart.FireOut
		end
	else
		playingAnimation = animationService:playAnimation(
			viewmodel.Model,
			"Fire",
			Enum.AnimationPriority.Action2.Value,
			false,
			0,
			5,
			1
		)
	end

	util.PlaySound(fireSound, script, 0.15)

	local enabled = playingAnimation:GetMarkerReachedSignal("EnableEffect"):Connect(function(effectName)
		local effect = module.currentWeapon:FindFirstChild(effectName, true)
		if not effect then
			return
		end
		effect.Enabled = true
	end)

	local disabled = playingAnimation:GetMarkerReachedSignal("DisableEffect"):Connect(function(effectName)
		local effect = module.currentWeapon:FindFirstChild(effectName, true)
		if not effect then
			return
		end

		effect.Enabled = false
	end)

	local onStopped
	onStopped = playingAnimation.Stopped:Connect(function()
		enabled:Disconnect()
		disabled:Disconnect()
		onStopped:Disconnect()
	end)

	if not deadBoltActive then
		Recoil(
			module.weaponData.Recoil.RecoilVector,
			module.weaponData.Recoil.RandomVector,
			module.weaponData.Recoil.Magnitude,
			module.weaponData.Recoil.Speed
		)
	end

	if GiftsService.CheckGift("Red") then
		module.FireProjectile("LazerusPlasma", 0, 2, 0)
		module.UpdateAmmo(0)
	end

	if currentAmmo <= 0 then
		if acts:checkAct("Throwing") then
			return
		end

		if GiftsService.CheckGift("TactiAwesome") then
			playingAnimation.Stopped:Wait()
			reload(true)
			return
		end

		acts:createAct("Throwing")

		playingAnimation.Stopped:Wait()
		module.Throw(true)
		return
	end

	fireTimer.WaitTime = acts:checkAct("OverchargeActive") and module.weaponData.FireDelay / 1.5
		or module.weaponData.FireDelay

	if increaseFireRate.IsRunning then
		fireTimer.WaitTime /= 1.15
	end

	if GiftsService.CheckGift("Swordsmanship") and module.weaponData and module.weaponData.Type == "Melee" then
		fireTimer.WaitTime /= 1.2
	end

	fireTimer:Run()

	fireTimer.OnEnded:Wait()
end

local function ThrowWeapon()
	local ti = TweenInfo.new(1, Enum.EasingStyle.Linear)
	local weaponClone = module.currentWeapon:Clone()
	local grip = weaponClone.Grip
	local hasHitTarget = false

	local overlapParams = OverlapParams.new()

	local canHit = {}

	net:RemoteEvent("SetBlocking"):FireServer(false)

	for _, v in ipairs(CollectionService:GetTagged("Enemy")) do
		table.insert(canHit, v)
	end

	for _, v in ipairs(CollectionService:GetTagged("Hazard")) do
		table.insert(canHit, v)
	end

	overlapParams.FilterDescendantsInstances = canHit
	overlapParams.FilterType = Enum.RaycastFilterType.Include

	local weaponJanitor = Janitor:new()
	weaponJanitor:LinkToInstance(weaponClone)

	module.currentWeapon:Destroy()
	module.currentWeapon = nil
	slots[currentSlot].CurrentWeapon = nil

	weaponClone:AddTag("ThrownWeapon")

	for _, part in ipairs(weaponClone:GetDescendants()) do
		if not part:IsA("BasePart") then
			continue
		end
		part.CollisionGroup = "Weapons"
	end

	local newAttachment = Instance.new("Attachment")
	newAttachment.Parent = weaponClone.Grip

	local newForce = Instance.new("VectorForce")
	newForce.Parent = weaponClone.Grip
	newForce.Attachment0 = newAttachment
	newForce.RelativeTo = Enum.ActuatorRelativeTo.World
	newForce.Force = Vector3.new(0, 150, 0)

	weaponClone:SetAttribute("Health", 5)
	weaponClone.Motor6D:Destroy()

	if weaponClone:FindFirstChild("LM6D") then
		weaponClone.LM6D:Destroy()
	end

	local character = player.Character
	if
		character
		and character:FindFirstChild("Humanoid")
		and character.Humanoid.FloorMaterial == Enum.Material.Air
		and workspace:GetAttribute("Master_Scouting") == 2
	then
		player.Character.PrimaryPart.AssemblyLinearVelocity += Vector3.new(0, 60, 0)
	end

	weaponClone.Parent = workspace

	local ricoHitbox = assets.Effects.RicoHitbox:Clone()
	ricoHitbox.Parent = weaponClone

	local weld = Instance.new("Weld")
	weld.Parent = ricoHitbox
	weld.Part0 = weaponClone.HitBox
	weld.Part1 = ricoHitbox

	weaponClone.PrimaryPart = weaponClone.HitBox

	weaponClone.HitBox.CanCollide = true

	grip.CFrame = viewmodel.Model.RightGrip.CFrame

	grip.AssemblyLinearVelocity = (camera.CFrame.LookVector * 80) + Vector3.new(0, 10, 0)
	grip.RotVelocity = Vector3.new(math.random(-20, 20), math.random(10, 20), math.random(-20, 20)) * 0.8

	if GiftsService.CheckGift("Ricoshot") then
		weaponClone:AddTag("Ricoshot")
		ricoHitbox.Ui.Enabled = true
	end

	task.spawn(function()
		repeat
			RunService.Heartbeat:Wait()

			if not weaponClone.Parent then
				continue
			end

			local hits =
				workspace:GetPartBoundsInBox(weaponClone.HitBox.CFrame, weaponClone.HitBox.Size * 2, overlapParams)

			for _, hit in ipairs(hits) do
				local hitCframe = CFrame.new(hit.Position) * camera.CFrame.Rotation

				if GiftsService.CheckGift("20_Sided_Die") then
					ChanceService.UpdateLuckModifier("20_Sided_Die", 20)
					UIService.doUiAction("HUD", "ActivateGift", "20_Sided_Die")
				end

				local humanoid = module.dealDamage(hitCframe, hit, 2, "ThrownWeapon")

				if GiftsService.CheckGift("20_Sided_Die") then
					task.delay(1, function()
						ChanceService.RemoveLuckModifier("20_Sided_Die")
					end)
				end

				if not humanoid or humanoid.Health <= 0 then
					continue
				end

				grip.AssemblyLinearVelocity = (hit.CFrame.LookVector * 10) + Vector3.new(0, 40, 0)

				hasHitTarget = true
				return
			end

		until grip.AssemblyLinearVelocity.Magnitude < 30 or hasHitTarget
	end)

	--weaponJanitor:Add(onHit, "Disconnect")

	repeat
		task.wait()

		if not weaponClone.Parent then
			return
		end

		if
			RicoshotService.checkRicoshot {
				Instance = weaponClone.HitBox,
				Position = weaponClone:GetPivot().Position,
			} and GiftsService.CheckGift("Ricoshot")
		then
			ricoHitbox.Ui.Enabled = true
		else
			ricoHitbox.Ui.Enabled = false
		end
	until grip.Velocity.Magnitude <= 5

	ricoHitbox.Ui.Enabled = false

	for _, part in ipairs(weaponClone:GetDescendants()) do
		if not part:IsA("BasePart") then
			continue
		end

		util.tween(part, ti, { Transparency = 1 })
	end

	Debris:AddItem(weaponClone, 3)
end

function module.Unequip()
	animationService:stopAnimation(viewmodel.Model, "Idle", 0)
	animationService:stopAnimation(viewmodel.Model, "Fire", 0)
	animationService:stopAnimation(viewmodel.Model, "FireOut", 0)

	module.currentWeapon:Destroy()
	module.currentWeapon = nil
end

function module.SwitchToSlot(slotNumber)
	acts:waitForAct("Throwing")

	if currentSlot == slotNumber then
		return
	end

	currentSlot = slotNumber

	local slot = slots[slotNumber]

	if module.currentWeapon then
		module.Unequip()
	end

	if slot.CurrentWeapon then
		module.EquipWeapon(slot.CurrentWeapon.Name, "SlotSwitch", slot.Element, nil, slot.HasReloaded)
	else
		EquipDefault(true)
	end

	module.UpdateAmmo(slot.Ammo, true)
end

local gunPointIcon

function module.Throw(outOfAmmo, dontSwitchToDefault)
	if hasCleaver and GiftsService.CheckGift("Why did I take this?") then
		UIService.doUiAction("HUD", "UpdateGiftProgress", "Why did I take this?", 0)
		UIService.doUiAction("HUD", "ActivateGift", "Why did I take this?")
		module.FireProjectile("Cleaver", 0, 1)
		hasCleaver = false
		return
	end

	if
		not module.currentWeapon
		and GiftsService.CheckGift("Gun_Point")
		and #CollectionService:GetTagged("ThrownWeapon") > 0
	then
		local thrownWeapon = CollectionService:GetTagged("ThrownWeapon")[1]

		local map = ReplicatedStorage:FindFirstChild("Map")
		local gunPoint = map:FindFirstChild("GunPoint")

		if not gunPoint then
			gunPoint = ReplicatedStorage.GunPoint:Clone()
			gunPoint.Parent = map
		end

		if gunPointIcon then
			gunPointIcon:Destroy()
			gunPointIcon = nil
		end

		gunPointIcon = ReplicatedStorage.GunPointIcon:Clone()
		gunPointIcon.Parent = workspace.Map
		gunPointIcon:PivotTo(thrownWeapon:GetPivot())
		util.tween(gunPointIcon.Part.Icon.ImageLabel, TweenInfo.new(0.35), { Size = UDim2.fromScale(1, 1) })

		gunPoint:PivotTo(CFrame.new(thrownWeapon:GetPivot().Position) * CFrame.Angles(math.rad(180), 0, 0))
	end

	if not module.currentWeapon then
		return
	end

	if not outOfAmmo and acts:checkAct("Throwing") then
		return
	end

	weaponReloadTimer:Cancel()
	completeReload(0)

	acts:createAct("Throwing")

	animationService:stopAnimation(viewmodel.Model, "Idle", 0)
	animationService:stopAnimation(viewmodel.Model, "Fire", 0)
	animationService:stopAnimation(viewmodel.Model, "FireOut", 0)

	local animation = animationService:playAnimation(
		viewmodel.Model,
		"Throw",
		Enum.AnimationPriority.Action4.Value,
		false,
		0,
		2,
		1.25
	)

	animation.Ended:Wait()

	if GiftsService.CheckGift("Purity") then
		module.purity = math.min(module.purity + 1, 20)
		UIService.doUiAction("HUD", "UpdateGiftProgress", "Purity", module.purity / 20)
	end

	if not dontSwitchToDefault then
		EquipDefault()
	end

	acts:removeAct("Throwing")
end

local canUseSword = true

local function onSwordHit(subject)
	if not player.Character then
		return
	end

	local primaryPart = player.Character.PrimaryPart
	primaryPart.AssemblyLinearVelocity = (camera.CFrame.LookVector * -30) + Vector3.new(0, 10, 0)
	airController.change()

	local isAfflicted = false
	for elementName, _ in pairs(elements) do
		if subject:GetAttribute(elementName) then
			isAfflicted = true
		end
	end
	local dropAmount = isAfflicted and math.random(3, 4) or math.random(1, 2)

	if workspace:GetAttribute("Maidenless") > 0 then
		dropAmount += 1
	end

	for _ = 1, dropAmount do
		dropService.CreateDrop(subject:GetPivot().Position, "Armor")
	end

	util.PlaySound(assets.Sounds.MaidenlessSwing, script)
end

local function fadeBladeRune(blade)
	local ti = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.25)
	for _, surfaceGui in ipairs(blade:GetChildren()) do
		if not surfaceGui:IsA("SurfaceGui") then
			continue
		end

		surfaceGui.ImageLabel.ImageTransparency = 0
		util.tween(surfaceGui.ImageLabel, ti, { ImageTransparency = 1 })
	end
end

function module.UseSword()
	if not GiftsService.CheckGift("Maidenless") or not canBlock or not canUseSword or acts:checkAct("IsBlocking") then
		return
	end

	acts:createAct("IsBlocking")
	canBlock = false
	canUseSword = false

	local playingAnimation

	local newSword = assets.Models.MaidenlessSword:Clone()
	newSword.Parent = viewmodel.Model
	local newM6D = Instance.new("Motor6D")
	newM6D.Parent = newSword
	newM6D.Part0 = viewmodel.Model.RightGrip
	newM6D.Part1 = newSword.SwordGrip

	for i = 0, 2 do
		fadeBladeRune(newSword["Blade_" .. i])
	end

	local hitHumanoid = module.FireBullet(1, 0, Vector3.new(10, 10, 15), nil, "Maidenless")
	if hitHumanoid then
		playingAnimation = animationService:playAnimation(
			viewmodel.Model,
			"MaidenlessSwing",
			Enum.AnimationPriority.Action4.Value,
			false,
			0,
			2,
			1
		)

		task.delay(0.015, function()
			newSword.Blade_2.Trail.Enabled = true
			task.wait(0.2)
			newSword.Blade_2.Trail.Enabled = false
		end)

		Recoil(Vector3.new(-1.5, 0.5, 0), Vector3.new(0.25, 0.25, 5), 1.15, 0.5)
		onSwordHit(hitHumanoid.Parent)
	else
		playingAnimation = animationService:playAnimation(
			viewmodel.Model,
			"MaidenlessBlock",
			Enum.AnimationPriority.Action4.Value,
			false,
			0,
			2,
			1
		)

		Recoil(Vector3.new(0, 0.25, 0), Vector3.new(0.25, 0.25, 2), 1, 0.35)
		util.PlaySound(assets.Sounds.MaidenlessBlock, script)
	end

	playingAnimation.Stopped:Once(function()
		newSword:Destroy()
	end)

	net:RemoteEvent("SetBlocking"):FireServer(true)
	Timer.wait(1)

	playingAnimation.Priority = Enum.AnimationPriority.Action.Value

	net:RemoteEvent("SetBlocking"):FireServer(false)

	acts:removeAct("IsBlocking")

	Timer.wait(0.25)
	canBlock = true
	Timer.wait(0.75)
	canUseSword = true

	return true
end

function module.Block()
	local punch = GiftsService.CheckGift("Ultra_Slayer")
		or (module.currentWeapon and module.currentWeapon.Name == "Wrath Guard")
	if
		not canBlock
		or not punch and (not module.currentWeapon or not module.weaponData.BlockTime)
		or acts:checkAct("IsBlocking")
	then
		return
	end

	local blockTime = punch and 0.5 or module.weaponData.BlockTime

	if GiftsService.CheckGift("Reflection") then
		blockTime -= blockTime * 0.25
	end

	acts:createAct("IsBlocking")
	canBlock = false

	local playingAnimation

	lastBlockTime = os.clock()

	if punch then
		playingAnimation = animationService:playAnimation(
			viewmodel.Model,
			"Punch",
			Enum.AnimationPriority.Action4.Value,
			false,
			0,
			2,
			1
		)
	else
		playingAnimation = animationService:playAnimation(
			viewmodel.Model,
			"Block",
			Enum.AnimationPriority.Action4.Value,
			false,
			0,
			2,
			1
		)
	end

	if punch then
		local damage = 1

		for _, v in ipairs(CollectionService:GetTagged("Npc")) do
			if v:GetAttribute("Fire") then
				damage += 5
			end
		end

		module.FireBullet(damage, 0, Vector3.new(5, 5, 12), nil, "Punch")
		Recoil(Vector3.new(0, 0, 0), Vector3.new(0.5, 0.5, 3), 3, 1)
	end

	net:RemoteEvent("SetBlocking"):FireServer(true)
	task.wait(blockTime)

	playingAnimation.Priority = Enum.AnimationPriority.Action.Value

	net:RemoteEvent("SetBlocking"):FireServer(false)

	acts:removeAct("IsBlocking")

	task.wait(0.25)

	canBlock = true

	return true
end

function module.OnBlock()
	if
		module.currentWeapon
		and module.weaponData.BlockTime
		and module.weaponData.ParryAmmoChance
		and ChanceService.checkChance(module.weaponData.ParryAmmoChance, true)
	then
		module.UpdateAmmo(currentAmmo + 1)
	end

	local parryDamage = 1

	if GiftsService.CheckGift("Reflection") then
		parryDamage += 5
	end

	if GiftsService.CheckGift("Reflex") then
		parryDamage += 1
	end

	if ISevenBlock then
		iSevenBlocks += 1

		if iSevenBlocks >= 7 then
			ISevenBlock = false
			destroyISevenShieldEffect()
			net:RemoteEvent("SetBlocking"):FireServer(false)
		end
	end

	if module.currentWeapon and module.currentWeapon.Name == "Bloody Mary" then
		for _ = 1, 3 do
			module.FireProjectile("BloodyMaryBlade", 5, parryDamage, 1, nil, nil, "Parry")
		end
	else
		module.FireBullet(parryDamage, 0, 300, nil, "Parry")
	end

	util.PlaySound(assets.Sounds.BlockedMetal, script, 0.1)
	util.PlaySound(assets.Sounds.Blocked, script, 0.05)
	util.PlaySound(util.getRandomChild(assets.Sounds.Ricochets), script, 0.1)

	if GiftsService.CheckGift("Martial_Grace") and ChanceService.checkChance(30, true) then
		assets.Sounds.MartialHeal:Play()

		UIService.doUiAction("HUD", "ActivateGift", "Martial_Grace")
		net:RemoteEvent("Damage"):FireServer(player.Character, -1)
	end

	if GiftsService.CheckGift("Ultra_Slayer") then
		viewmodel.Model.BlockPart.Blocked:Emit(20)

		return
	end

	if not module.currentWeapon or not module.currentWeapon:FindFirstChild("BlockPart") then
		return
	end

	module.currentWeapon.BlockPart.Blocked:Emit(20)
end

local function detectEnemy()
	local enemies = CollectionService:GetTagged("Enemy")
	local leastDiff, closestEnemy = math.huge, nil

	for _, enemy in ipairs(enemies) do
		local enemyPosition = enemy:GetPivot().Position

		local lv_0 = CFrame.lookAt(camera.CFrame.Position, enemyPosition).LookVector

		local difference = (camera.CFrame.LookVector - lv_0).Magnitude
		local distance = (camera.CFrame.Position - enemyPosition).Magnitude

		if distance > 200 or difference > 0.2 then
			continue
		end

		if difference < leastDiff then
			leastDiff = difference
			closestEnemy = enemy
		end
	end

	return closestEnemy

	--local size = dist and dist * 3 or 0.5
	--gui.Crosshair.Size = gui.Crosshair.Size:Lerp(UDim2.fromScale(size,size), 0.1)
	--gui.Crosshair.ImageTransparency = gui.Crosshair.Size.X.Scale - 0.5
end

local function getWeaponEffect(): string
	if not module.currentWeapon then
		return "Ballistic"
	end

	return module.weaponData.Effect
end

function module.OpenDeadBolt()
	if deadBoltActive or not GiftsService.CheckGift("Dead_Bolt") or getWeaponEffect() ~= "Ballistic" then
		return
	end
	deadBoltActive = true

	viewmodel:SetOffset("HideDeadBolt", "FromCamera", CFrame.new(0, 0, 10))

	local r = RunService.RenderStepped:Connect(function()
		local enemyDetected = detectEnemy()
		if enemyDetected then
			local recoilCFrame = CFrame.Angles(
				math.rad(recoilSpring.Position.Y),
				math.rad(recoilSpring.Position.X),
				math.rad(recoilSpring.Position.Z)
			)

			camera.CFrame = CFrame.lookAt(camera.CFrame.Position, enemyDetected:GetPivot().Position) * recoilCFrame
		end
	end)

	task.delay(0.175, function()
		r:Disconnect()
	end)

	UIService.doUiAction(
		"HUD",
		"ShowDeadBolt",
		module.getCritChance(module.currentWeapon and module.currentWeapon.Name or "Default"),
		module.currentWeapon and module.weaponData.Type
	)
end

function module.CloseDeadBolt()
	if not deadBoltActive or not GiftsService.CheckGift("Dead_Bolt") then
		return
	end
	deadBoltActive = false

	viewmodel:RemoveOffset("HideDeadBolt")

	UIService.doUiAction("HUD", "HideDeadBolt", module.currentWeapon)
end

local function actOnAnimation(parameter)
	if parameter == "MagOut" then
		util.PlaySound(reloadSounds.MagOut, script, 0.1, 1)
	end
	if parameter == "MagIn" then
		util.PlaySound(reloadSounds.MagIn, script, 0.1, 0.9)
	end
	if parameter == "BoltForward" then
		util.PlaySound(reloadSounds.BoltForward, script, 0.1)
	end
	if parameter == "Throw" then
		ThrowWeapon()
	end
end

local function showSleeplessIronEffect(enemyModel: Model)
	local newSleepless = assets.Effects.SleeplessIron:Clone()
	local attackAnimation = newSleepless.Humanoid.Animator:LoadAnimation(newSleepless.Attack)

	local ti = TweenInfo.new(0.1)

	for _, part in ipairs(newSleepless:GetChildren()) do
		if not part:HasTag("FadingPart") then
			continue
		end
		part.Transparency = 1
		util.tween(part, ti, { Transparency = 0 })
	end

	attackAnimation:Play(0)
	util.PlaySound(assets.Sounds.SleeplessIron_Attack, script)
	newSleepless:PivotTo(enemyModel:GetPivot())
	newSleepless.Parent = workspace
	Debris:AddItem(newSleepless, 2)

	task.delay(0.4, function()
		newSleepless.Trail.Enabled = false

		for _, part in ipairs(newSleepless:GetChildren()) do
			if not part:HasTag("FadingPart") then
				continue
			end

			util.tween(part, ti, { Transparency = 1 })
		end
	end)
end

local coinTimer = Timer:new("CoinFlip", 30, function()
	if ChanceService.checkChance(50) then
		ChanceService.UpdateLuckModifier("Jade_Coin", 50)
		UIService.doUiAction("HUD", "FlipCoin", "Heads")
		UIService.doUiAction("HUD", "ActivateGift", "Jade_Coin")

		Timer.wait(5)
		ChanceService.RemoveLuckModifier("Jade_Coin")
	else
		task.delay(1, function()
			addToCombo(10)
		end)

		UIService.doUiAction("HUD", "FlipCoin", "Tails")
		UIService.doUiAction("HUD", "ActivateGift", "Jade_Coin")
	end
end)

local sleeplessIronTimer = Timer:new("SleeplessIronAttack", 0.5, function()
	local enemies = CollectionService:GetTagged("Enemy")
	local enemiesInRange = {}

	local range = 75

	for _, enemy in ipairs(enemies) do
		local playerPosition = player.Character:GetPivot().Position
		local enemyPosition = enemy:GetPivot().Position
		local distance = (playerPosition - enemyPosition).Magnitude

		if distance > range then
			continue
		end

		local humanoid = enemy:FindFirstChild("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end
		table.insert(enemiesInRange, enemy)
	end

	if #enemiesInRange == 0 then
		return
	end

	local randomEnemy = enemiesInRange[math.random(1, #enemiesInRange)]

	if not ChanceService.checkChance(5, true) then
		return
	end
	UIService.doUiAction("HUD", "ActivateGift", "The_Sleepless_Iron")

	showSleeplessIronEffect(randomEnemy)
	task.wait(0.33)
	local enemyCFrame = randomEnemy:GetPivot()
	local origin = CFrame.lookAt((enemyCFrame * CFrame.new(-8, 1, 0)).Position, enemyCFrame.Position)

	projectileService.createFromPreset(origin, 0, "SleeplessIronAttack", 6, {}, player, "Sleepless_Iron")
end)

function module:GameInit()
	viewmodel = viewmodelService.new()
	viewmodel:SetOffset("BaseOffset", "FromCamera", CFrame.new(0, -1.25, 0))
	viewmodel:SetOffset("ReloadOffset", "FromCamera", CFrame.new(0, 0, 0))
	viewmodel:Run()

	animationService:loadAnimations(viewmodel.Model, viewmodel.Model.Animations)

	for _, animation in pairs(animationService.animations[viewmodel.Model]) do
		animation:GetMarkerReachedSignal("Event"):Connect(actOnAnimation)
	end
end

function module:OnSpawn()
	deadBoltActive = false
	consecutiveHits = 0

	if module.currentWeapon then
		module.Unequip()
	end

	slots = {
		{
			Ammo = 0,
			CurrentWeapon = nil,
			WeaponData = nil,
		},

		{
			Ammo = 0,
			CurrentWeapon = nil,
			WeaponData = nil,
		},
	}

	EquipDefault()

	animationService:playAnimation(viewmodel.Model, "DefaultIdle", Enum.AnimationPriority.Core.Value)
end

function module.OnDied()
	coinTimer:Cancel()

	module.critChances = {
		AR = 1,
		Pistol = 1,
		Shotgun = 1,
		Melee = 1,
	}

	mouseButton1Down = false
	overchargeValue.Value = 0
	ChanceService.luckyFiveStacks = 0

	if defaultWeapon then
		defaultWeapon:Destroy()
		defaultWeapon = nil
	end

	if gunPointIcon and gunPointIcon.Parent then
		gunPointIcon:Destroy()
		gunPointIcon = nil
	end
end

local function switchWeapon()
	if not GiftsService.CheckGift("Mule_Bags") then
		return
	end

	if currentSlot == 1 then
		module.SwitchToSlot(2)
	else
		module.SwitchToSlot(1)
	end
end

local function releaseTrigger(gpe)
	if module.currentWeapon and module.weaponData["LockAmount"] and not gpe and mouseButton1Down then
		local conditions = acts.Condition.blacklist("Reloading", "Throwing")
		task.spawn(acts.createTempAct, acts, "Firing", module.Fire, conditions)
	end

	mouseButton1Down = false
end

local function runDamagePerkCooldown(cooldown, giftName)
	if giftName == "Mag_Launcher" and workspace:GetAttribute("Mag_Launcher") then
		cooldown -= 2
	end

	if giftName == "Burning_Souls" and workspace:GetAttribute("Burning_Souls") then
		cooldown -= 1
	end

	if giftName == "Galvan_Gaze" and workspace:GetAttribute("Galvan_Gaze") then
		cooldown -= 1
	end

	damagePerkTimer.WaitTime = cooldown
	local onStep = damagePerkTimer.OnTimerStepped:Connect(function(currentTime)
		UIService.doUiAction("HUD", "UpdateGiftProgress", giftName, currentTime / cooldown)
		UIService.doUiAction("HUD", "UpdateOvercharge", currentTime / cooldown, true)
	end)
	damagePerkTimer.Function = function()
		onStep:Disconnect()
		canUseDamagePerk = true
		assets.Sounds.GrenadeReady:Play()
	end

	damagePerkTimer:Run()
end

local function fireShoulderGrenade(gpe)
	gKeyDown = false

	if gpe or not canUseDamagePerk or not GiftsService.CheckGift("Mag_Launcher") then
		return
	end

	local bulletDamage = 12
	canUseDamagePerk = false

	UIService.doUiAction("HUD", "ActivateGift", "Mag_Launcher")

	for _, v in ipairs(lockGuis) do
		v:Destroy()
	end

	lockTimer:Cancel()

	animationService:playAnimation(viewmodel.Model, "Launch", Enum.AnimationPriority.Action2)
	local rocketRoot: Attachment = viewmodel.Model.PrimaryPart.RocketRoot

	Timer.wait(0.15)

	if #grenadeLocks == 0 then
		util.PlaySound(assets.Sounds.Launch, script, 0.1)

		projectileService.createFromPreset(
			rocketRoot.WorldCFrame,
			0,
			"Smart_Grenade",
			bulletDamage,
			nil,
			player,
			"Shoulder_Grenade"
		)
	else
		bulletDamage -= math.ceil(#grenadeLocks * 4)
		bulletDamage = math.clamp(bulletDamage, 1, math.huge)

		for _, lock in ipairs(grenadeLocks) do
			util.PlaySound(assets.Sounds.Launch, script, 0.1)

			projectileService.createFromPreset(
				rocketRoot.WorldCFrame,
				0,
				"Smart_Grenade",
				bulletDamage,
				{ Locked = lock },
				player,
				"Shoulder_Grenade"
			)

			Timer.wait(0.1)
		end
	end

	grenadeLocks = {}

	runDamagePerkCooldown(DAMAGE_PERK_COOLDOWN, "Mag_Launcher")
end

local function fireSoulFire()
	if not canUseDamagePerk then
		return
	end
	canUseDamagePerk = false
	animationService:playAnimation(viewmodel.Model, "Launch", Enum.AnimationPriority.Action2)

	UIService.doUiAction("HUD", "ActivateGift", "Burning_Souls")

	Timer.wait(0.15)

	util.PlaySound(assets.Sounds.SoulFire, script, 0.1)

	local character = player.Character

	local size = Vector3.new(20, 20, 42)
	local hitboxResult = workspace:GetPartBoundsInBox(camera.CFrame * CFrame.new(0, 0, (-size.Z / 2) - 2), size)

	local targetsHit = {}
	for _, part in ipairs(hitboxResult) do
		local target = util.checkForHumanoid(part)
		if
			not target
			or target == character
			or target:FindFirstAncestor(character.Name)
			or table.find(targetsHit, target)
			or part:FindFirstAncestor("Camera")
		then
			continue
		end

		table.insert(targetsHit, target)
		module.FireBullet(0.5, 0, nil, { Instance = part, Position = part.Position }, "Burning_Souls", "SoulFire", 100)
	end

	viewmodel.Model.PrimaryPart.RocketRoot.BlackFire:Emit(300)
	viewmodel.Model.PrimaryPart.RocketRoot.Fire:Emit(300)

	local cooldown = #targetsHit > 0 and SOUL_FIRE_COOLDOWN or 1

	runDamagePerkCooldown(cooldown, "Burning_Souls")
end

local function galvanGaze()
	if not canUseDamagePerk then
		return
	end

	canUseDamagePerk = false
	acts:createAct("IsBlocking")

	local ti = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	animationService:playAnimation(viewmodel.Model, "Gaze", Enum.AnimationPriority.Action4.Value, false, 0, 2, 1)

	util.tween(camera, ti, { FieldOfView = camera.FieldOfView - 20 })

	UIService.doUiAction("HUD", "ActivateGift", "Galvan_Gaze")

	Timer.wait(0.5)

	util.tween(camera, TweenInfo.new(0.1), { FieldOfView = util.getSetting("Field of View").Value })

	acts:removeAct("IsBlocking")
	local target = getObjectInCenter(player, grenadeLocks)
	if target then
		local targetHumanoid = target:FindFirstChild("Humanoid")
		if targetHumanoid and targetHumanoid.Health <= (targetHumanoid.MaxHealth / 2) then
			net:RemoteEvent("SpawnVictim"):FireServer(target)
		else
			target = nil
		end
	end

	local cooldown = target and 6 or 1

	runDamagePerkCooldown(cooldown, "Galvan_Gaze")
end

local function flyingKick()
	if not player.Character then
		return
	end
	local primaryPart = player.Character.PrimaryPart

	animationService:playAnimation(viewmodel.Model, "Kick", 0)
	Recoil(Vector3.new(0, 0, 0), Vector3.new(0.5, 0.5, 5), 1.15, 0.75)

	if module.FireBullet(1, 0, Vector3.new(5, 5, 6), nil, "FlyingKick") then
		primaryPart.AssemblyLinearVelocity = (camera.CFrame.LookVector * -15) + Vector3.new(0, 10, 0)
		airController.change()
		return
	end

	local target = getObjectInCenter(player)
	if not target or target.Name == "Visage Of False Hope" or not player.Character then
		primaryPart.AssemblyLinearVelocity = (camera.CFrame.LookVector * 75) + Vector3.new(0, 15, 0)
		airController.change()
		return
	end

	local cameraCFrame = camera.CFrame
	local targetCFrame = target:GetPivot()
	local distanceToTarget = (cameraCFrame.Position - targetCFrame.Position).Magnitude

	local stopDistance = 8

	local percentage = (distanceToTarget - stopDistance) / distanceToTarget

	local goal = cameraCFrame:Lerp(targetCFrame, percentage)
	local damage = math.clamp(math.ceil(distanceToTarget / 5), 1, 10)

	local ti = TweenInfo.new(0.1, Enum.EasingStyle.Linear)
	util.tween(player.Character.PrimaryPart, ti, { CFrame = goal }, false, function()
		local hitHumanoid, subject = module.FireBullet(damage, 0, Vector3.new(10, 10, 15), nil, "FlyingKick")
		if hitHumanoid then
			primaryPart.AssemblyLinearVelocity = (camera.CFrame.LookVector * -30) + Vector3.new(0, 10, 0)
			airController.change()

			addToGib(hitHumanoid, subject, damage)
			checkForGibs()
		end
	end)
end

coinTimer.OnTimerStepped:Connect(function(progress)
	UIService.doUiAction("HUD", "UpdateGiftProgress", "Jade_Coin", progress / coinTimer.WaitTime)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
	if gameProcessedEvent or isPaused then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
		mouseButton1Down = true
	end

	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
		if not module.Block() and not (module.currentWeapon and module.weaponData.BlockTime) then
			module.OpenDeadBolt()
		end
	end

	if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.Thumbstick1 then
		module.UseSword()
	end

	if input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonX then
		local conditions = acts.Condition.blacklist("Firing", "Throwing", "InActiveMenu")

		if module.currentWeapon then
			if GiftsService.CheckGift("TactiAwesome") then
				reload(true)
			elseif GiftsService.CheckGift("Tacticool") and reload() then
			elseif GiftsService.CheckGift("ReSoul") and reload(true) and ChanceService.checkChance(50, false) then
				soulsService.RemoveSoul(1)
			end
		else
			acts:createTempAct("Reloading", ReloadDefault, conditions)
		end
	end

	if input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.ButtonL1 then
		gKeyDown = true

		if GiftsService.CheckGift("Burning_Souls") then
			fireSoulFire()
		end

		if GiftsService.CheckGift("Galvan_Gaze") then
			galvanGaze()
		end

		if GiftsService.CheckGift("Mag_Launcher") then
			for _ = 1, 3 do
				grenadeLockOn()
			end
		end
	end

	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonR1 then
		--local flyingKickTimer = Timer:getTimer("FlyingKickTimer")

		if
			GiftsService.CheckGift("Spiked_Sabatons")
			and workspace:GetAttribute("Spiked_Sabatons") >= 3
			and wallrunning.canKick
			--and flyingKickTimer.IsRunning
		then
			--flyingKickTimer:Cancel()
			wallrunning.canKick = false
			flyingKick()
		end
	end

	if input.KeyCode == Enum.KeyCode.X or input.KeyCode == Enum.KeyCode.ButtonB then
		module.Throw()
	end

	if
		input.KeyCode == Enum.KeyCode.Q
		or input.KeyCode == Enum.KeyCode.One
		or input.KeyCode == Enum.KeyCode.Two
		or input.KeyCode == Enum.KeyCode.ButtonY
	then
		switchWeapon()
	end
end)

UserInputService.InputEnded:Connect(function(input, gpe)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
		releaseTrigger(gpe)
	end

	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
		module.CloseDeadBolt()
	end

	if input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.ButtonL1 then
		fireShoulderGrenade(gpe)
	end
end)

UserInputService.TouchEnded:Connect(function(_, gpe)
	releaseTrigger(gpe)
end)

local logRecoil = CFrame.new()

RunService.RenderStepped:Connect(function()
	local recoilCFrame = CFrame.Angles(
		math.rad(recoilSpring.Position.Y),
		math.rad(recoilSpring.Position.X),
		math.rad(recoilSpring.Position.Z)
	)

	camera.CFrame *= logRecoil:Inverse()

	camera.CFrame *= recoilCFrame

	logRecoil = recoilCFrame
end)

RunService.Heartbeat:Connect(function()
	if mouseButton1Down and not isPaused then
		if module.currentWeapon and module.weaponData["LockAmount"] then
			LockOn()
			return
		end

		local conditions = acts.Condition.blacklist("Reloading", "Throwing")
		acts:createTempAct("Firing", module.Fire, conditions)
	end

	if GiftsService.CheckGift("Jade_Coin") then
		coinTimer:Run()
	end

	if GiftsService.CheckGift("The_Sleepless_Iron") then
		sleeplessIronTimer:Run()
	end
end)

net:Connect("EquipWeapon", module.EquipWeapon)
net:Connect("GetBlockedNerd", module.OnBlock)

signals.Shoot:Connect(function(value)
	if not value then
		return
	end
	mouseButton1Down = true
end)

signals.Parry:Connect(module.Block)
signals.SwitchWeapon:Connect(switchWeapon)
signals.ThrowWeapon:Connect(function()
	if module.currentWeapon then
		if GiftsService.CheckGift("TactiAwesome") then
			reload(true)
		elseif GiftsService.CheckGift("Tacticool") and reload() then
		elseif GiftsService.CheckGift("ReSoul") then
			reload(true)

			if ChanceService.checkChance(50, false) then
				soulsService.RemoveSoul(1)
			end
		else
			module.Throw()
		end
	else
		local conditions = acts.Condition.blacklist("Firing", "Throwing")

		acts:createTempAct("Reloading", ReloadDefault, conditions)
	end
end)

signals.DoWeaponAction:Connect(function(actionName, ...)
	return module[actionName](...)
end)

signals.AddAmmo:Connect(function(mult)
	mult = mult or 1
	local amount
	local baseAmmo

	if module.currentWeapon then
		baseAmmo = module.weaponData.Ammo
	else
		baseAmmo = 16
	end

	amount = math.max((baseAmmo * 0.2) * mult, 1)

	module.AddAmmo(amount)
end)

signals.AddCleaver:Connect(function()
	hasCleaver = true
	UIService.doUiAction("HUD", "UpdateGiftProgress", "Why did I take this?", 1)
end)

net:Connect("StartExitSequence", function()
	mouseButton1Down = false
end)

net:Connect("AwardKill", awardKill)

signals.PauseGame:Connect(function()
	isPaused = true
	mouseButton1Down = false

	for _, anim in pairs(animationService:getLoadedAnimations(viewmodel.Model)) do
		anim:AdjustSpeed(0)
	end
end)

signals.ResumeGame:Connect(function()
	isPaused = false

	for _, anim in pairs(animationService:getLoadedAnimations(viewmodel.Model)) do
		anim:AdjustSpeed(1)
	end
end)

signals.GrabSurroundingEnemies:Connect(function()
	for _, enemy in ipairs(CollectionService:GetTagged("Enemy")) do
		local playerPosition = player.Character:GetPivot().Position
		local enemyPosition = enemy:GetPivot().Position
		local distance = (playerPosition - enemyPosition).Magnitude

		if distance > 75 then
			continue
		end

		local humanoid = enemy:FindFirstChild("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end

		module.dealDamage(enemy:GetPivot(), enemy, 0, "Psychotherapy", "Grab", 100)
		local newHand = assets.Effects.GrabHand:Clone()
		newHand.Parent = workspace
		newHand:PivotTo(enemy:GetPivot() * CFrame.new(0, -5, 0))

		util.tween(newHand.Hand, TweenInfo.new(0.25), { Position = newHand.Hand.Position + Vector3.new(0, 5, 0) })

		Debris:AddItem(newHand, 5)
	end
end)

explosionService.explosiveHit:Connect(function(subject, preHealth, postHealth, damageDelt, source)
	local sourceIsWeapon = module.currentWeapon and source == module.currentWeapon.Name or source == "Default"

	if util.getSetting("Damage Numbers") then
		createDamageNumber(subject, damageDelt)
	end

	if preHealth > 0 then
		UIService.doUiAction("HUD", "ShowHit")

		if
			GiftsService.CheckGift("Burn_Hell")
			and ChanceService.checkChance(10, true)
			and not sourceIsWeapon
			and source ~= "ThrownWeapon"
		then
			net:RemoteEvent("Damage"):FireServer(subject, 0, "Fire")

			if GiftsService.CheckGift("Freeze_Heaven") and ChanceService.checkChance(10, true) then
				net:RemoteEvent("Damage"):FireServer(subject, 0, "Ice")
			end
		end

		if workspace:GetAttribute("Overcharge") >= 1 and not sourceIsWeapon then
			addToOvercharge(1)
		end
	end

	if preHealth > 0 and postHealth <= 0 then -- kill awarded
		awardKill(subject, subject:GetPivot().Position)
	end

	if sourceIsWeapon and source == "Concussion" and ChanceService.checkChance(15, true) then
		net:RemoteEvent("Damage"):FireServer(subject, 0, "Stun")
	end

	if sourceIsWeapon and source == "Dread Shot" then
		net:RemoteEvent("Damage"):FireServer(subject, 0, "Bile")
	end

	addToGib(subject:FindFirstChild("Humanoid"), subject, damageDelt)
	checkForGibs()
end)

net:Connect("ArenaBegun", function()
	if not GiftsService.CheckGift("Before_The_Storm") then
		return
	end

	UIService.doUiAction("HUD", "ActivateGift", "Before_The_Storm")

	if module.weaponData then
		local defWeapon = assets.Models.Weapons:FindFirstChild(module.currentWeapon.Name)
		local defWeaponData = require(defWeapon.Data)
		local magSize = defWeaponData.Ammo

		if currentAmmo >= magSize then
			return
		end

		module.UpdateAmmo(magSize)
	elseif currentAmmo < module.defaultMagSize then
		module.UpdateAmmo(module.defaultMagSize)
	end

	ComboService.RestartTimer()
end)

GiftsService.OnGiftAdded:Connect(function(gift)
	if gift == "Overcharge" then
		UIService.doUiAction("HUD", "ShowOvercharge")
	end
	if gift == "Mag_Launcher" or gift == "Burning_Souls" or gift == "Galvan_Gaze" then
		UIService.doUiAction("HUD", "UpdateGiftProgress", gift, 1)
		UIService.doUiAction("HUD", "ShowOvercharge", true)
		UIService.doUiAction("HUD", "UpdateOvercharge", 1, true)
	end

	if gift == "Dead_Bolt" then
		if module.currentWeapon and module.weaponData.Effect == "Ballistic" then
			UIService.doUiAction("HUD", "AssignDeadbolt", module.currentWeapon)
		elseif not module.currentWeapon then
			UIService.doUiAction("HUD", "AssignDeadbolt", defaultWeapon)
		end
	end

	if gift == "The_Sleepless_Iron" then
		sleeplessIronTimer:Reset()
	end
end)

GiftsService.OnGiftRemoved:Connect(function(gift)
	if gift == "Tacticool" then
		UIService.doUiAction("HUD", "ToggleReloadPrompt", false)
	end
	if gift == "Overcharge" then
		UIService.doUiAction("HUD", "HideOvercharge")
	end
	if gift == "Mag_Launcher" or gift == "Burning_Souls" or gift == "Galvan_Gaze" then
		UIService.doUiAction("HUD", "HideOvercharge", true)
	end
	if gift == "Dead_Bolt" then
		module.CloseDeadBolt()
	end
	if gift == "Purity" then
		module.purity = 0
	end
end)

signals.LoadSavedDataFromClient:Connect(function()
	if player:GetAttribute("furthestLevel") > 1 then
		module.HasHitMachine = true
	end
end)

return module
