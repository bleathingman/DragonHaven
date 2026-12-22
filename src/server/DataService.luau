-- Dragon Haven : sauvegarde des joueurs.
--   * Clé "User_<UserId>" et UserId passé à UpdateAsync (suppression RGPD automatique).
--   * Verrou de session : un seul serveur à la fois peut écrire la sauvegarde d'un joueur.
--   * Migration : les anciennes sauvegardes sont mises à jour vers Config.DataVersion au chargement.
--
-- Format enregistré : { data = <données du joueur>, lock = { session, time } | nil }
-- (la version 1 enregistrait les données directement à la racine).
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))

local DataService = {}

local SESSION = HttpService:GenerateGUID(false) -- identifiant unique de ce serveur
local LOCK_STALE = 330 -- s : un verrou non rafraîchi depuis ce délai est considéré abandonné (serveur planté)
local FORCE_AFTER_ATTEMPTS = 3 -- après ces essais (~12 s), on reprend la main sur un verrou encore actif

-- Studio uniquement : si l'attribut DH_TestSave de ServerStorage vaut true, on joue sur une copie en mémoire de la
-- sauvegarde. Le vrai magasin est seulement lu (GetAsync) et rien n'y est écrit. Ignoré en jeu publié.
local function memoryStore(real)
	local records = {} -- clé -> JSON, comme le vrai magasin (les données passent bien par une conversion)
	return {
		UpdateAsync = function(_, key, transform)
			if records[key] == nil then
				local raw = real:GetAsync(key)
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

local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("DragonHaven_v1")
	end)
	if ok then
		store = result
		if RunService:IsStudio() and game:GetService("ServerStorage"):GetAttribute("DH_TestSave") == true then
			store = memoryStore(result)
			warn("[DragonHaven] Sauvegarde de test en mémoire : la vraie n'est pas modifiée")
		end
	else
		warn("[DragonHaven] DataStore indisponible :", result)
	end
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
	data.nextBuildingId = math.max(int(data.nextBuildingId, 1), maxId + 1)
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
	data.nextId = math.max(int(data.nextId, 1), maxDragonId + 1)
	-- Livre des dragons : espèces inconnues retirées, espèces possédées toujours présentes
	if type(data.book) ~= "table" then
		data.book = {}
	end
	for species, entry in pairs(data.book) do
		if not Config.Dragons[species] or type(entry) ~= "table" then
			data.book[species] = nil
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
	for bid, b in pairs(data.buildings) do
		if b.kind == "habitat" then
			local capacity = Config.HabitatStats(b).capacity
			local kept = 0
			for _, dragonId in ipairs(Config.HabitatDragons(data, bid)) do
				local dragon = data.dragons[dragonId]
				if Config.CanLiveIn(dragon.species, b.element) and kept < capacity then
					kept += 1
				else
					dragon.habitat = nil
				end
			end
		end
	end
	-- Dragon sans habitat (habitat disparu) : on le loge dans un habitat compatible s'il y a de la place.
	-- L'or de l'habitat est d'abord figé à maintenant : sinon le nouveau venu produirait aussi pour
	-- toute la période hors ligne.
	local t = workspace:GetServerTimeNow()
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
					if b.since and b.since > 0 then
						b.stored = Config.HabitatGold(data, bid, t)
						b.since = t
					end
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
			if egg.id and not eggIds[egg.id] then
				eggIds[egg.id] = true
				maxEggId = math.max(maxEggId, egg.id)
			else
				egg.id = nil -- absent (anciennes sauvegardes) ou en double : renuméroté plus bas
			end
			table.insert(eggs, egg)
		end
	end
	data.eggs = eggs
	data.nextEggId = math.max(int(data.nextEggId, 1), maxEggId + 1)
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

-- Charge et verrouille la sauvegarde. Renvoie data, canSave.
-- canSave = false si la sauvegarde est indisponible : le joueur joue alors sans enregistrement.
function DataService.Load(player)
	if not store then
		return DataService.Sanitize(nil), false
	end
	local key, userId = keyFor(player.UserId), player.UserId
	-- En Studio, chaque test est un nouveau serveur : on reprend directement le verrou du test précédent
	local force = RunService:IsStudio()

	for attempt = 1, 6 do
		local status, loaded
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(raw)
				local record = toRecord(raw)
				local lock = record and record.lock
				if lock and lock.session ~= SESSION and not force and os.time() - (tonumber(lock.time) or 0) < LOCK_STALE then
					status = "locked"
					return nil -- annule l'écriture : un autre serveur a encore la main
				end
				record = record or {}
				record.lock = { session = SESSION, time = os.time() }
				loaded = record.data
				status = "ok"
				return record, { userId }
			end)
		end)
		if ok and status == "ok" then
			-- À partir d'ici le verrou est à nous (3e valeur = true) : il faudra le libérer au départ
			if type(loaded) == "table" and (tonumber(loaded.version) or 1) > Config.DataVersion then
				-- Sauvegarde écrite par une version plus récente du jeu : on ne l'écrase pas
				warn("[DragonHaven] Sauvegarde plus récente que ce serveur pour", player.Name)
				return DataService.Sanitize(nil), false, true
			end
			local sane, result = pcall(DataService.Sanitize, loaded)
			if not sane then
				-- Sauvegarde illisible (migration en échec, champ corrompu) : on ne l'écrase pas,
				-- le joueur joue sans enregistrement plutôt que de rester bloqué au chargement
				warn("[DragonHaven] Sauvegarde illisible pour", player.Name, result)
				return Config.NewData(), false, true
			end
			return result, true, true
		end
		if not ok then
			warn("[DragonHaven] Chargement impossible (essai " .. attempt .. ") :", err)
			if string.find(tostring(err), "Studio access to APIs is not allowed", 1, true) then
				break -- réglage Studio désactivé : inutile de réessayer
			end
		end
		if not player.Parent then
			return nil, false
		end
		if status == "locked" and attempt >= FORCE_AFTER_ATTEMPTS then
			-- L'autre serveur ne pourra plus écrire : ses sauvegardes vérifient le verrou
			warn("[DragonHaven] Verrou repris pour", player.Name)
			force = true
		end
		task.wait(attempt == 1 and 2 or 5)
	end
	return DataService.Sanitize(nil), false
end

-- Enregistre les données. release = true libère le verrou (départ du joueur).
-- Renvoie ok, lost (lost = true si un autre serveur a repris la sauvegarde : rien n'est écrit).
-- La sauvegarde de départ est réessayée : après elle, plus personne ne réécrira ces données.
function DataService.Save(userId, data, release)
	if not store then
		return false, false
	end
	local attempts = release and 4 or 1 -- la sauvegarde auto, elle, repassera dans 2 min
	for attempt = 1, attempts do
		local lost = false
		local ok, err = pcall(function()
			store:UpdateAsync(keyFor(userId), function(raw)
				local record = toRecord(raw)
				local lock = record and record.lock
				if not lock or lock.session ~= SESSION then
					lost = true
					return nil
				end
				return { data = data, lock = (not release) and { session = SESSION, time = os.time() } or nil }, { userId }
			end)
		end)
		if ok or lost then
			return ok and not lost, lost
		end
		warn("[DragonHaven] Échec de sauvegarde pour", userId, "(essai " .. attempt .. ") :", err)
		if attempt < attempts then
			task.wait(2 ^ (attempt - 1)) -- 1 s, 2 s, 4 s
		end
	end
	return false, false
end

-- Libère le verrou sans toucher aux données : joueur parti avant la fin du chargement,
-- ou qui jouait sans enregistrement. Ne fait rien si le verrou appartient à un autre serveur.
function DataService.ReleaseLock(userId)
	if not store then
		return
	end
	local ok, err = pcall(function()
		store:UpdateAsync(keyFor(userId), function(raw)
			local record = toRecord(raw)
			if not record or not record.lock or record.lock.session ~= SESSION then
				return nil
			end
			record.lock = nil
			return record, { userId }
		end)
	end)
	if not ok then
		warn("[DragonHaven] Impossible de libérer le verrou de", userId, err)
	end
end

return DataService
