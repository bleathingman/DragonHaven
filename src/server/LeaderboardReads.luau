-- Dragon Haven : lecture des classements, partagée par tous les joueurs du serveur.
--   * Photo : les 100 premiers d'un classement, gardés 2 min. Périmée, elle est servie quand même pendant
--     qu'une nouvelle lecture se fait derrière ; en cas d'échec elle reste, avec sa vraie date.
--   * Extension : les 1000 premiers, lus à la demande pour situer un joueur hors du top 100, gardés 15 min.
--     Réunie avec la photo par UserId : chacun compte une fois.
-- Rang = 1 + nombre d'autres joueurs ayant une valeur supérieure : deux joueurs à égalité ont le même.
--
-- Limites du rang au-delà de 100, d'où « approché » :
--   * l'extension est datée du début de sa lecture, qui peut prendre quelques minutes ;
--   * un joueur qui change de place pendant la lecture peut passer entre deux pages et manquer : le rang
--     affiché peut alors être décalé d'une place ou plus.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local LeaderboardScores = require(script.Parent:WaitForChild("LeaderboardScores"))
local callWithTimeout = require(script.Parent:WaitForChild("LeaderboardTimeout"))

local LeaderboardReads = {}
LeaderboardReads.__index = LeaderboardReads

local SNAPSHOT_LIFE = 120 -- s
local EXTENSION_LIFE = 900 -- s
local EXTENSION_PAGES = 10
local EXTENSION_RESERVE = 3 -- lectures laissées aux photos des trois classements
local EXTENSION_TIMEOUT = 600 -- s : au-delà, lecture abandonnée
local EXTENSION_POLL = 5 -- s entre deux essais quand la limite est atteinte
local RETRY_FIRST, RETRY_MAX = 30, 600 -- s après un échec : 30, 60, 120… jusqu'à 10 min
local POLL = 0.1 -- s

LeaderboardReads.Reach = EXTENSION_PAGES * 100 -- dernière place qu'on peut situer

-- Lectures triées permises par minute sur ce serveur (limite documentée par Roblox). On compte nous-mêmes :
-- GetRequestBudgetForRequestType renvoie toujours 0 pour OrderedList.
local function defaultListLimit()
	return 5 + 2 * #Players:GetPlayers()
end

-- deps : store(catégorie) -> magasin ou nil ; clock() ; now() -> date ; wait(s) ; spawn(fonction) ;
-- listLimit() (facultatif) -> lectures par minute
function LeaderboardReads.New(deps)
	local self = setmetatable({
		_deps = deps,
		_boards = {},
		_calls = {}, -- heures des lectures de la dernière minute, tous classements réunis
		_extending = false, -- une seule extension à la fois, tous classements réunis
		_closed = false,
	}, LeaderboardReads)
	for _, board in ipairs(Config.Leaderboards) do
		self._boards[board.id] = {
			snapshot = { tries = 0, retryAt = 0 }, -- + data, reading
			extension = { tries = 0, retryAt = 0 }, -- + data, reading, queued
			recorded = {}, -- userId -> valeur écrite par ce serveur depuis le début de la dernière lecture
		}
	end
	return self
end

-- Réserve une lecture. Sinon (reserve lectures doivent rester libres) : false et le temps (s) avant que la plus
-- ancienne ne compte plus.
local function takeCall(self, reserve)
	local now = self._deps.clock()
	while self._calls[1] and now - self._calls[1] >= 60 do
		table.remove(self._calls, 1)
	end
	local limit = (self._deps.listLimit or defaultListLimit)()
	if #self._calls + reserve >= limit then
		return false, self._calls[1] and self._calls[1] + 60 - now or 60
	end
	table.insert(self._calls, now)
	return true
end

-- Ajoute les lignes valables d'une page à values (userId -> valeur) ; les autres sont sautées
local function addPage(values, category, page)
	for _, row in ipairs(page) do
		local userId = LeaderboardScores.UserIdFromKey(row.key)
		if userId and LeaderboardScores.Decode(category, row.value) then
			values[userId] = math.max(row.value, values[userId] or 0)
		end
	end
end

-- Refait les lignes de la photo d'après ses valeurs : ordre, rangs partagés, 100 lignes au plus
local function rebuild(snapshot)
	local rows = {}
	for userId, value in pairs(snapshot.values) do
		table.insert(rows, { userId = userId, value = value })
	end
	table.sort(rows, function(a, b)
		if a.value ~= b.value then
			return a.value > b.value
		end
		return a.userId < b.userId
	end)
	while #rows > Config.LeaderboardSize do
		snapshot.values[table.remove(rows).userId] = nil
		snapshot.complete = false
	end
	for i, row in ipairs(rows) do
		local above = rows[i - 1]
		row.rank = above and above.value == row.value and above.rank or i
	end
	snapshot.rows = rows
	snapshot.lowest = rows[1] and rows[#rows].value
end

-- Première page du classement, du plus haut au plus bas
local function firstPage(self, store)
	return callWithTimeout(self._deps, function()
		return store:GetSortedAsync(false, 100)
	end)
end

local function readSnapshot(self, category)
	local board = self._boards[category]
	local store = self._deps.store(category) or error("magasin indisponible")
	-- Notre propre limite n'est pas une panne : la lecture part dès qu'une place se libère. Cas réel : plusieurs
	-- joueurs partent d'un coup, la limite baisse et les lectures déjà faites la dépassent.
	local free, delay = takeCall(self, 0)
	while not free do
		self._deps.wait(delay)
		if self._closed then
			error("serveur en fermeture")
		end
		free, delay = takeCall(self, 0)
	end
	board.recorded = {}
	local snapshot = { values = {}, at = self._deps.now(), clock = self._deps.clock() }
	local pages = firstPage(self, store)
	local page = pages:GetCurrentPage()
	addPage(snapshot.values, category, page)
	snapshot.complete = pages.IsFinished == true -- et non d'après le nombre de lignes : certaines sont sautées
	-- Une valeur sous la dernière ligne lue n'est pas dans les 100 premiers, même si une ligne invalide a
	-- laissé une place : l'ajouter lui donnerait un faux rang.
	local last = page[#page]
	local floor = snapshot.complete and 0 or (last and tonumber(last.value) or math.huge)
	for userId, value in pairs(board.recorded) do
		if value >= floor then
			snapshot.values[userId] = math.max(value, snapshot.values[userId] or 0)
		end
	end
	rebuild(snapshot)
	return snapshot
end

-- Renvoie l'extension entière, ou lève une erreur : une lecture interrompue n'est jamais utilisée
local function readExtension(self, category)
	local store = self._deps.store(category) or error("magasin indisponible")
	local began = self._deps.clock()
	local function waitForCall()
		while true do
			if self._closed or self._deps.clock() - began > EXTENSION_TIMEOUT then
				error("lecture du top " .. LeaderboardReads.Reach .. " abandonnée")
			end
			if takeCall(self, EXTENSION_RESERVE) then
				return
			end
			self._deps.wait(EXTENSION_POLL)
		end
	end
	waitForCall()
	local extension = { values = {}, at = self._deps.now(), clock = self._deps.clock() }
	local pages = firstPage(self, store)
	addPage(extension.values, category, pages:GetCurrentPage())
	for _ = 2, EXTENSION_PAGES do
		if pages.IsFinished then
			break
		end
		waitForCall()
		callWithTimeout(self._deps, function()
			pages:AdvanceToNextPageAsync()
		end)
		addPage(extension.values, category, pages:GetCurrentPage())
	end
	extension.complete = pages.IsFinished == true
	for _, value in pairs(extension.values) do
		extension.lowest = math.min(value, extension.lowest or value)
	end
	return extension
end

-- Lance read et range son résultat dans entry ; un échec garde l'ancien et repousse l'essai suivant
local function run(self, entry, category, read)
	entry.reading = true
	local ok, result = pcall(read, self, category)
	if ok then
		entry.data, entry.tries, entry.retryAt = result, 0, 0
	else
		entry.tries += 1
		entry.retryAt = self._deps.clock() + math.min(RETRY_FIRST * 2 ^ (entry.tries - 1), RETRY_MAX)
		warn("[DragonHaven] Classement non lu :", category, result)
	end
	entry.reading = false
end

local function needed(self, entry, life)
	local now = self._deps.clock()
	return not self._closed and not entry.reading and now >= entry.retryAt and (not entry.data or now - entry.data.clock >= life)
end

local function refreshExtension(self, category)
	local entry = self._boards[category].extension
	if entry.queued or not needed(self, entry, EXTENSION_LIFE) then
		return
	end
	entry.queued = true
	if self._extending then
		return -- le fil en cours la prendra ensuite
	end
	self._extending = true
	self._deps.spawn(function()
		local found
		repeat
			found = false
			for id, board in pairs(self._boards) do
				if board.extension.queued then
					found = true
					run(self, board.extension, id, readExtension)
					board.extension.queued = nil
				end
			end
		until not found
		self._extending = false
	end)
end

-- Photo d'un classement, true si elle est périmée, et true si la dernière lecture a échoué (sinon une nouvelle est
-- en route). Sans photo : nil et "loading" / "error". N'attend (jusqu'à l'heure deadline) que s'il n'y en a pas.
function LeaderboardReads:Snapshot(category, deadline)
	local entry = self._boards[category].snapshot
	if needed(self, entry, SNAPSHOT_LIFE) then
		self._deps.spawn(function()
			run(self, entry, category, readSnapshot)
		end)
	end
	while not entry.data and entry.reading and self._deps.clock() < deadline do
		self._deps.wait(POLL)
	end
	if entry.data then
		return entry.data, self._deps.clock() - entry.data.clock >= SNAPSHOT_LIFE, entry.tries > 0
	end
	return nil, entry.reading and "loading" or "error"
end

-- Score écrit avec succès par ce serveur : la photo le montre sans attendre la prochaine lecture
function LeaderboardReads:Record(category, userId, value)
	local board = self._boards[category]
	board.recorded[userId] = math.max(value, board.recorded[userId] or 0)
	local snapshot = board.snapshot.data
	if snapshot and value > (snapshot.values[userId] or -1) and (snapshot.complete or value >= (snapshot.lowest or math.huge)) then
		snapshot.values[userId] = value
		rebuild(snapshot)
	end
end

-- Autres joueurs ayant une valeur supérieure, dans la photo réunie à l'extension (facultative).
-- La photo passe d'abord. Avec l'extension, value est sous la dernière ligne de la photo : tous ceux de la
-- photo sont donc devant, quelle que soit celle des deux lectures qui est la plus récente.
local function countAbove(userId, value, snapshot, extension)
	local above = 0
	for other, theirs in pairs(snapshot.values) do
		if other ~= userId and theirs > value then
			above += 1
		end
	end
	for other, theirs in pairs(extension and extension.values or {}) do
		if other ~= userId and not snapshot.values[other] and theirs > value then
			above += 1
		end
	end
	return above
end

-- Place d'un joueur d'après sa valeur actuelle. N'attend jamais. Renvoie { state, ... } :
--   ranked      rank, asOf               : exact à l'heure de la photo
--   approximate rank, asOf               : d'après l'extension
--   below       limit, asOf              : plus loin que la dernière place lue
--   finding                              : extension en cours de lecture
--   unknown                              : rang indisponible
function LeaderboardReads:Rank(category, userId, value)
	local board = self._boards[category]
	local snapshot = board.snapshot.data
	if not snapshot then
		return { state = "unknown" }
	end
	if snapshot.complete or (snapshot.lowest and value >= snapshot.lowest) then
		return { state = "ranked", rank = countAbove(userId, value, snapshot) + 1, asOf = snapshot.at }
	end
	refreshExtension(self, category)
	local extension = board.extension.data
	if not extension then
		return { state = (board.extension.queued or board.extension.reading) and "finding" or "unknown" }
	end
	if extension.complete or (extension.lowest and value >= extension.lowest) then
		local rank = countAbove(userId, value, snapshot, extension) + 1
		if rank <= LeaderboardReads.Reach then
			return { state = "approximate", rank = rank, asOf = extension.at }
		end
	elseif not extension.lowest then
		return { state = "unknown" } -- que des lignes invalides : on ne sait rien
	end
	return { state = "below", limit = LeaderboardReads.Reach, asOf = extension.at }
end

-- Fermeture du serveur : plus aucune nouvelle lecture
function LeaderboardReads:Close()
	self._closed = true
end

return LeaderboardReads
