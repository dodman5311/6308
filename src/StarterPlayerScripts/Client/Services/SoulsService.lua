local module = {
	Souls = 0,
	DropChance = 2,
	currentMult = 0,
}

--// Services
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local assets = ReplicatedStorage.Assets

--// Instances
local Globals = require(ReplicatedStorage.Shared.Globals)
local Timer = require(ReplicatedStorage.Vendor.Timer)
local player = Players.LocalPlayer
local CardService = require(player.PlayerScripts.Client.Services.CardService)

--// Modules
local ChanceService = require(Globals.Vendor.ChanceService)
local ComboService = require(Globals.Client.Services.ComboService)
local GiftsService = require(Globals.Client.Services.GiftsService)
local Signals = require(Globals.Shared.Signals)
local UIService = require(Globals.Client.Services.UIService)
local dropService = require(Globals.Shared.DropService)
local net = require(Globals.Packages.Net)
local util = require(Globals.Vendor.Util)

--// Values

local ironWillActive = false

--// Functions

function module.CalculateDropChance(chanceMod)
	local baseDropChance = module.DropChance
	if workspace:GetAttribute("Souls_Tier") >= 3 then
		baseDropChance += 0.75
	end

	chanceMod = chanceMod or 0
	local combo = math.clamp(ComboService.CurrentCombo, 1, 100)
	local chance = (baseDropChance * combo) + chanceMod
	--chance += ChanceService.getLuck()

	local soulCount = module.Souls + #CollectionService:GetTagged("SoulDrop")

	if module.Souls <= 0 and soulCount <= 1 then
		module.currentMult = 5

		if player.Character and player.Character:FindFirstChild("Humanoid") then
			module.currentMult += 5 - player.Character.Humanoid.Health
		end
		chance *= module.currentMult

		UIService.doUiAction(
			"HUD",
			"ShowSoulChanceMult",
			module.currentMult,
			workspace:GetAttribute("EnemiesInCombat") > 0
		)
	else
		module.currentMult = 0
		UIService.doUiAction("HUD", "ShowSoulChanceMult", module.currentMult, false)
	end

	chance /= (1 + TweenService:GetValue(soulCount / 15, Enum.EasingStyle.Quart, Enum.EasingDirection.In) * 5)

	if GiftsService.CheckGift("Drav_Is_Dead") then
		return 0, 0
	end

	local grappleDropChance = Timer:getTimer("BrickHookSoulChance")
	if grappleDropChance and grappleDropChance.IsRunning then
		chance += chance * 0.2
	end

	local wallDropChance = Timer:getTimer("CritSoulChance")
	if wallDropChance and wallDropChance.IsRunning then
		chance += chance * 0.1
	end

	chance += GiftsService.CheckCardStack("Ace_of_Hearts") * 5

	return chance, module.currentMult
end

local function playDropSound()
	util.PlaySound(assets.Sounds.SoulDropVoices, script, 0.1)
	util.PlaySound(assets.Sounds.SoulDrop, script, 0.1)
end

function module.DropSoul(position, chanceModifier)
	local chance = module.CalculateDropChance(chanceModifier)
	if not ChanceService.checkChance(chance) then
		return
	end

	playDropSound()

	local drop = dropService.CreateDrop(position, "Soul")
	drop.PrimaryPart.Sound:Play()
	drop:AddTag("SoulDrop")

	if GiftsService.CheckGift("Echoed_Souls") and ChanceService.checkChance(20, true) then
		local soulDrop = dropService.CreateDrop(position, "Soul")
		soulDrop.PrimaryPart.Sound:Play()
		Debris:AddItem(soulDrop, 5)

		soulDrop.PrimaryPart.Particles.Color = ColorSequence.new(Color3.fromRGB(240, 255, 76))
		UIService.doUiAction("HUD", "ActivateGift", "Echoed_Souls")
	end
end

local function checkProtected()
	local souls = module.Souls
	if GiftsService.CheckGift("Leach") or GiftsService.CheckGift("Drav_Is_Dead") then
		souls = 0
	end

	net:RemoteEvent("CheckProtected"):FireServer(souls, ironWillActive)
end

local function checkIronWill()
	ironWillActive = GiftsService.CheckGift("Iron_Will") and ChanceService.checkChance(20)

	UIService.doUiAction("HUD", "UpdateGiftProgress", "Iron_Will", ironWillActive and 1 or 0)

	checkProtected()
end

local function AddArmor(amount)
	local character = player.Character
	if not character then
		return
	end

	local humanoid = character:FindFirstChild("Humanoid")
	if not humanoid then
		return
	end

	net:RemoteEvent("AddArmor"):FireServer(amount)
end

function module.AddSoul(amount)
	if GiftsService.CheckGift("Drav_Is_Dead") then
		return
	end

	module.Souls += math.round(amount)
	UIService.doUiAction("HUD", "UpdateSouls", module.Souls)

	if GiftsService.CheckGift("Steel_Souls") and ChanceService.checkChance(30, true) then
		UIService.doUiAction("HUD", "ActivateGift", "Steel_Souls")
		AddArmor(1)
	end

	checkProtected()
end

function module.RemoveSoul(amount)
	if module.Souls <= 0 then
		return
	end

	module.Souls -= math.floor(amount)
	UIService.doUiAction("HUD", "UpdateSouls", module.Souls)

	checkProtected()
end

--// Main //--

Signals.AddArmor:Connect(function(amount)
	AddArmor(amount or 1)
end)
Signals.AddSoul:Connect(module.AddSoul)
Signals.RemoveSoul:Connect(module.RemoveSoul)

net:Connect("DropSoul", module.DropSoul)

net:RemoteFunction("GetSoulCount").OnClientInvoke = function()
	return module.Souls
end
net:Connect("DropArmor", function(position, chance)
	if chance and not ChanceService.checkChance(chance, true) then
		return
	end
	dropService.CreateDrop(position, "Armor")
end)

net:Connect("CheckProtected", function()
	assets.Sounds.Revive:Play()
	UIService.doUiAction("Effects", "Pulse", Color3.fromRGB(27, 255, 206), 0.75)

	if not ironWillActive then
		UIService.doUiAction("HUD", "RemoveSouls", 1)

		if ironWillActive then
			UIService.doUiAction("HUD", "ActivateGift", "Iron_Will")
			return
		end

		Signals.RemoveSoul:Fire(1)
		CardService:ClearCards()
	end

	if GiftsService.CheckGift("Unending_Fortress") and ChanceService.checkChance(25, true) then
		UIService.doUiAction("HUD", "ActivateGift", "Unending_Fortress")
		net:RemoteEvent("SetArmor"):FireServer(5)
	end

	if GiftsService.CheckGift("Psychotherapy") then
		print("BALLS")
		UIService.doUiAction("HUD", "ActivateGift", "Psychotherapy")
		Signals.GrabSurroundingEnemies:Fire()
	end

	checkIronWill()
end)

function module:OnSpawn()
	ironWillActive = false
	checkProtected()
end

function module:OnDied()
	module.RemoveSoul(module.Souls)
end

GiftsService.OnGiftAdded:Connect(function(gift)
	if gift == "Iron_Will" then
		checkIronWill()
	end

	if gift == "Drav_Is_Dead" or gift == "Leach" then
		checkProtected()
	end
end)

RunService.Heartbeat:Connect(function()
	module.CalculateDropChance()
end)

return module
