local module = {
	gameState = {},
}

--// Services
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// Instances
local Globals = require(ReplicatedStorage.Shared.Globals)

--// Modules
local mapService = require(Globals.Server.Services.MapService)
local net = require(Globals.Packages.Net)

--// Values

local reconciliationFunctions = {}

--// Functions
local function LoadData(player: Player, dataStore: DataStore) -- load data
	local foundData

	local success, errorMessage = pcall(function()
		foundData = dataStore:GetAsync("Pizza_Guy_" .. player.UserId)
	end)
	if not success then
		warn("Failed to load " .. dataStore.Name, errorMessage)
	else
		return foundData
	end
end

local function SaveToStore(player: Player, dataStore: DataStore, value)
	local success, errorMessage = pcall(function()
		dataStore:SetAsync("Pizza_Guy_" .. player.UserId, value)
	end)
	if not success then
		if dataStore then
			warn("Failed to save " .. dataStore.Name)
		end

		warn(errorMessage)
	end
end

function module.SaveData(player, dataStoreName, value)
	print(dataStoreName, value)
	local startTime = os.clock()

	local dataStore = DataStoreService:GetDataStore(dataStoreName)
	SaveToStore(player, dataStore, value)

	print(dataStoreName, "saved in", os.clock() - startTime)
end

local function RunReconciliation(gamestate)
	local verion = gamestate.Version or 0
end

function module.LoadGameData(player)
	local startTime = os.clock()

	local gameState = LoadData(player, DataStoreService:GetDataStore("PlayerGameState")) or {}
	RunReconciliation(gameState)

	local deathCount = LoadData(player, DataStoreService:GetDataStore("PlayerDeathCount")) or 0
	local storedScore = LoadData(player, DataStoreService:GetDataStore("PlayerStoredScore")) or 0
	local totalScore = LoadData(player, DataStoreService:GetDataStore("PlayerTotalScore")) or 0

	local inventory = LoadData(player, DataStoreService:GetDataStore("PlayerInventory")) or {}

	local upgrades = LoadData(player, DataStoreService:GetDataStore("ShopUpgrades")) or {}
	local gameSettings = LoadData(player, DataStoreService:GetDataStore("PlayerSettings")) or {}

	local furthestLevel = LoadData(player, DataStoreService:GetDataStore("PlayerFurthestLevel")) or 0
	local retryAllowed = LoadData(player, DataStoreService:GetDataStore("RetryAllowed") or false)
	local codex = LoadData(player, DataStoreService:GetDataStore("PlayerCodex")) or {}

	player:SetAttribute("furthestLevel", furthestLevel)

	module.gameState = gameState

	mapService.CurrentStage = math.floor(gameState["Stage"] and math.max(gameState["Stage"], 1) or 1)
	mapService.CurrentLevel = math.floor(gameState["Level"] and math.max(gameState["Level"], 1) or 1)

	player:SetAttribute("MaxHealth", 5)
	player:SetAttribute("StartingMaxHealth", gameState["MaxHealth"] or 5)

	workspace:SetAttribute("IsLapping", module.gameState["IsLapping"] or false)
	workspace:SetAttribute("TotalScore", totalScore)
	workspace:SetAttribute("StoredScore", storedScore)
	workspace:SetAttribute("DeathCount", deathCount)

	for upgradeName, upgradeValue in pairs(upgrades) do
		workspace:SetAttribute(upgradeName, upgradeValue)
	end

	mapService.proceedToNext(nil, true)

	net:RemoteEvent("LoadData"):FireClient(player, upgrades, gameState, gameSettings, codex, inventory, retryAllowed)
	return os.clock() - startTime
end

function module.getStageState()
	return module.gameState
end

-- mapService.onLevelPassed:Connect(function(player, gameState)
-- 	SaveData(player, "PlayerGameState", gameState)
-- end)

function module.saveFurthestLevel(player)
	local totalLevel = workspace:GetAttribute("TotalLevel")

	if totalLevel > player:GetAttribute("furthestLevel") then
		player:SetAttribute("furthestLevel", totalLevel)
		SaveToStore(player, DataStoreService:GetDataStore("PlayerFurthestLevel"), totalLevel)
	end
end

function module.saveGameState(player, gameState)
	local startTime = os.clock()

	module.gameState = gameState

	local dataStore = DataStoreService:GetDataStore("PlayerGameState")
	local storedScore = DataStoreService:GetDataStore("PlayerStoredScore")
	local totalScore = DataStoreService:GetDataStore("PlayerTotalScore")

	SaveToStore(player, dataStore, gameState)
	SaveToStore(player, totalScore, workspace:GetAttribute("TotalScore"))
	SaveToStore(player, storedScore, workspace:GetAttribute("StoredScore"))
	print("Game saved in", os.clock() - startTime, gameState)

	net:RemoteEvent("DoUiAction"):FireAllClients("Notify", "GameSaved")
end

net:Connect("SaveGameState", module.saveGameState)
net:Connect("SaveFurthestLevel", module.saveFurthestLevel)
net:Connect("SaveData", module.SaveData)
net:Handle("GetStageState", module.getStageState)

return module
