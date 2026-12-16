local module = {
	UpgradeIndex = 0,
	RemoveGifts = true,
}

--// Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// Instances
local CardService = require(script.Parent.CardService)
local Globals = require(ReplicatedStorage.Shared.Globals)
local codexService = require(Globals.Client.Services.CodexService)
local player = Players.LocalPlayer

--// Modules
local gifts = require(Globals.Shared.Gifts)
local net = require(Globals.Packages.Net)
local signal = require(ReplicatedStorage.Packages.Signal)
local signals = require(Globals.Signals)

local UIService = require(Globals.Client.Services.UIService)

--// Values

module.AquiredGifts = {}
module.ActiveGift = ""

module.OnGiftAdded = signal.new()
module.OnGiftRemoved = signal.new()

function module.CheckGift(giftName)
	return table.find(module.AquiredGifts, giftName)
end

function module.CheckCardStack(cardName: string): number
	return CardService:CheckCardStack(cardName)
end

function module.AddGift(gift, loaded)
	if module.CheckGift(gift) or module.CheckGift("Drav_Is_Dead") then
		return
	end

	table.insert(module.AquiredGifts, gift)

	local giftData = gifts.Perks[gift]
	if not giftData then
		giftData = gifts.Upgrades[gift]
	end
	if not giftData then
		giftData = gifts.Specials[gift]
	end
	if not giftData then
		return
	end

	if table.find(giftData.Catagories, "Luck") then
		task.spawn(function()
			codexService.AddEntry("Luck")
		end)
	end

	UIService.doUiAction("HUD", "AddGift", giftData.Icon, gift)
	module.OnGiftAdded:Fire(gift, giftData, loaded)
	net:RemoteEvent("GiftAdded"):FireServer(gift, giftData)
end

local function ClearGifts()
	for _, gift in ipairs(module.AquiredGifts) do
		module.OnGiftRemoved:Fire(gift)
		net:RemoteEvent("GiftRemoved"):FireServer(gift)
	end

	module.AquiredGifts = {}
	UIService.doUiAction("HUD", "ClearGifts")
end

function module:OnDied()
	if not player:GetAttribute("RetryAllowed") then
		ClearGifts()
	end
end

--signals.AddGift:Connect(AddGift)
signals.ClearGifts:Connect(ClearGifts)

return module
