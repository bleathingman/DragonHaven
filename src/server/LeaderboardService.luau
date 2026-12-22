-- Dragon Haven : classements mondiaux.
-- Deux modes, choisis par le serveur seul :
--   live    : jeu publié, vrais OrderedDataStore
--   preview : Studio ; aucun magasin ordonné n'est jamais ouvert, ni en écriture ni en lecture. On montre des
--             joueurs inventés (LeaderboardPreview), que le client annonce comme tels.
-- En ligne, jamais d'exemple : un classement vide ou en panne est montré comme tel.
-- Une instance reçoit ses dépendances, pour que les tests exercent ce même code avec de faux magasins.
--
-- Écriture : Main appelle Capture avant d'enregistrer un joueur, puis AfterSave avec le résultat. On ne classe
-- donc que ce qui est vraiment enregistré. Ces fonctions n'attendent jamais et ne lèvent jamais d'erreur : le
-- classement ne peut ni retarder ni faire échouer une sauvegarde. En aperçu, elles ne font rien.
--
-- Lecture : l'action leaderboard, seule demande du client (une catégorie et une page). Voir LeaderboardReads.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local LeaderboardNames = require(script.Parent:WaitForChild("LeaderboardNames"))
local LeaderboardReads = require(script.Parent:WaitForChild("LeaderboardReads"))
local LeaderboardScores = require(script.Parent:WaitForChild("LeaderboardScores"))
local LeaderboardSync = require(script.Parent:WaitForChild("LeaderboardSync"))

local LeaderboardService = {}
LeaderboardService.__index = LeaderboardService

local REQUESTS, REQUEST_WINDOW = 12, 10 -- demandes d'un joueur au plus, par période (s)
local MAX_WAIT = 8 -- s d'attente au plus avant de répondre « loading »

-- Dernier verrou : refuse dans Studio quoi qu'on ait passé à New (un test sans faux magasin écrirait
-- sinon dans les vrais classements)
local function openOrderedStore(name)
	assert(not RunService:IsStudio(), "magasin réel interdit dans Studio")
	return DataStoreService:GetOrderedDataStore(name)
end

-- UpdateAsync consomme une lecture et une écriture ; ces budgets sont séparés de ceux des sauvegardes
local function orderedBudget()
	return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.OrderedWrite) > 0
		and DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.OrderedRead) > 0
end

local function guarded(fn, ...)
	local ok, result = pcall(fn, ...)
	if not ok then
		warn("[DragonHaven] Classements :", result)
		return nil
	end
	return result
end

local function serverTime()
	return workspace:GetServerTimeNow()
end

local function fetchNames(userIds)
	return UserService:GetUserInfosByUserIdsAsync(userIds)
end

-- deps (facultatif, pour les tests) : isStudio (booléen), openStore(nom) -> magasin ordonné, et
-- clock, now, wait, spawn, hasBudget, listLimit, fetchNames (voir LeaderboardSync, Reads et Names),
-- scene (voir LeaderboardPreview)
function LeaderboardService.New(deps)
	deps = deps or {}
	local isStudio = deps.isStudio
	if isStudio == nil then
		isStudio = RunService:IsStudio()
	end
	local self = setmetatable({
		mode = isStudio and "preview" or "live",
		_openStore = deps.openStore or openOrderedStore,
		_stores = {}, -- catégorie -> magasin déjà ouvert
		_clock = deps.clock or os.clock,
	}, LeaderboardService)
	local shared = {
		clock = self._clock,
		wait = deps.wait or task.wait,
		spawn = deps.spawn or task.spawn,
		now = deps.now or serverTime,
	}
	if self.mode == "live" then
		shared.store = function(category)
			return self:Store(category)
		end
		-- écriture
		shared.hasBudget = deps.hasBudget or orderedBudget
		shared.written = function(category, userId, value)
			guarded(self._reads.Record, self._reads, category, userId, value)
		end
		-- lecture
		shared.listLimit = deps.listLimit
		shared.fetch = deps.fetchNames or fetchNames
		self._sync = LeaderboardSync.New(shared)
		self._reads = LeaderboardReads.New(shared)
		self._names = LeaderboardNames.New(shared)
	else
		-- chargé ici seulement : en ligne, l'exemple n'existe pas
		shared.scene = deps.scene
		self._preview = require(script.Parent:WaitForChild("LeaderboardPreview")).New(shared)
	end
	return self
end

-- Magasin d'un classement, ouvert au premier besoin. nil : aperçu, catégorie inconnue ou service indisponible.
function LeaderboardService:Store(category)
	if self.mode ~= "live" or not LeaderboardScores.IsCategory(category) then
		return nil
	end
	if not self._stores[category] then
		local ok, result = pcall(self._openStore, Config.LeaderboardById[category].store)
		if not ok then
			warn("[DragonHaven] Classement indisponible :", category, result)
			return nil
		end
		self._stores[category] = result
	end
	return self._stores[category]
end

-- Valeurs d'un joueur à cet instant, à prendre avant l'attente de la sauvegarde
function LeaderboardService:Capture(data)
	return self._sync and guarded(LeaderboardScores.FromData, data)
end

-- saved : premier résultat de DataService.Save (true seulement si les données sont bien enregistrées)
function LeaderboardService:AfterSave(userId, values, saved)
	if self._sync and saved == true and values then
		guarded(self._sync.Submit, self._sync, userId, values)
	end
end

-- Arrivée : rattrape un joueur jamais classé ou une écriture perdue. canSave = false : ses données ne
-- viennent pas de sa sauvegarde, elles ne sont pas classées.
function LeaderboardService:AfterLoad(userId, data, canSave)
	if self._sync then
		guarded(self._sync.Return, self._sync, userId)
		self:AfterSave(userId, self:Capture(data), canSave)
	end
end

function LeaderboardService:Release(userId)
	if self._sync then
		guarded(self._sync.Release, self._sync, userId)
	end
end

function LeaderboardService:Close()
	if self._sync then
		guarded(self._sync.Close, self._sync)
		guarded(self._reads.Close, self._reads)
	end
end

-- Écritures pas encore terminées (celle en cours comprise)
function LeaderboardService:Pending()
	return self._sync and guarded(self._sync.Pending, self._sync) or 0
end

-- Carte du joueur : score en direct, place d'après la dernière lecture (états : voir LeaderboardReads.Rank).
-- unavailable : ses données ne viennent pas de sa sauvegarde ; unscored : encore aucune victoire.
local function ownCard(reads, player, prof, category)
	if prof.canSave ~= true then
		return { state = "unavailable" }
	end
	local values = LeaderboardScores.FromData(prof.data)
	local value = values[category]
	if not value then
		return { state = values.level and "unscored" or "unavailable" }
	end
	local card = reads:Rank(category, player.UserId, value)
	for field, n in pairs(LeaderboardScores.Decode(category, value)) do
		card[field] = n
	end
	return card
end

-- Demande d'un joueur : une page d'un classement et sa propre carte. Renvoie ok, message, réponse.
-- réponse.state : ready, empty, loading ou error. stale : liste périmée, une nouvelle lecture est en route ;
-- failing : la dernière lecture a échoué. En aperçu, tout vient de l'exemple, carte du joueur comprise.
function LeaderboardService:View(player, prof, category, page)
	local now = self._clock()
	local asked = prof.leaderboardAsked or {}
	prof.leaderboardAsked = asked
	while asked[1] and now - asked[1] >= REQUEST_WINDOW do
		table.remove(asked, 1)
	end
	if #asked >= REQUESTS then
		return false, "Slow down a little!"
	end
	table.insert(asked, now)
	if not LeaderboardScores.IsCategory(category) or not LeaderboardScores.IsPage(page) then
		return false, "This ranking doesn't exist."
	end

	local reply = { mode = self.mode, category = category, page = page }
	local sample = self._preview and self._preview:Source()
	local reads, nameSource = self._reads, self._names
	if sample then
		reads, nameSource, player, prof = sample.reads, sample.names, sample.player, sample.prof
	end
	local deadline = now + MAX_WAIT
	local snapshot, status, failing = reads:Snapshot(category, deadline)
	if not snapshot then
		reply.state = status
	elseif #snapshot.rows == 0 then
		reply.state = snapshot.complete and "empty" or "error" -- error : que des lignes invalides
	else
		reply.state = "ready"
	end
	if reply.state == "ready" or reply.state == "empty" then
		reply.updatedAt, reply.stale, reply.failing = snapshot.at, status, failing or nil
		reply.rows = {}
		reply.pages = math.max(1, math.ceil(#snapshot.rows / Config.LeaderboardPageSize))
		local shown, userIds = {}, {}
		for i = (page - 1) * Config.LeaderboardPageSize + 1, math.min(page * Config.LeaderboardPageSize, #snapshot.rows) do
			table.insert(shown, snapshot.rows[i])
			table.insert(userIds, snapshot.rows[i].userId)
		end
		local names, more = nameSource:Get(userIds, deadline)
		reply.namesPending = more or nil -- des noms arriveront plus tard : redemander la page
		for _, row in ipairs(shown) do
			local line = LeaderboardScores.Decode(category, row.value)
			line.rank, line.userId, line.name = row.rank, row.userId, names[row.userId] or "Unknown player"
			if sample then -- aucun compte réel : pas de portrait à chercher
				line.userId, line.you = 0, row.userId == player.UserId or nil
			end
			table.insert(reply.rows, line)
		end
	end
	reply.me = ownCard(reads, player, prof, category)
	return true, nil, reply
end

LeaderboardService.Actions = {
	leaderboard = function(player, prof, _t, category, page)
		return LeaderboardService.Current:View(player, prof, category, page)
	end,
}
LeaderboardService.Quiet = { leaderboard = true } -- lecture seule

LeaderboardService.Current = LeaderboardService.New() -- celle du serveur

return LeaderboardService
