-- Dragon Haven : noms affichés des joueurs classés, y compris ceux qui ne sont pas là.
-- Roblox limite cette recherche à 250 résultats par minute : on ne demande que les noms de la page voulue,
-- une seule fois chacun. Un nom introuvable reste nil : jamais de nom inventé.
local callWithTimeout = require(script.Parent:WaitForChild("LeaderboardTimeout"))

local LeaderboardNames = {}
LeaderboardNames.__index = LeaderboardNames

local PER_MINUTE = 200 -- noms demandés au plus (250 permis)
local RETRY_ERROR = 30 -- s avant de redemander après une panne
local RETRY_MISSING = 600 -- s avant de redemander un compte que Roblox ne renvoie pas
local MAX_KEPT = 2000 -- noms gardés en mémoire
local POLL = 0.1 -- s

-- deps : fetch(liste d'UserId) -> { { Id, DisplayName } } ; clock() ; wait(s) ; spawn(fonction)
function LeaderboardNames.New(deps)
	return setmetatable({
		_deps = deps,
		_known = {}, -- userId -> { name } ou { retryAt, missing } (missing : compte que Roblox ne renvoie pas)
		_count = 0,
		_pending = {}, -- userId -> true : recherche en cours
		_asked = {}, -- recherches de la dernière minute : { at, count }
	}, LeaderboardNames)
end

local function allowed(self, count)
	local now = self._deps.clock()
	while self._asked[1] and now - self._asked[1].at >= 60 do
		table.remove(self._asked, 1)
	end
	for _, asked in ipairs(self._asked) do
		count += asked.count
	end
	return count <= PER_MINUTE
end

local function remember(self, userId, entry)
	if not self._known[userId] then
		self._count += 1
	end
	self._known[userId] = entry
end

local function lookUp(self, userIds)
	for _, userId in ipairs(userIds) do
		self._pending[userId] = true
	end
	table.insert(self._asked, { at = self._deps.clock(), count = #userIds })
	self._deps.spawn(function()
		local names = {}
		local ok, err = pcall(function()
			local infos = callWithTimeout(self._deps, function()
				return self._deps.fetch(userIds)
			end)
			for _, info in ipairs(infos) do
				if type(info.DisplayName) == "string" and info.DisplayName ~= "" then
					names[info.Id] = info.DisplayName
				end
			end
		end)
		if not ok then
			warn("[DragonHaven] Noms des joueurs classés :", err)
		end
		local retryAt = self._deps.clock() + (ok and RETRY_MISSING or RETRY_ERROR)
		for _, userId in ipairs(userIds) do
			remember(self, userId, names[userId] and { name = names[userId] } or { retryAt = retryAt, missing = ok })
			self._pending[userId] = nil
		end
	end)
end

-- Noms connus parmi userIds : { [userId] = nom }, et true s'il en manque qu'on pourra obtenir plus tard
-- (recherche en cours, en panne ou reportée ; pas les comptes introuvables).
-- Attend une recherche qui vient de partir jusqu'à l'heure deadline.
function LeaderboardNames:Get(userIds, deadline)
	if self._count > MAX_KEPT then
		self._known, self._count = {}, 0
	end
	local now, missing = self._deps.clock(), {}
	for _, userId in ipairs(userIds) do
		local known = self._known[userId]
		if not self._pending[userId] and (not known or (known.retryAt and now >= known.retryAt)) then
			table.insert(missing, userId)
		end
	end
	if #missing > 0 and allowed(self, #missing) then
		lookUp(self, missing)
	end

	local function waiting()
		for _, userId in ipairs(userIds) do
			if self._pending[userId] then
				return true
			end
		end
		return false
	end
	while waiting() and self._deps.clock() < deadline do
		self._deps.wait(POLL)
	end
	local names, more = {}, false
	for _, userId in ipairs(userIds) do
		local known = self._known[userId]
		names[userId] = known and known.name
		more = more or not known or not (known.name or known.missing)
	end
	return names, more
end

return LeaderboardNames
