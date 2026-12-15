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

local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("DragonHaven_v1")
	end)
	if ok then
		store = result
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

local function int(n, default)
	n = tonumber(n)
	return n and math.floor(n) or default
end

function DataService.Sanitize(data)
	if type(data) ~= "table" then
		return Config.NewData()
	end
	migrate(data)
	local template = Config.NewData()
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = v
		end
	end

	local maxId = 0
	for id, b in pairs(data.buildings) do
		local n = tonumber(id)
		if not n or type(b) ~= "table" or not Config.Buildings[b.kind] or (b.kind == "habitat" and not Config.Elements[b.element]) then
			data.buildings[id] = nil
		else
			maxId = math.max(maxId, n)
			b.x = int(b.x, 0)
			b.z = int(b.z, 0)
			b.rot = int(b.rot, 0) % 4
			b.level = math.clamp(int(b.level, 1), 1, Config.MaxBuildingLevel(b.kind))
		end
	end
	data.nextBuildingId = math.max(int(data.nextBuildingId, 1), maxId + 1)

	for zoneId in pairs(data.expansions) do
		if not Config.ZoneById[zoneId] then
			data.expansions[zoneId] = nil
		end
	end

	for id, dragon in pairs(data.dragons) do
		if type(dragon) ~= "table" or not Config.Dragons[dragon.species] then
			data.dragons[id] = nil
		else
			dragon.level = math.clamp(int(dragon.level, 1), 1, Config.MaxLevel)
			if dragon.habitat ~= nil and not data.buildings[dragon.habitat] then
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
	if type(data.breeding) == "table" and not Config.Dragons[data.breeding.species] then
		data.breeding = nil
	end
	-- Dragon sans habitat (habitat disparu) : on le loge dans un habitat compatible s'il y a de la place
	for _, dragon in pairs(data.dragons) do
		if dragon.habitat == nil then
			for _, bid in ipairs(Config.SortedBuildingIds(data, "habitat")) do
				local b = data.buildings[bid]
				if Config.CanLiveIn(dragon.species, b.element) and #Config.HabitatDragons(data, bid) < Config.HabitatStats(b).capacity then
					dragon.habitat = bid
					break
				end
			end
		end
	end

	for i = #data.eggs, 1, -1 do
		if type(data.eggs[i]) ~= "table" or not Config.Dragons[data.eggs[i].species] then
			table.remove(data.eggs, i)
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
			if type(loaded) == "table" and (tonumber(loaded.version) or 1) > Config.DataVersion then
				-- Sauvegarde écrite par une version plus récente du jeu : on ne l'écrase pas
				warn("[DragonHaven] Sauvegarde plus récente que ce serveur pour", player.Name)
				return DataService.Sanitize(nil), false
			end
			return DataService.Sanitize(loaded), true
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
function DataService.Save(userId, data, release)
	if not store then
		return false, false
	end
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
	if not ok then
		warn("[DragonHaven] Échec de sauvegarde pour", userId, err)
	end
	return ok and not lost, lost
end

return DataService
