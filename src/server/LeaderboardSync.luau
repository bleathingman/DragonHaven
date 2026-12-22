-- Dragon Haven : file d'écriture des classements.
-- Submit ne fait que ranger les valeurs et rend la main tout de suite : une sauvegarde n'attend jamais le
-- classement. Un seul fil écrit, un élément à la fois, et s'arrête quand la file est vide.
--   * Une nouvelle valeur du même joueur remplace celle qui attend.
--   * Un échec remet l'élément en file pour plus tard ; les autres passent pendant ce temps.
--   * Une écriture sans réponse compte comme un échec ; si elle aboutit plus tard, elle est sans danger.
--   * Un score enregistré ne baisse jamais (UpdateAsync), donc ni un serveur en retard ni un nouvel essai
--     après une écriture en fait réussie ne peuvent l'abîmer.
local LeaderboardScores = require(script.Parent:WaitForChild("LeaderboardScores"))
local callWithTimeout = require(script.Parent:WaitForChild("LeaderboardTimeout"))
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("DragonHaven"):WaitForChild("Config"))

local LeaderboardSync = {}
LeaderboardSync.__index = LeaderboardSync

local SPACING = 1 -- s entre deux écritures
local MAX_TRIES = 5 -- essais avant abandon (attentes de 2, 4, 8 et 16 s) ; la sauvegarde suivante resoumettra
local CLOSING_TRIES = 2 -- à la fermeture du serveur
local CLOSING_RETRY = 0.5 -- s
local CLOSING_POLL = 0.1 -- s
local CLOSING_LIMIT = 3 -- s sans réponse avant de compter un échec (hors fermeture : voir LeaderboardTimeout)

-- deps : store(catégorie) -> magasin ou nil ; hasBudget() -> booléen ; clock() ; wait(s) ; spawn(fonction) ;
-- written(catégorie, userId, valeur) (facultatif) : appelé quand le magasin contient cette valeur
function LeaderboardSync.New(deps)
	return setmetatable({
		_deps = deps,
		_items = {}, -- file, la plus ancienne d'abord : { category, userId, value, tries, notBefore }
		_written = {}, -- userId -> { [catégorie] = plus grande valeur connue du magasin }
		_left = {}, -- userId -> true : parti, à oublier dès que ses écritures sont finies
		_running = false,
		_closing = false,
	}, LeaderboardSync)
end

function LeaderboardSync:Pending()
	return #self._items
end

local function find(self, category, userId)
	for i, item in ipairs(self._items) do
		if item.userId == userId and (category == nil or item.category == category) then
			return item, i
		end
	end
	return nil
end

local function forgetIfDone(self, userId)
	if self._left[userId] and not find(self, nil, userId) then
		self._left[userId] = nil
		self._written[userId] = nil
	end
end

-- values : { [catégorie] = entier } (LeaderboardScores.FromData). Seules les valeurs qui montent sont rangées.
function LeaderboardSync:Submit(userId, values)
	if not LeaderboardScores.KeyFor(userId) or type(values) ~= "table" then
		return
	end
	local written = self._written[userId] or {}
	for _, board in ipairs(Config.Leaderboards) do
		local value = values[board.id]
		if LeaderboardScores.Decode(board.id, value) and value > (written[board.id] or -1) then
			local item = find(self, board.id, userId)
			if item then
				item.value = math.max(item.value, value) -- l'attente après un échec est gardée
			else
				table.insert(self._items, { category = board.id, userId = userId, value = value, tries = 0, notBefore = 0 })
			end
		end
	end
	if #self._items > 0 and not self._running then
		self._running = true
		self._deps.spawn(function()
			-- quoi qu'il arrive, _running retombe : sinon plus aucune écriture jusqu'à la fin du serveur
			local ok, err = pcall(function()
				while #self._items > 0 do
					local stepped, delay = pcall(self.Step, self)
					if not stepped then
						warn("[DragonHaven] Classements :", delay)
						delay = SPACING
					end
					self._deps.wait(math.min(delay, self._closing and CLOSING_POLL or SPACING))
				end
			end)
			self._running = false
			if not ok then
				warn("[DragonHaven] Classements :", err)
			end
		end)
	end
end

-- Écrit au plus un élément. Renvoie le délai (s) avant de pouvoir continuer.
function LeaderboardSync:Step()
	local now = self._deps.clock()
	local item, soonest = nil, math.huge
	for _, candidate in ipairs(self._items) do
		if candidate.notBefore <= now then
			item = candidate
			break
		end
		soonest = math.min(soonest, candidate.notBefore - now)
	end
	if not item then
		return soonest
	end
	local asked, hasBudget = pcall(self._deps.hasBudget)
	if not (asked and hasBudget) then
		return SPACING -- budget épuisé ou impossible à lire : on attend, rien n'est perdu
	end

	local sent, known = item.value, item.value
	local ok, err = pcall(function()
		local store = self._deps.store(item.category)
		if not store then
			error("magasin indisponible")
		end
		callWithTimeout(self._deps, function()
			store:UpdateAsync(LeaderboardScores.KeyFor(item.userId), function(old)
				if type(old) == "number" and old >= sent then
					known = old
					return nil -- annule l'écriture : le magasin a déjà aussi bien
				end
				known = sent
				return sent
			end)
		end, function()
			return self._closing and CLOSING_LIMIT or nil
		end)
	end)

	-- l'appel a pu durer : la valeur de l'élément a pu monter entre-temps
	local done
	if ok then
		local written = self._written[item.userId] or {}
		self._written[item.userId] = written
		written[item.category] = math.max(known, written[item.category] or 0)
		done = item.value <= known
		item.tries, item.notBefore = 0, 0
		if self._deps.written then
			self._deps.written(item.category, item.userId, known)
		end
	else
		item.tries += 1
		done = item.tries >= (self._closing and CLOSING_TRIES or MAX_TRIES)
		item.notBefore = self._deps.clock() + (self._closing and CLOSING_RETRY or 2 ^ item.tries)
		if done then
			warn("[DragonHaven] Classement non mis à jour :", item.category, err)
		end
	end
	if done then
		table.remove(self._items, (table.find(self._items, item)))
		forgetIfDone(self, item.userId)
	end
	return self._closing and 0 or SPACING
end

-- Joueur parti : ses écritures en attente partent quand même, puis il est oublié
function LeaderboardSync:Release(userId)
	self._left[userId] = true
	forgetIfDone(self, userId)
end

function LeaderboardSync:Return(userId)
	self._left[userId] = nil
end

-- Fermeture du serveur : plus de pause entre les écritures, attentes en cours annulées, moins d'essais
function LeaderboardSync:Close()
	self._closing = true
	for _, item in ipairs(self._items) do
		item.tries, item.notBefore = 0, 0
	end
end

return LeaderboardSync
