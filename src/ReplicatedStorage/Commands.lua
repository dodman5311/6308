local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Globals = require(ReplicatedStorage.Shared.Globals)
local gifts = require(Globals.Shared.Gifts)

local signals = require(Globals.Shared.Signals)

local function convertToArray(dictionary)
	local array = {}

	for name, _ in pairs(dictionary) do
		table.insert(array, name)
	end

	return array
end

local commands = {

	Player = {

		God_Mode = {

			Parameters = function()
				return {
					{ Name = "Player", Options = Players:GetPlayers() },
					{ Name = "Enable", Options = { true, false } },
				}
			end,

			PlayersWithGodMode = {},

			ExecuteServer = function(self, _, Player, Value)
				if not Player then
					return
				end

				if not Player.Character then
					return Player.Name .. "'s character does not exist"
				end
				local humanoid = Player.Character:FindFirstChild("Humanoid")
				if not humanoid then
					return Player.Name .. " missing humanoid"
				end

				if Value then
					self.PlayersWithGodMode[Player] = humanoid.HealthChanged:Connect(function()
						humanoid.Health = humanoid.MaxHealth
					end)
					print("God mode enabled for " .. Player.Name)
				elseif self.PlayersWithGodMode[Player] then
					self.PlayersWithGodMode[Player]:Disconnect()
					print("God mode disabled for " .. Player.Name)
				end
			end,
		},

		Set_Player_Health = {

			Parameters = function()
				return {
					{ Name = "Player", Options = Players:GetPlayers() },
					{ Name = "Set Max", Options = { true, false } },
					{ Name = "Amount", Options = { "_Input" } },
				}
			end,

			ExecuteServer = function(_, _, Player, setMax, Value)
				if not Player or not Value or not tonumber(Value) then
					return
				end
				if not Player.Character then
					return Player.Name .. "'s character does not exist"
				end
				local humanoid = Player.Character:FindFirstChild("Humanoid")
				if not humanoid then
					return Player.Name .. " missing humanoid"
				end

				if setMax then
					humanoid.MaxHealth = tonumber(Value)
				end

				humanoid.Health = tonumber(Value)

				print(Player.Name .. "'s health set to " .. Value)
			end,
		},

		Reset_Progress = {

			Parameters = function()
				return {
					{ Name = "Player", Options = Players:GetPlayers() },
					{ Name = "Confrim", Options = { true, false } },
				}
			end,

			ExecuteServer = function(self, _, Player, Value)
				if not Value or not Player then
					return
				end
				local dataStore = require(Globals.Server.Services.DataStore)

				dataStore.SaveData(Player, "PlayerCodex", {})
				dataStore.SaveData(Player, "PlayerDeathCount", 0)
				dataStore.SaveData(Player, "PlayerFurthestLevel", 0)
				dataStore.SaveData(Player, "PlayerGameState", {})
				dataStore.SaveData(Player, "PlayerSettings", {})
				dataStore.SaveData(Player, "PlayerStoredScore", 0)
				dataStore.SaveData(Player, "PlayerTotalScore", 0)
				dataStore.SaveData(Player, "PlayerInventory", {})
				dataStore.SaveData(Player, "ShopUpgrades", {})
				dataStore.SaveData(Player, "FunBucks", 0)
				Player:SetAttribute("FunBucks", 0)
				dataStore.SaveData(Player, "CodesRedeemed", {})
			end,
		},
	},

	Resources = {

		Set_Coins = {
			Parameters = function()
				return {
					{ Name = "Amount", Options = { "_Input" } },
				}
			end,

			ExecuteServer = function(_, _, amount)
				if not amount or not tonumber(amount) then
					return
				end
				workspace:SetAttribute("TotalScore", tonumber(amount))

				print("coins set to " .. amount)
			end,
		},

		-- ["Simulate_Progression_(Depricated)"] = {
		-- 	Parameters = function()
		-- 		return {
		-- 			{ Name = "Levels Passed", Options = { "_Input" } },
		-- 			{ Name = "Combat Level (1 - 5)", Options = { "_Input" } },
		-- 		}
		-- 	end,

		-- 	ExecuteClient = function(_, levelsPassed, combatLevel)
		-- 		local GiftsService = require(Players.LocalPlayer.PlayerScripts.Client.Services.GiftsService)

		-- 		local weapons = require(Globals.Client.Controllers.WeaponController)
		-- 		local kiosk = require(ReplicatedStorage.Gui.Kiosk)
		-- 		local chanceService = require(Globals.Vendor.ChanceService)

		-- 		local perkIndexes = {}
		-- 		local upgradeIndexes = {}

		-- 		for index, _ in pairs(gifts.Perks) do
		-- 			table.insert(perkIndexes, index)
		-- 		end

		-- 		for index, _ in pairs(gifts.Upgrades) do
		-- 			table.insert(upgradeIndexes, index)
		-- 		end

		-- 		for level = 1, levelsPassed do
		-- 			local isUpgrade = math.random(0, 100) <= 35
		-- 			local randomGift

		-- 			if isUpgrade then
		-- 				randomGift = upgradeIndexes[math.random(1, #upgradeIndexes)]
		-- 			else
		-- 				randomGift = perkIndexes[math.random(1, #perkIndexes)]
		-- 			end

		-- 			GiftsService.AddGift(randomGift)

		-- 			if level == 3 then
		-- 				GiftsService.AddGift("Master_Scouting")
		-- 			end

		-- 			if level == 5 then
		-- 				local r = math.random(1, 3)

		-- 				if r == 1 then
		-- 					GiftsService.AddGift("Brick_Hook")
		-- 				elseif r == 2 then
		-- 					GiftsService.AddGift("Righteous_Motion")
		-- 				elseif r == 3 then
		-- 					GiftsService.AddGift("Spiked_Sabatons")
		-- 				end
		-- 			end

		-- 			if level == 7 then
		-- 				GiftsService.AddGift("Overcharge")
		-- 			end

		-- 			if level == 10 then
		-- 				local r = math.random(1, 3)

		-- 				if r == 1 then
		-- 					GiftsService.AddGift("Galvan_Gaze")
		-- 				elseif r == 2 then
		-- 					GiftsService.AddGift("Mag_Launcher")
		-- 				elseif r == 3 then
		-- 					GiftsService.AddGift("Burning_Souls")
		-- 				end
		-- 			end

		-- 			if level == 13 then
		-- 				GiftsService.AddGift("Maidenless")
		-- 			end

		-- 			for _ = 1, combatLevel do
		-- 				local result = kiosk.getRandomGiftFromLocalList()

		-- 				if result == "Perk_Ticket" then
		-- 					local randomTicketGift

		-- 					if math.random(0, 100) <= 25 then
		-- 						randomTicketGift = upgradeIndexes[math.random(1, #upgradeIndexes)]
		-- 					else
		-- 						randomTicketGift = perkIndexes[math.random(1, #perkIndexes)]
		-- 					end

		-- 					GiftsService.AddGift(randomTicketGift)
		-- 				elseif result == "Clover" then
		-- 					chanceService.luck += 1
		-- 				elseif result == "Large_Clover" then
		-- 					chanceService.luck += 2
		-- 				elseif result == "Riflemans_Crit" then
		-- 					weapons.critChances.AR += 1
		-- 				elseif result == "Breachers_Crit" then
		-- 					weapons.critChances.Shotgun += 1
		-- 				elseif result == "Gun_Slingers_Crit" then
		-- 					weapons.critChances.Pistol += 1
		-- 				elseif result == "Knights_Crit" then
		-- 					weapons.critChances.Melee += 1
		-- 				end
		-- 			end
		-- 		end

		-- 		signals.AddSoul:Fire(math.random(3, 6))
		-- 	end,
		-- },

		["Simulate_Progression"] = {
			Parameters = function()
				return {
					{ Name = "Act", Options = { "_Input" } },
					{ Name = "Level", Options = { "_Input" } },
					{ Name = "Combat Level (1 - 10)", Options = { "_Input" } },
				}
			end,

			ExecuteServer = function(_, player, stage_number, level_number)
				if
					not player
					or not stage_number
					or not tonumber(stage_number)
					or not level_number
					or not tonumber(level_number)
				then
					return
				end

				local stage = tonumber(stage_number)
				local level = tonumber(level_number) - 1

				local mapService = require(Globals.Services.MapService)

				mapService.CurrentStage = stage
				mapService.CurrentLevel = level

				require(Globals.Shared.ExitSequence).Exit(player, os.clock(), stage, level)
			end,

			ExecuteClient = function(_, act, level, combatLevel)
				if not act or not level or not combatLevel then
					return
				end
				local GiftsService = require(Players.LocalPlayer.PlayerScripts.Client.Services.GiftsService)
				local Signals = require(script.Parent.Signals)
				local Kiosk = require(ReplicatedStorage.Gui.Kiosk)
				local SoulsService = require(Globals.Client.Services.SoulsService)
				local Net = require(ReplicatedStorage.Packages.Net)
				local uiService = require(Globals.Client.Services.UIService)

				local perkIndexes = {}
				local upgradeIndexes = {}

				for index, _ in pairs(gifts.Perks) do
					table.insert(perkIndexes, index)
				end

				for index, _ in pairs(gifts.Upgrades) do
					table.insert(upgradeIndexes, index)
				end

				local RunStats = {
					DealsBought = 0,
					RollsBought = 0,
					PerkTicketsUsed = 0,
					EnemiesKilled = 0,
					SoulsAwarded = 0,
				}

				local coins = 0
				local weapons = Globals.Assets.Models.Weapons:GetChildren()

				local selectedWeapon = weapons[math.random(1, #weapons)]
				signals.DoWeaponAction:Fire("EquipWeapon", selectedWeapon.Name)

				for cStage = 1, act do
					local maxLevel = (cStage == act) and level or 5

					for cLevel = 1, maxLevel do -- 10 - 40 / 30 - 90
						Kiosk.resetDOTD()

						-- Kill enemies
						local minEnemySpawnCount = cLevel * 10
						local maxEnemySpawnCount = (cLevel + 4) * 10
						local enemySpawnCount = math.random(minEnemySpawnCount, maxEnemySpawnCount)

						RunStats.EnemiesKilled += enemySpawnCount

						local maxCombo = math.random(1, math.ceil(enemySpawnCount * (combatLevel / 10)))
						local soulCount = math.random(1, math.ceil(maxCombo * (combatLevel / 10)))
						Signals.AddSoul:Fire(soulCount)
						RunStats.SoulsAwarded += soulCount

						local score = 200 + (maxCombo * 10)

						-- Beat arenas
						for _ = 1, math.random(0, 4) do
							if Random.new():NextNumber(0, 100) <= 15 then
								Signals.AddTicket:Fire(1)
							end
						end

						-- Visit Kiosk
						if Kiosk.BuyDOTD() then
							RunStats.DealsBought += 1
						end

						local soulsLeft = SoulsService.Souls - math.random(4, 8)

						for _ = 1, soulsLeft do
							local kRollName = Kiosk.getRandomGift()
							Kiosk.applyGiftChange(kRollName)
							SoulsService.RemoveSoul(1)

							RunStats.RollsBought += 1
						end

						local categories = {
							"Arsenal",
							"Luck",
							"Soul",
							"Tactical",
						}

						for _ = 1, Kiosk.tickets do
							RunStats.PerkTicketsUsed += 1

							local categoryIndex = math.random(1, 4)
							local perkTicketGift = Kiosk.getRandomGift(categories[categoryIndex])

							GiftsService.AddGift(perkTicketGift)
						end

						Kiosk.tickets = 0

						-- Visit Drav

						coins += score
						Net:RemoteEvent("SetCoins"):FireServer(coins)

						if soulsLeft >= 2 then
							local isUpgrade = math.random(0, 1) == 1
							local randomGift

							if isUpgrade then
								randomGift = upgradeIndexes[math.random(1, #upgradeIndexes)]
							else
								randomGift = perkIndexes[math.random(1, #perkIndexes)]
							end

							GiftsService.AddGift(randomGift)

							if isUpgrade then
								SoulsService.RemoveSoul(SoulsService.Souls)
							else
								SoulsService.RemoveSoul(SoulsService.Souls / 2)
							end
						else
							SoulsService.RemoveSoul(SoulsService.Souls)
						end

						if score >= 300 then
							local soulAmount = math.floor((score - 300) / 100) + 1
							Signals.AddSoul:Fire(soulAmount)
						end

						-- special perks

						if cLevel == 3 then
							if cStage == 1 then
								GiftsService.AddGift("Master_Scouting")
							elseif cStage == 2 then
								GiftsService.AddGift("Overcharge")
							elseif cStage == 3 then
								GiftsService.AddGift("Maidenless")
							end
						end

						if cLevel == 5 then
							local r = math.random(1, 3)

							if cStage == 1 then
								if r == 1 then
									GiftsService.AddGift("Brick_Hook")
								elseif r == 2 then
									GiftsService.AddGift("Righteous_Motion")
								elseif r == 3 then
									GiftsService.AddGift("Spiked_Sabatons")
								end
							elseif cStage == 2 then
								if r == 1 then
									GiftsService.AddGift("Galvan_Gaze")
								elseif r == 2 then
									GiftsService.AddGift("Mag_Launcher")
								elseif r == 3 then
									GiftsService.AddGift("Burning_Souls")
								end
							end
						end

						-- open requiem shop

						uiService.doUiAction("Requiem", "ShowRequiemShop")
					end
				end

				print(RunStats)
			end,
		},

		Set_Crit = {
			Parameters = function()
				return {
					{ Name = "Category", Options = { "AR", "Shotgun", "Pistol", "Melee" } },
					{ Name = "Amount", Options = { "_Input" } },
				}
			end,

			ExecuteClient = function(_, category, amount)
				if not category or not amount or not tonumber(amount) then
					return
				end
				local weapons = require(Globals.Client.Controllers.WeaponController)
				weapons.critChances[category] = tonumber(amount)

				print(category .. " crits set to " .. amount)
			end,
		},

		Set_Ammo = {
			Parameters = function()
				return {
					{ Name = "Amount", Options = { "_Input" } },
				}
			end,

			ExecuteClient = function(_, amount)
				if not amount or not tonumber(amount) then
					return
				end
				signals.DoWeaponAction:Fire("UpdateAmmo", tonumber(amount))
				print("Ammo set to " .. amount)
			end,
		},

		Give_Souls = {
			Parameters = function()
				return {
					{ Name = "Amount", Options = { "_Input" } },
				}
			end,

			ExecuteClient = function(_, amount)
				if not amount or not tonumber(amount) then
					return
				end

				signals.AddSoul:Fire(tonumber(amount))
				print(amount .. " Souls given")
			end,
		},

		Set_Luck = {
			Parameters = function()
				return {
					{ Name = "Amount", Options = { "_Input" } },
				}
			end,

			ExecuteClient = function(_, amount)
				if not amount or not tonumber(amount) then
					return
				end
				require(Globals.Vendor.ChanceService).luck = tonumber(amount)

				print("Luck set to " .. amount)
			end,
		},

		Give_Perk_Ticket = {

			Parameters = function()
				return {
					{ Name = "Amount", Options = { "_Input" } },
				}
			end,

			ExecuteClient = function(_, amount)
				if not amount or not tonumber(amount) then
					return
				end
				local kiosk = require(ReplicatedStorage.Gui.Kiosk)

				kiosk.tickets += tonumber(amount)

				print(amount .. " Perk Tickets given")
			end,
		},

		Give_Weapon = {
			Parameters = function()
				return {
					{ Name = "Weapon", Options = Globals.Assets.Models.Weapons:GetChildren() },
					{ Name = "Element", Options = { "None", "Fire", "Electricity", "Soul", "Ice" } },
				}
			end,

			ExecuteClient = function(_, Weapon, element)
				if not Weapon then
					return
				end

				if element == "None" then
					element = nil
				end

				signals.DoWeaponAction:Fire("EquipWeapon", Weapon.Name, nil, element)
				print(Weapon.Name .. " Given")
			end,
		},

		Complete_Codex = {
			Parameters = function()
				return {}
			end,

			ExecuteClient = function()
				local codex = require(Globals.Shared.Codex)
				local codexService = require(Globals.Client.Services.CodexService)

				for i, _ in pairs(codex) do -- add all entries for testing
					codexService.AddEntry(i, true)
				end

				print("All codex entries have been added")
			end,
		},

		Set_Player_Armor = {

			Parameters = function()
				return {
					{ Name = "Player", Options = Players:GetPlayers() },
					{ Name = "Set Max", Options = { true, false } },
					{ Name = "Amount", Options = { "_Input" } },
				}
			end,

			ExecuteServer = function(_, _, Player, setMax, Value)
				if not Player or not Value or not tonumber(Value) then
					return
				end
				if not Player.Character then
					return Player.Name .. "'s character does not exist"
				end
				local humanoid = Player.Character:FindFirstChild("Humanoid")
				if not humanoid then
					return Player.Name .. " missing humanoid"
				end

				if setMax then
					humanoid:SetAttribute("MaxArmor", tonumber(Value))
				end

				humanoid:SetAttribute("Armor", tonumber(Value))

				print(Player.Name .. "'s armor set to " .. Value)
			end,
		},
	},

	Perks = {
		Give_Random_Perks = {
			Parameters = function()
				return {
					{ Name = "Amount", Options = { "_Input" } },
				}
			end,

			ExecuteClient = function(_, amount)
				if not amount or not tonumber(amount) then
					return
				end

				local GiftsService = require(Players.LocalPlayer.PlayerScripts.Client.Services.GiftsService)
				local perkIndexes = {}
				local upgradeIndexes = {}

				for index, _ in pairs(gifts.Perks) do
					table.insert(perkIndexes, index)
				end

				for index, _ in pairs(gifts.Upgrades) do
					table.insert(upgradeIndexes, index)
				end

				for _ = 1, amount do
					local isUpgrade = math.random(0, 100) <= 35
					local randomGift

					if isUpgrade then
						randomGift = upgradeIndexes[math.random(1, #upgradeIndexes)]
					else
						randomGift = perkIndexes[math.random(1, #perkIndexes)]
					end

					GiftsService.AddGift(randomGift)
				end

				print(amount .. " random perk(s) given")
			end,
		},

		Give_All_Perks = {
			Parameters = function()
				return {
					{ Name = "Perk Types", Options = { "Superior", "Inferior", "All" } },
				}
			end,

			ExecuteClient = function(_, types)
				if not types then
					return
				end
				local GiftsService = require(Players.LocalPlayer.PlayerScripts.Client.Services.GiftsService)

				if types == "All" or types == "Superior" then
					for index, _ in pairs(gifts.Upgrades) do
						GiftsService.AddGift(index)
					end
				end

				if types == "All" or types == "Inferior" then
					for index, _ in pairs(gifts.Perks) do
						GiftsService.AddGift(index)
					end
				end

				print(types .. " perks given")
			end,
		},

		Give_Inferior = {

			Parameters = function()
				return {
					{ Name = "Perk", Options = convertToArray(gifts.Perks) },
				}
			end,

			ExecuteClient = function(_, perk)
				if not perk then
					return
				end
				local GiftsService = require(Players.LocalPlayer.PlayerScripts.Client.Services.GiftsService)
				GiftsService.AddGift(perk)

				print(perk .. " given")
			end,
		},

		Give_Superior = {

			Parameters = function()
				return {
					{ Name = "Perk", Options = convertToArray(gifts.Upgrades) },
				}
			end,

			ExecuteClient = function(_, perk)
				if not perk then
					return
				end
				local GiftsService = require(Players.LocalPlayer.PlayerScripts.Client.Services.GiftsService)
				GiftsService.AddGift(perk)

				print(gifts)

				print(perk .. " given")
			end,
		},

		Give_Special = {
			Parameters = function()
				return {
					{ Name = "Perk", Options = convertToArray(gifts.Specials) },
				}
			end,

			ExecuteClient = function(_, perk)
				if not perk then
					return
				end
				local GiftsService = require(Players.LocalPlayer.PlayerScripts.Client.Services.GiftsService)
				GiftsService.AddGift(perk)

				print(perk .. " given")
			end,
		},
	},

	Game = {
		Play_Sound = {
			Parameters = function()
				local assets = game:GetService("ReplicatedStorage").Assets:GetDescendants()
				local enemies = game:GetService("ReplicatedStorage").Enemies:GetDescendants()
				local getSounds = {}

				for _, v in ipairs(assets) do
					if not v:IsA("Sound") or v:FindFirstAncestor("Music") then
						continue
					end

					table.insert(getSounds, v)
				end

				for _, v in ipairs(enemies) do
					if not v:IsA("Sound") then
						continue
					end

					table.insert(getSounds, v)
				end

				return {
					{
						Name = "Sound To Play",
						Options = getSounds,
						Sub = function(option)
							local parent = option:FindFirstAncestorOfClass("Model")
								or option:FindFirstAncestorOfClass("Folder")

							return parent and parent.Name or ""
						end,
					},
					{ Name = "Volume", Options = { "_Input" } },
				}
			end,

			ExecuteClient = function(_, sound, volume)
				if not sound or not volume or not tonumber(volume) then
					return
				end

				local util = require(Globals.Vendor.Util)

				local soundToPlay = util.PlaySound(sound, script)
				soundToPlay.Volume = tonumber(volume)
				soundToPlay.Looped = false

				print(sound.Name .. " played")
			end,
		},

		TP_To_Spawn = {
			Parameters = function()
				return {
					{ Name = "Player", Options = Players:GetPlayers() },
				}
			end,

			ExecuteServer = function(_, _, Player)
				if not Player or not Player.Character then
					return
				end

				local spawnLocation = workspace:WaitForChild("SpawnLocation")

				if not spawnLocation then
					return
				end
				Player.Character:PivotTo(spawnLocation:GetPivot() * CFrame.new(0, 3, 0))
				print(Player .. " teleported to spawn")
			end,
		},

		LoadMap = {

			Parameters = function()
				return {
					{ Name = "Map Style", Options = { "Linear", "Non_Linear" } },
					{ Name = "Map Size", Options = { "_Input" } },
				}
			end,

			ExecuteServer = function(_, _, style, size)
				if not style or not size or not tonumber(size) then
					return
				end
				signals["GenerateMap"]:Fire(style, tonumber(size))
				print("Map generated")
			end,
		},

		LoadInterior = {
			Parameters = function()
				return {
					{ Name = "Interior Size", Options = { "_Input" } },
					{ Name = "Teleport To", Options = { true, false } },
				}
			end,

			ExecuteServer = function(_, player, size, tp)
				if not player or not player.Character or not size or not tonumber(size) then
					return
				end

				local mapService = require(Globals.Services.MapService)
				mapService.loadInterior(size)

				if tp then
					player.Character:PivotTo(CFrame.new(0, 10000, 0))
				end
			end,
		},

		ClearEnemies = {

			Parameters = function()
				return {
					{ Name = "Clear all", Options = { true, false } },
					{ Name = "Enemies to clear", Options = { "_Input" } },
				}
			end,

			ExecuteServer = function(_, _, clearAll, toClear)
				local collectionService = game:GetService("CollectionService")

				for _, enemy in ipairs(collectionService:GetTagged("Enemy")) do
					if enemy.Name ~= toClear and not clearAll then
						continue
					end

					enemy:Destroy()
				end

				if toClear and not clearAll then
					print(toClear .. "s cleared")
				else
					print("enemiess cleared")
				end
			end,
		},

		ProceedToLevel = {

			Parameters = function()
				return {
					{ Name = "Act number", Options = { "_Input" } },
					{ Name = "Level number", Options = { "_Input" } },
					{ Name = "To Reqiuem", Options = { false, true } },
				}
			end,

			ExecuteServer = function(_, player, stage_number, level_number, toReq: boolean?)
				if
					not player
					or not stage_number
					or not tonumber(stage_number)
					or not level_number
					or not tonumber(level_number)
				then
					return
				end

				local stage = tonumber(stage_number)
				local level = tonumber(level_number) - 1

				local mapService = require(Globals.Services.MapService)

				mapService.CurrentStage = stage
				mapService.CurrentLevel = level

				local bossBeaten
				if toReq then
					bossBeaten = "A prayer is spoken"
				end

				require(Globals.Shared.ExitSequence).Exit(player, os.clock(), stage, level, bossBeaten)
			end,
		},

		DropSoul = {

			Parameters = function()
				return {
					{ Name = "Amount", Options = { "_Input" } },
					{ Name = "DistanceFromCamera", Options = { "_Input" } },
				}
			end,

			ExecuteClient = function(_, amnt, dist)
				if not amnt or not dist or not tonumber(amnt) or not tonumber(dist) then
					return
				end
				amnt = tonumber(amnt) or 1
				dist = tonumber(dist) or 25

				local ss = require(Globals.Client.Services.SoulsService)
				for _ = 1, amnt do
					ss.DropSoul((workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -dist)).Position, 1000)
				end
			end,
		},

		SpawnEnemy = {
			Parameters = function()
				local enemies = game:GetService("ReplicatedStorage").Enemies:GetDescendants()
				local getEnemies = {}

				for _, v in ipairs(enemies) do
					if not v:IsA("Model") or v:FindFirstAncestorOfClass("Model") then
						continue
					end

					table.insert(getEnemies, v)
				end

				return {
					{ Name = "Enemy", Options = getEnemies },
					{ Name = "Amount", Options = { "_Input" } },
					{ Name = "TeamName", Options = { "Player", "Enemies" } },
				}
			end,

			ExecuteServer = function(_, player, Enemy, amount: number?, teamName: string?)
				if not Enemy then
					return
				end

				local character = player.Character
				if not character then
					return
				end

				local hnpcs = require(Globals.Server.HandleNpcs)

				local distance = 10

				if Enemy.Name == "Visage Of False Hope" then
					distance = 50
				end

				if amount then
					for _ = 1, amount do
						local npc = hnpcs.new(Enemy.Name)
						npc:Spawn(character:GetPivot() * CFrame.new(0, 1, -distance))

						if teamName then
							npc:SetTeam(teamName)
						end
					end
				else
					local npc = hnpcs.new(Enemy.Name)
					npc:Spawn(character:GetPivot() * CFrame.new(0, 1, -distance))

					if teamName then
						npc:SetTeam(teamName)
					end
				end
			end,
		},

		["Hampter_Mode!"] = {

			Parameters = function()
				return {
					{ Name = "Are you sure?", Options = { true, false } },
					{ Name = "Are you really sure?", Options = { true, false } },
					{ Name = "This can't be undone.", Options = { "Do it!", "Nevermind" } },
				}
			end,

			ExecuteServer = function(_, g, g1, g2)
				if not g or not g1 then
					return
				end

				if not g2 or g2 == "Nevermind" then
					return
				end

				require(Globals.Server.HandleNpcs).enableHampterMode()
			end,
		},
	},

	UI = {

		Show_Delivery = {

			Parameters = function()
				return {}
			end,

			ExecuteClient = function()
				local soulsService = require(Globals.Client.Services.SoulsService)
				local uiService = require(Globals.Client.Services.UIService)
				uiService.doUiAction("DeliveryUi", "ShowScreen", soulsService.Souls)
			end,
		},

		Show_Intro = {

			Parameters = function()
				return {
					{
						Name = "Boss",
						Options = {
							"Keeper Of The Third Law",
							"Visage Of False Hope",
							"Right Hand Of Iron",
							"Tarnished Son Of Iron",
						},
					},
				}
			end,

			ExecuteClient = function(_, boss)
				if not boss then
					return
				end

				local MusicService = require(Globals.Client.Services.MusicService)
				local uiService = require(Globals.Client.Services.UIService)
				MusicService.stopMusic()

				uiService.doUiAction("BossIntro", "ShowIntro", boss)
			end,
		},

		Show_Defeated = {

			Parameters = function()
				return {
					{
						Name = "Boss",
						Options = {
							"Keeper Of The Third Law",
							"Phillip The Everlasting",
							"Visage Of False Hope",
							"Specimen #09",
						},
					},
				}
			end,

			ExecuteClient = function(_, boss)
				if not boss then
					return
				end

				local uiService = require(Globals.Client.Services.UIService)

				uiService.doUiAction("BossIntro", "ShowCompleted", boss)
			end,
		},

		Show_Death = {

			Parameters = function()
				return {}
			end,

			ExecuteClient = function()
				require(Globals.Client.Services.UIService).doUiAction("DeathScreen", "ShowDeathScreen")
			end,
		},

		Show_Kiosk = {

			Parameters = function()
				return {}
			end,

			ExecuteClient = function()
				local soulsService = require(Globals.Client.Services.SoulsService)
				local uiService = require(Globals.Client.Services.UIService)
				uiService.doUiAction("Kiosk", "ShowScreen", soulsService.Souls)
			end,
		},

		Show_Kiosk_Auto = {

			Parameters = function()
				return {}
			end,

			ExecuteClient = function()
				local soulsService = require(Globals.Client.Services.SoulsService)
				local uiService = require(Globals.Client.Services.UIService)
				uiService.doUiAction("Kiosk", "ShowScreen", soulsService.Souls, true)
			end,
		},

		Show_Requiem_Shop = {

			Parameters = function()
				return {
					{ Name = "Confirm", Options = { true, false } },
				}
			end,

			ExecuteClient = function(_, confirm)
				local uiService = require(Globals.Client.Services.UIService)

				if confirm then
					uiService.doUiAction("Requiem", "ShowRequiemShop")
				else
					uiService.doUiAction("Requiem", "HideRequiemShop")
				end
			end,
		},

		Notify = {
			Parameters = function()
				return {
					{ Name = "NotifyAction", Options = { "ArenaBegun", "ArenaComplete" } }, -- fill in
				}
			end,

			ExecuteClient = function(_, NotifyAction)
				local uiService = require(Globals.Client.Services.UIService)
				uiService.doUiAction("Notify", NotifyAction)
			end,
		},
	},

	Cards = {
		AddCard = {
			Parameters = function()
				local pack = require(ReplicatedStorage.PerkPacks).RoyalFlush
				local cards = convertToArray(table.clone(pack.Superior))
				for i, _ in pairs(pack.Inferior) do
					table.insert(cards, i)
				end

				return {
					{
						Name = "Card",
						Options = cards,
					},
				}
			end,

			ExecuteClient = function(_, perk)
				if not perk then
					return
				end
				local GiftsService = require(Players.LocalPlayer.PlayerScripts.Client.Services.CardService)
				GiftsService:AddCard(perk)

				print(perk .. " given")
			end,
		},

		ClearCards = {
			Parameters = function()
				return {}
			end,

			ExecuteClient = function()
				local GiftsService = require(Players.LocalPlayer.PlayerScripts.Client.Services.CardService)
				GiftsService:ClearCards()

				print("Cards Cleared")
			end,
		},
	},
}

return commands
