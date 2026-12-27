-- Dragon Haven : sauvegarde des joueurs.
--   * Clé "User_<UserId>" et UserId passé à UpdateAsync (suppression RGPD automatique).
--   * Verrou de session : un seul serveur à la fois peut écrire la sauvegarde d'un joueur.
--   * Migration : les anciennes sauvegardes sont mises à jour vers Config.DataVersion au chargement.
--
-- Format enregistré : { data = <données du joueur>, lock = { session, time } | nil }
-- (la version 1 enregistrait les données directement à la racine).
--
-- Une instance (DataService.New) reçoit son magasin, pour que les tests exercent ce même code avec un faux.
-- Charger ce module n'ouvre aucun magasin : seul Main le fait, avec DataService.OpenStore.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))

local DataService = {}
DataService.__index = DataService

local LOCK_STALE = 330 -- s : un verrou non rafraîchi depuis ce délai est considéré abandonné (serveur planté)
local FORCE_AFTER_ATTEMPTS = 3 -- après ces essais (~12 s), on reprend la main sur un verrou encore actif
local RELEASE_WAIT = 30 -- s d'attente au plus de la sauvegarde de départ précédente, au retour d'un joueur

-- Message d'exclusion quand Load refuse de laisser jouer (3e valeur renvoyée)
DataService.Refusals = {
	failed = "Your island could not be loaded. Please join again.",
	closing = "This server is shutting down. Please join again in a moment.",
	newer = "This server is running an older version of Dragon Haven. Your progress is safe! Please wait a few minutes, then join again.",
	busy = "Your island is still being saved. Please join again in a moment.",
}

-- Studio uniquement : si l'attribut DH_TestSave de ServerStorage vaut true, on joue sur une copie en mémoire de la
-- sauvegarde ; s'il vaut "new", sur une partie neuve. Le vrai magasin est seulement lu (GetAsync) et rien n'y est
-- écrit. Ignoré en jeu publié.
local function memoryStore(real, blank)
	local records = {} -- clé -> JSON, comme le vrai magasin (les données passent bien par une conversion)
	return {
		UpdateAsync = function(_, key, transform)
			if records[key] == nil then
				local raw = not blank and real:GetAsync(key)
				records[key] = raw and HttpService:JSONEncode(raw) or false
			end
			local new = transform(records[key] and HttpService:JSONDecode(records[key]) or nil)
			if new ~= nil then
				records[key] = HttpService:JSONEncode(new)
			end
			return new
		end,
	}
end

-- Le magasin du jeu, pour Main seulement. false = DataStore indisponible (on joue alors sans enregistrement).
function DataService.OpenStore()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("DragonHaven_v1")
	end)
	if not ok then
		warn("[DragonHaven] DataStore indisponible :", result)
		return false
	end
	local testSave = RunService:IsStudio() and game:GetService("ServerStorage"):GetAttribute("DH_TestSave")
	if testSave == true or testSave == "new" then
		warn("[DragonHaven] Sauvegarde de test en mémoire : la vraie n'est pas modifiée")
		return memoryStore(result, testSave == "new")
	end
	return result
end

local function keyFor(userId)
	return "User_" .. userId
end

local function toRecord(raw)
	if type(raw) ~= "table" then
		return nil
	end
	if raw.data == nil and raw.gold ~= nil then
		return { data = raw } -- format v1
	end
	return raw
end

----------------------------------------------------------------------
-- Migrations : Migrations[n] transforme des données version n en version n + 1
----------------------------------------------------------------------

local Migrations = {}

-- v1 → v2 : les 8 emplacements fixes deviennent des positions sur la grille
Migrations[1] = function(data)
	local old = type(data.buildings) == "table" and data.buildings or {}
	data.buildings = {}
	for key, b in pairs(old) do
		local n = tonumber(key)
		if n and n >= 1 and n <= 8 and type(b) == "table" then
			local col, row = (n - 1) % 4, (n - 1) // 4
			b.x = -10 + 5 * col
			b.z = -4 + 5 * row
			b.rot = 0
			b.level = 1
			data.buildings[tostring(n)] = b
		end
	end
	data.nextBuildingId = 9
	data.expansions = {}
	data.version = 2
end

-- v2 → v3 (phase 3, passage à l'anglais) : espèces et éléments renommés,
-- livre des dragons rempli avec les espèces déjà possédées.
Migrations[2] = function(data)
	local function species(s)
		return Config.LegacySpecies[s] or s
	end
	if type(data.buildings) == "table" then
		for _, b in pairs(data.buildings) do
			if type(b) == "table" and b.element then
				b.element = Config.LegacyElements[b.element] or b.element
			end
		end
	end
	data.book = {}
	if type(data.dragons) == "table" then
		for _, dragon in pairs(data.dragons) do
			if type(dragon) == "table" then
				dragon.species = species(dragon.species)
				dragon.source = dragon.source or "legacy"
				dragon.born = dragon.born or 0
				if Config.Dragons[dragon.species] then
					local entry = data.book[dragon.species] or { at = 0, via = "legacy", count = 0 }
					entry.count += 1
					data.book[dragon.species] = entry
				end
			end
		end
	end
	if type(data.eggs) == "table" then
		for _, egg in ipairs(data.eggs) do
			if type(egg) == "table" then
				egg.species = species(egg.species)
			end
		end
	end
	if type(data.breeding) == "table" then
		data.breeding.species = species(data.breeding.species)
	end
	data.version = 3
end

-- v3 → v4 : la couveuse a des niveaux (1 nid au niveau 1, au lieu de 3 nids d'office).
-- Les anciens joueurs gardent leurs nids : 3 + places achetées, soit 2 niveaux de plus.
Migrations[3] = function(data)
	local slots = type(data.slots) == "table" and data.slots or {}
	slots.eggs = (tonumber(slots.eggs) or 0) + 2
	data.slots = slots
	data.version = 4
end

-- v4 → v5 (fermes à aliments) : rien n'est perdu.
--   * nourriture : 1 ancien 🍖 = 1 Ember Berry (les coûts de croissance ont été multipliés par 10,
--     la valeur d'une baie) ;
--   * fermes : les anciennes améliorations (300 et 1000 or) ne correspondent pas aux nouveaux paliers
--     (10 000 et 50 000) : retour au palier 1 et remboursement intégral, annoncé au joueur (farmRefund) ;
--   * culture en cours : devient une production d'Ember Berries, même récolte et même heure.
Migrations[4] = function(data)
	local oldFood = tonumber(data.food)
	data.food = nil
	local berries = 0
	if oldFood and oldFood == oldFood and oldFood > 0 and oldFood < math.huge then
		berries = math.floor(oldFood)
	end
	data.inventory = { EmberBerries = berries > 0 and berries or nil }
	local spent = { 0, 300, 1300 }
	local mult = { 1, 1.5, 2 }
	local crops = { ble = { 15, 20 }, baies = { 90, 120 }, citrouille = { 450, 600 } } -- { nourriture, durée }
	local refund = 0
	for _, b in pairs(type(data.buildings) == "table" and data.buildings or {}) do
		if type(b) == "table" and b.kind == "farm" then
			local level = math.clamp(math.floor(tonumber(b.level) or 1), 1, 3)
			refund += spent[level]
			b.level = 1
			b.jobs = {}
			local crop = crops[b.crop]
			if crop then
				local readyAt = tonumber(b.readyAt) or 0
				b.jobs["1"] = { food = "EmberBerries", qty = math.floor(crop[1] * mult[level]), startedAt = readyAt - crop[2], readyAt = readyAt }
			end
			b.crop, b.readyAt = nil, nil
		end
	end
	if refund > 0 then
		data.gold = (tonumber(data.gold) or 0) + refund
		data.farmRefund = refund -- message à l'arrivée (Main), puis effacé
	end
	data.version = 5
end

-- v5 → v6 : réglages du son enregistrés et compteur d'essais de Prismora. Rien n'est retiré.
Migrations[5] = function(data)
	data.settings = { music = 1, sounds = 1 }
	data.prismoraTries = 0
	data.version = 6
end

local function migrate(data)
	data.version = tonumber(data.version) or 1
	while data.version < Config.DataVersion do
		local step = Migrations[data.version]
		if not step then
			error("Migration manquante depuis la version " .. data.version)
		end
		step(data)
	end
end

----------------------------------------------------------------------
-- Nettoyage : garantit des données cohérentes avec la config actuelle
----------------------------------------------------------------------

-- Nombre fini (ni NaN ni infini), sinon la valeur par défaut
local function num(n, default)
	n = tonumber(n)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return default
	end
	return n
end

local function int(n, default)
	n = num(n, nil)
	return n and math.floor(n) or default
end

-- Au-delà, un nombre ne s'incrémente plus exactement : un tel identifiant ne peut venir que d'une
-- sauvegarde abîmée
local MAX_ID = 2 ^ 50

local function counter(n)
	n = int(n, 1)
	return n < MAX_ID and n or 1
end

local function validId(id)
	return type(id) == "string" and id:match("^[1-9]%d*$") ~= nil and tonumber(id) < MAX_ID
end

-- Renumérote les clés qui ne sont pas un entier de 1 à MAX_ID - 1, sans rien écraser ; renvoie ancienne
-- clé -> nouvelle. Les nouveaux numéros partent au-dessus du compteur enregistré (nextId) : l'identifiant
-- d'un dragon relâché n'est pas repris.
local function renumber(map, nextId)
	local bad, highest = {}, counter(nextId) - 1
	for id in pairs(map) do
		if validId(id) then
			highest = math.max(highest, tonumber(id))
		else
			table.insert(bad, id)
		end
	end
	table.sort(bad, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local renamed = {}
	for _, old in ipairs(bad) do
		local n = tonumber(old)
		-- même nombre écrit autrement (clé numérique, "01") : gardé s'il est libre
		local new = n and n >= 1 and n < MAX_ID and n % 1 == 0 and string.format("%d", n) or nil
		if not new or map[new] ~= nil then
			highest += 1
			local candidate = highest < MAX_ID and highest or 1
			while map[string.format("%d", candidate)] ~= nil do
				candidate += 1
			end
			new = string.format("%d", candidate)
		end
		renamed[old] = new
		map[new], map[old] = map[old], nil
	end
	return renamed
end

-- Identifiants absurdes (sauvegarde abîmée) renumérotés, avec tout ce qui les désigne
local function fixIds(data)
	local buildings = renumber(data.buildings, data.nextBuildingId)
	for _, dragon in pairs(data.dragons) do
		if type(dragon) == "table" and dragon.habitat ~= nil then
			dragon.habitat = buildings[dragon.habitat] or dragon.habitat
		end
	end
	local dragons = renumber(data.dragons, data.nextId)
	if data.favorite ~= nil then
		data.favorite = dragons[data.favorite] or data.favorite
	end
	for i, id in ipairs(data.team) do
		data.team[i] = dragons[id] or id
	end
	local br = data.breeding
	if type(br) == "table" then
		for _, field in ipairs({ "idA", "idB" }) do
			if br[field] ~= nil then
				br[field] = dragons[br[field]] or br[field]
			end
		end
	end
end

function DataService.Sanitize(data)
	if type(data) ~= "table" then
		return Config.NewData()
	end
	migrate(data)
	local template = Config.NewData()
	for k, v in pairs(template) do
		-- Champ absent ou du mauvais type (ex. expansions qui n'est pas une table) : valeur par défaut
		if type(data[k]) ~= type(v) then
			data[k] = v
		end
	end
	fixIds(data)
	data.gold = math.max(0, num(data.gold, template.gold))
	-- Inventaire : aliments connus seulement, quantités entières et positives
	local inventory = {}
	for _, food in ipairs(Config.Foods) do
		local n = math.clamp(int(data.inventory[food.id], 0), 0, 1e9)
		if n > 0 then
			inventory[food.id] = n
		end
	end
	data.inventory = inventory
	data.xp = math.max(0, num(data.xp, 0))
	data.gems = math.max(0, int(data.gems, 0))
	-- Compteurs : noms connus seulement, entiers positifs
	local stats = {}
	for _, name in ipairs(Config.StatNames) do
		stats[name] = math.max(0, int(data.stats[name], 0))
	end
	data.stats = stats
	-- Places achetées : bornées au nombre d'améliorations prévues
	data.slots = {
		eggs = math.clamp(int(data.slots.eggs, 0), 0, #Config.SlotUpgrades.eggs.costs),
		team = math.clamp(int(data.slots.team, 0), 0, #Config.SlotUpgrades.team.costs),
	}
	-- Réglages du son : valeurs prévues seulement, sinon le volume plein
	local function sound(v)
		return table.find(Config.SoundLevels, v) and v or 1
	end
	data.settings = { music = sound(data.settings.music), sounds = sound(data.settings.sounds) }
	data.prismoraTries = math.clamp(int(data.prismoraTries, 0), 0, Config.PrismoraGuarantee - 1)
	-- Succès : paliers réclamés, succès connus seulement
	local achievements = {}
	for id, claimed in pairs(data.achievements) do
		local ach = type(id) == "string" and Config.AchievementById[id]
		if ach then
			achievements[id] = math.clamp(int(claimed, 0), 0, #ach.tiers)
		end
	end
	data.achievements = achievements
	-- Quêtes du jour : quêtes connues, objectifs positifs ; sinon tirage d'une nouvelle liste
	local quests = { day = int(data.quests.day, -1), list = {}, bonus = data.quests.bonus == true }
	if type(data.quests.list) == "table" then
		for _, q in ipairs(data.quests.list) do
			if type(q) == "table" and Config.QuestById[q.id] and #quests.list < Config.DailyQuestCount then
				table.insert(quests.list, {
					id = q.id,
					base = math.max(0, int(q.base, 0)),
					target = math.max(1, int(q.target, 1)),
					claimed = q.claimed == true,
				})
			end
		end
	end
	if #quests.list == 0 then
		quests.day = -1
	end
	data.quests = quests

	local maxId, count = 0, 0
	for id, b in pairs(data.buildings) do
		local n = tonumber(id)
		if not n or type(b) ~= "table" or not Config.Buildings[b.kind] or (b.kind == "habitat" and not Config.Elements[b.element]) then
			data.buildings[id] = nil
		else
			maxId = math.max(maxId, n)
			count += 1
			b.x = int(b.x, 0)
			b.z = int(b.z, 0)
			b.rot = int(b.rot, 0) % 4
			b.level = math.clamp(int(b.level, 1), 1, Config.MaxBuildingLevel(b.kind))
			if b.kind == "habitat" then
				b.stored = math.max(0, num(b.stored, 0))
				b.since = num(b.since, 0)
			elseif b.kind == "farm" then
				-- Productions : emplacements du palier et aliments connus seulement
				local jobs = {}
				for slot = 1, Config.FarmTier(b).slots do
					local job = type(b.jobs) == "table" and b.jobs[tostring(slot)]
					local food = type(job) == "table" and Config.FoodById[job.food]
					if food then
						local readyAt = num(job.readyAt, 0)
						jobs[tostring(slot)] = {
							food = food.id,
							qty = math.clamp(int(job.qty, food.qty), 1, 1e6),
							startedAt = math.min(num(job.startedAt, readyAt - food.time), readyAt),
							readyAt = readyAt,
						}
					end
				end
				b.jobs = jobs
				b.free = b.free == true or nil
			end
		end
	end
	data.nextBuildingId = math.max(counter(data.nextBuildingId), maxId + 1)
	data.maxBuildings = math.max(int(data.maxBuildings, 0), count)
	-- Champ absent (sauvegarde d'avant ce record) : départ au total actuel, tout vendre ne redonne donc pas d'XP.
	-- Au plus : autant de bâtiments que le record, tous au niveau maximum.
	local perBuilding = math.max(Config.MaxBuildingLevel("habitat"), Config.MaxBuildingLevel("farm")) - 1
	data.maxUpgrades = math.clamp(int(data.maxUpgrades, 0), Config.UpgradeCount(data), data.maxBuildings * perBuilding)

	for zoneId in pairs(data.expansions) do
		if not Config.ZoneById[zoneId] then
			data.expansions[zoneId] = nil
		end
	end

	local maxDragonId = 0
	for id, dragon in pairs(data.dragons) do
		local n = tonumber(id)
		if not n or type(dragon) ~= "table" or not Config.Dragons[dragon.species] then
			data.dragons[id] = nil
		else
			maxDragonId = math.max(maxDragonId, n)
			dragon.level = math.clamp(int(dragon.level, 1), 1, Config.MaxLevel)
			local growth = math.max(0, num(dragon.growth, 0))
			local need = Config.FeedCost[dragon.level]
			dragon.growth = need and growth > 0 and math.min(growth, need - 1) or nil
			local home = dragon.habitat ~= nil and data.buildings[dragon.habitat]
			if dragon.habitat ~= nil and not (home and home.kind == "habitat") then
				dragon.habitat = nil
			end
			if type(dragon.nickname) ~= "string" or dragon.nickname == "" or utf8.len(dragon.nickname) == nil
				or utf8.len(dragon.nickname) > Config.NicknameMaxLength then
				dragon.nickname = nil
			end
			dragon.born = tonumber(dragon.born) or 0
			dragon.source = type(dragon.source) == "string" and dragon.source or "legacy"
		end
	end
	-- Dragon favori (facultatif) : seulement s'il existe encore
	if type(data.favorite) ~= "string" or not data.dragons[data.favorite] then
		data.favorite = nil
	end
	-- Sinon placeEgg réutiliserait l'identifiant d'un dragon existant et l'écraserait
	data.nextId = math.max(counter(data.nextId), maxDragonId + 1)
	-- Livre des dragons : espèces inconnues retirées, espèces possédées toujours présentes
	if type(data.book) ~= "table" then
		data.book = {}
	end
	for species, entry in pairs(data.book) do
		if not Config.Dragons[species] or type(entry) ~= "table" then
			data.book[species] = nil
		else
			entry.at = num(entry.at, 0)
			entry.via = type(entry.via) == "string" and entry.via or "legacy"
			entry.count = math.max(1, int(entry.count, 1))
		end
	end
	for _, dragon in pairs(data.dragons) do
		if not data.book[dragon.species] then
			data.book[dragon.species] = { at = dragon.born, via = dragon.source, count = 1 }
		end
	end
	if type(data.breeding) == "table" and Config.Dragons[data.breeding.species] then
		data.breeding.readyAt = num(data.breeding.readyAt, 0)
		-- parents (pour l'historique) : absents des croisements lancés avant leur ajout
		if not (Config.Dragons[data.breeding.a] and Config.Dragons[data.breeding.b]) then
			data.breeding.a, data.breeding.b = nil, nil
		end
		-- heure de début, parents et leurs niveaux (barre de progression, plateforme) : facultatifs,
		-- absents des croisements lancés avant leur ajout
		local br = data.breeding
		if type(br.startedAt) ~= "number" or br.startedAt ~= br.startedAt or br.startedAt > br.readyAt then
			br.startedAt = nil
		end
		for _, side in ipairs({ "A", "B" }) do
			local id, level = br["id" .. side], br["level" .. side]
			br["id" .. side] = type(id) == "string" and data.dragons[id] and id or nil
			br["level" .. side] = type(level) == "number" and level == level and math.clamp(math.floor(level), 1, Config.MaxLevel) or nil
		end
	else
		data.breeding = nil
	end
	-- Historique des croisements : entrées valides seulement, les plus récentes gardées
	local history = {}
	for _, h in ipairs(data.breedHistory) do
		if type(h) == "table" and Config.Dragons[h.a] and Config.Dragons[h.b] and Config.Dragons[h.result] then
			table.insert(history, { a = h.a, b = h.b, result = h.result, at = num(h.at, 0), new = h.new == true })
		end
	end
	while #history > Config.BreedHistoryMax do
		table.remove(history, 1)
	end
	data.breedHistory = history
	-- Équipe de combat : dragons existants, sans doublon, TeamSizeFor(data) au plus
	local team = {}
	for _, id in ipairs(data.team) do
		if type(id) == "string" and data.dragons[id] and not table.find(team, id) and #team < Config.TeamSizeFor(data) then
			table.insert(team, id)
		end
	end
	data.team = team
	-- Campagne : étape -> heure de la dernière récompense, étapes connues seulement
	local campaign = {}
	for stageId, at in pairs(data.campaign) do
		if type(stageId) == "string" and Config.CampaignById[stageId] and type(at) == "number" and at == at then
			campaign[stageId] = at
		end
	end
	data.campaign = campaign
	-- Habitat incompatible (élément) ou trop plein (capacité) : le dragon en trop est sorti, puis relogé
	-- ci-dessous comme un dragon sans habitat. HabitatDragons donne un ordre stable (identifiants triés).
	-- Avant tout changement des dragons d'un habitat, son or est figé à maintenant : sinon le partant ne
	-- compterait plus, et le nouveau venu produirait aussi pour toute la période hors ligne.
	local t = workspace:GetServerTimeNow()
	local function settle(bid)
		local b = data.buildings[bid]
		if b.since and b.since > 0 then
			b.stored = Config.HabitatGold(data, bid, t)
			b.since = t
		end
	end
	for bid, b in pairs(data.buildings) do
		if b.kind == "habitat" then
			local capacity = Config.HabitatStats(b).capacity
			local kept, leaving = 0, {}
			for _, dragonId in ipairs(Config.HabitatDragons(data, bid)) do
				local dragon = data.dragons[dragonId]
				if Config.CanLiveIn(dragon.species, b.element) and kept < capacity then
					kept += 1
				else
					table.insert(leaving, dragon)
				end
			end
			if #leaving > 0 then
				settle(bid)
				for _, dragon in ipairs(leaving) do
					dragon.habitat = nil
				end
			end
		end
	end
	-- Dragon sans habitat (habitat disparu) : on le loge dans un habitat compatible s'il y a de la place
	local dragonIds = {}
	for id in pairs(data.dragons) do
		table.insert(dragonIds, id)
	end
	table.sort(dragonIds, function(a, b)
		return tonumber(a) < tonumber(b)
	end)
	for _, id in ipairs(dragonIds) do
		local dragon = data.dragons[id]
		if dragon.habitat == nil then
			for _, bid in ipairs(Config.SortedBuildingIds(data, "habitat")) do
				local b = data.buildings[bid]
				if Config.CanLiveIn(dragon.species, b.element) and #Config.HabitatDragons(data, bid) < Config.HabitatStats(b).capacity then
					settle(bid)
					dragon.habitat = bid
					break
				end
			end
		end
	end

	local eggs, eggIds, maxEggId = {}, {}, 0
	for _, egg in ipairs(data.eggs) do
		if type(egg) == "table" and Config.Dragons[egg.species] and #eggs < Config.HatcheryCapacityFor(data) then
			egg.readyAt = num(egg.readyAt, 0)
			egg.id = int(egg.id, nil)
			if egg.id and math.abs(egg.id) < MAX_ID and not eggIds[egg.id] then
				eggIds[egg.id] = true
				maxEggId = math.max(maxEggId, egg.id)
			else
				egg.id = nil -- absent (anciennes sauvegardes) ou en double : renuméroté plus bas
			end
			table.insert(eggs, egg)
		end
	end
	data.eggs = eggs
	data.nextEggId = math.max(counter(data.nextEggId), maxEggId + 1)
	for _, egg in ipairs(eggs) do
		if not egg.id then
			egg.id = data.nextEggId
			data.nextEggId += 1
		end
	end
	return data
end

----------------------------------------------------------------------
-- Chargement / sauvegarde
----------------------------------------------------------------------

-- deps.store est obligatoire (UpdateAsync, ou false = indisponible) : aucun repli sur le vrai magasin.
-- Facultatifs : session (identifiant du serveur), isStudio, time() (s), wait(s).
function DataService.New(deps)
	assert(type(deps) == "table" and deps.store ~= nil, "DataService.New : store obligatoire")
	local isStudio = deps.isStudio
	if isStudio == nil then
		isStudio = RunService:IsStudio()
	end
	return setmetatable({
		_store = deps.store,
		_session = deps.session or HttpService:GenerateGUID(false), -- identifiant unique de ce serveur
		_isStudio = isStudio,
		_time = deps.time or os.time,
		_wait = deps.wait or task.wait,
		-- La session désigne le serveur, pas la connexion : un joueur parti puis revenu partage le même verrou.
		-- Ces numéros, gardés en mémoire seulement, empêchent l'ancienne connexion de toucher à la nouvelle.
		_connections = {}, -- userId -> numéro de la connexion la plus récente
		_claimed = {}, -- userId -> numéro de la dernière connexion qui a pris le verrou (et lu les données)
		_releasing = {}, -- userId -> nombre de sauvegardes finales en cours
		-- userId -> connexion qui tient le verrou et dont le départ n'est pas encore enregistré
		_holders = {},
		_closing = false, -- serveur en fermeture : plus aucun verrou ne doit être pris
	}, DataService)
end

-- À appeler à l'arrivée d'un joueur, avant toute attente : renvoie le numéro de sa connexion
function DataService:Connect(userId)
	local connection = (self._connections[userId] or 0) + 1
	self._connections[userId] = connection
	return connection
end

function DataService:Close()
	self._closing = true
end

-- Charge et verrouille la sauvegarde. Renvoie data, canSave, refus.
-- canSave = false si la sauvegarde est indisponible ou illisible : le joueur joue alors sans enregistrement.
-- data = nil : ne pas faire jouer. refus = "gone" (parti), "newer", "busy" ou "closing" (voir Refusals).
function DataService:Load(player, connection)
	if not self._store then
		return DataService.Sanitize(nil), false
	end
	local userId = player.UserId
	local key = keyFor(userId)
	local function abandoned()
		return self._closing or not player.Parent or self._connections[userId] ~= connection
	end
	local function gaveUp()
		return if self._closing then "closing" else "gone"
	end

	-- Une connexion précédente n'a pas fini d'enregistrer (sauvegarde de départ en cours, ou joueur pas encore
	-- retiré) : lire maintenant donnerait des données périmées
	local function blocked()
		return self._releasing[userId] ~= nil or (self._holders[userId] or connection) < connection
	end
	-- attend qu'elle ait fini ; renvoie le refus s'il faut renoncer
	local function waitPrevious()
		local since = self._time()
		while blocked() do
			if abandoned() then
				return gaveUp()
			end
			if self._time() - since >= RELEASE_WAIT then
				return "busy"
			end
			self._wait(0.2)
		end
		return nil
	end

	-- En Studio, chaque test est un nouveau serveur : on reprend directement le verrou du test précédent
	local force = self._isStudio

	local attempt = 0
	while attempt < 6 do
		local refusal = waitPrevious() or (abandoned() and gaveUp())
		if refusal then
			return nil, false, refusal
		end
		local status, loaded
		local ok, err = pcall(function()
			self._store:UpdateAsync(key, function(raw)
				-- la transformation peut être rejouée : rien ne doit rester du passage précédent
				status, loaded = nil, nil
				if abandoned() then
					status = "gone" -- départ pendant que l'appel attendait : on ne prend pas le verrou
					return nil
				end
				if blocked() then
					status = "blocked" -- un départ a commencé pendant que l'appel attendait
					return nil
				end
				local record = toRecord(raw)
				local data = record and record.data
				if raw ~= nil and (not record or (data ~= nil and type(data) ~= "table")) then
					status = "unreadable" -- abîmée (retouche à la main) : ce n'est pas un nouveau joueur, on n'écrit rien
					return nil
				end
				if type(data) == "table" and (tonumber(data.version) or 1) > Config.DataVersion then
					status = "newer" -- écrite par une version plus récente du jeu : on n'y touche pas
					return nil
				end
				local lock = record and record.lock
				if lock and lock.session ~= self._session and not force and self._time() - (tonumber(lock.time) or 0) < LOCK_STALE then
					status = "locked"
					return nil -- annule l'écriture : un autre serveur a encore la main
				end
				record = record or {}
				record.lock = { session = self._session, time = self._time() }
				loaded = record.data
				status = "ok"
				self._claimed[userId] = connection
				self._holders[userId] = connection
				return record, { userId }
			end)
		end)
		if status == "gone" or abandoned() then
			if status == "ok" then
				self:ReleaseLock(userId, connection) -- sans effet si une connexion plus récente existe
			end
			return nil, false, gaveUp()
		end
		if status == "blocked" then
			continue -- ne compte pas comme un essai
		end
		attempt += 1
		if ok and status == "newer" then
			warn("[DragonHaven] Sauvegarde plus récente que ce serveur pour", player.Name)
			return nil, false, "newer"
		end
		if ok and status == "unreadable" then
			warn("[DragonHaven] Sauvegarde abîmée, laissée telle quelle, pour", player.Name)
			return Config.NewData(), false
		end
		if ok and status == "ok" then
			local sane, result = pcall(DataService.Sanitize, loaded)
			if not sane then
				-- Sauvegarde illisible (migration en échec, champ corrompu) : on ne l'écrase pas,
				-- le joueur joue sans enregistrement plutôt que de rester bloqué au chargement
				warn("[DragonHaven] Sauvegarde illisible pour", player.Name, result)
				return Config.NewData(), false
			end
			return result, true
		end
		if not ok then
			warn("[DragonHaven] Chargement impossible (essai " .. attempt .. ") :", err)
			if string.find(tostring(err), "Studio access to APIs is not allowed", 1, true) then
				break -- réglage Studio désactivé : inutile de réessayer
			end
		end
		if status == "locked" and attempt >= FORCE_AFTER_ATTEMPTS then
			-- L'autre serveur ne pourra plus écrire : ses sauvegardes vérifient le verrou
			warn("[DragonHaven] Verrou repris pour", player.Name)
			force = true
		end
		self._wait(attempt == 1 and 2 or 5)
	end
	return DataService.Sanitize(nil), false
end

-- Enregistre les données. release = true libère le verrou (départ du joueur).
-- Renvoie ok, lost (lost = true si un autre serveur a repris la sauvegarde : rien n'est écrit).
-- La sauvegarde de départ est réessayée : après elle, plus personne ne réécrira ces données.
function DataService:Save(userId, data, release, connection)
	if not self._store then
		return false, false
	end
	if release then
		self._releasing[userId] = (self._releasing[userId] or 0) + 1
	end
	local saved, lost = false, false
	local attempts = release and 4 or 1 -- la sauvegarde auto, elle, repassera dans 2 min
	for attempt = 1, attempts do
		local stale = false
		local ok, err = pcall(function()
			self._store:UpdateAsync(keyFor(userId), function(raw)
				lost, stale = false, false
				-- écriture en retard : une connexion plus récente a déjà lu la sauvegarde et la tient
				if connection and (self._claimed[userId] or 0) > connection then
					stale = true
					return nil
				end
				local record = toRecord(raw)
				local lock = record and record.lock
				if not lock or lock.session ~= self._session then
					lost = true
					return nil
				end
				return { data = data, lock = (not release) and { session = self._session, time = self._time() } or nil }, { userId }
			end)
		end)
		if ok or lost then
			saved = ok and not lost and not stale
			break
		end
		warn("[DragonHaven] Échec de sauvegarde pour", userId, "(essai " .. attempt .. ") :", err)
		if attempt < attempts then
			self._wait(2 ^ (attempt - 1)) -- 1 s, 2 s, 4 s
		end
	end
	if release then
		local left = self._releasing[userId] - 1
		self._releasing[userId] = left > 0 and left or nil
		if self._holders[userId] == connection then
			self._holders[userId] = nil
		end
	end
	return saved, lost
end

-- Libère le verrou sans toucher aux données : joueur parti avant la fin du chargement,
-- ou qui jouait sans enregistrement. Ne fait rien si le verrou appartient à un autre serveur, à une
-- connexion plus récente du joueur, ou à une sauvegarde de départ en cours (qui le libérera elle-même).
function DataService:ReleaseLock(userId, connection)
	if not self._store then
		return
	end
	local ok, err = pcall(function()
		self._store:UpdateAsync(keyFor(userId), function(raw)
			-- une connexion plus récente existe : le verrou est son affaire, sauf si c'est encore nous qui le tenons
			if (connection and self._connections[userId] ~= connection and self._holders[userId] ~= connection) or self._releasing[userId] then
				return nil
			end
			-- une autre connexion tient le verrou (retour refusé ou parti pendant l'attente) : on le lui laisse,
			-- sinon sa sauvegarde serait refusée et sa progression perdue
			local holder = self._holders[userId]
			if holder and holder ~= connection then
				return nil
			end
			local record = toRecord(raw)
			if not record or not record.lock or record.lock.session ~= self._session then
				return nil
			end
			record.lock = nil
			return record, { userId }
		end)
	end)
	if not ok then
		warn("[DragonHaven] Impossible de libérer le verrou de", userId, err)
	end
	-- cette connexion n'enregistrera plus rien : un retour n'a plus à l'attendre
	if self._holders[userId] == connection then
		self._holders[userId] = nil
	end
end

DataService.Migrations = Migrations -- pour le test qui vérifie qu'aucune ne manque

return DataService
