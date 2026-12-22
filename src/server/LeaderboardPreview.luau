-- Dragon Haven : classements d'exemple, dans Studio seulement (voir LeaderboardService, qui ne charge ce module
-- qu'en aperçu). 130 joueurs inventés, lus par le même code que les vrais classements (LeaderboardReads : tri,
-- égalités, rangs, pages, top 1000) dans des magasins en mémoire, qu'on ne peut que lire.
-- Rien de réel n'y entre : ni le score du joueur qui teste, ni un compte Roblox (nom, UserId, portrait).
--
-- Pour voir un autre état : attribut DH_LeaderboardPreview de ServerStorage, modifiable pendant le Play.
--   empty : classements vides ; error : lecture en panne ; slow : lecture lente ;
--   unranked : moi sans victoire ; nosave : ma sauvegarde n'est pas chargée
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local LeaderboardReads = require(script.Parent:WaitForChild("LeaderboardReads"))
local LeaderboardScores = require(script.Parent:WaitForChild("LeaderboardScores"))

local LeaderboardPreview = {}
LeaderboardPreview.__index = LeaderboardPreview

local COUNT = 130 -- plus que les 100 places affichées ; le dernier, c'est « moi »
local BASE_ID = 9e15 -- numéros internes, bien au-delà des comptes Roblox ; jamais envoyés au client
local SLOW = 10 -- s : plus que l'attente du serveur, on voit donc « loading » puis la liste

local FIRST = { "Cinder", "Briar", "Dusk", "Ash", "Frost", "Gale", "Hollow", "Ivory", "Jade", "Moss", "Storm", "Thorn", "Umber" }
local SECOND = { "Skyborn", "Emberheart", "Nightscale", "Stormcaller", "Egghunter", "Cloudrider", "Goldclaw", "Moonwing", "Firetamer", "Stonehorn" }

-- XP totale d'un joueur de ce niveau, avancé de part (0 à 1) vers le suivant
local function xpAt(level, part)
	local xp = 0
	for _ = 2, level do
		local _, _, need = Config.LevelFromXp(xp)
		xp += need
	end
	local _, _, need = Config.LevelFromXp(xp)
	return xp + math.floor(need * part)
end

-- Même forme que les données d'un joueur, pour passer par LeaderboardScores.FromData
local function sampleData(xp, species, wins)
	local book = {}
	for i = 1, species do
		book[Config.DragonOrder[i]] = { at = 0, via = "sample", count = 1 }
	end
	return { xp = xp, book = book, stats = { battlesWon = wins } }
end

-- Joueur i sur 129, du plus haut niveau au plus bas
local function person(i)
	local total = #Config.DragonOrder
	local twin = i == 41 and 40 or i -- 40 et 41 : même XP
	local xp = xpAt(42 - (twin - 1) // 4, 0.8 - 0.2 * ((twin - 1) % 4))
	local species = math.clamp(math.floor(total - (total - 1) * (i - 1) / 128 + 0.5) - i * 5 % 4, 1, total)
	local wins = math.floor(2400 * 0.965 ^ (i * 37 % 129))
	if i <= 3 then
		wins = i == 1 and 2950 or 2600 -- deux joueurs à la 2e place, donc pas de 3e
	end
	return sampleData(xp, species, wins)
end

-- Moi : dans la liste pour le niveau et les victoires, au-delà des 100 premiers pour les espèces
local function me(scene)
	return sampleData(xpAt(36, 0.5), 1, scene == "unranked" and 0 or 640)
end

-- Magasin trié en mémoire : la seule fonction de lecture, aucune d'écriture
local function sampleStore(scene, values, wait)
	local list = {}
	for key, value in pairs(values) do
		table.insert(list, { key = key, value = value })
	end
	table.sort(list, function(a, b)
		return a.value > b.value or (a.value == b.value and a.key < b.key)
	end)
	return {
		GetSortedAsync = function(_, _ascending, size)
			if scene == "error" then
				error("panne d'exemple (DH_LeaderboardPreview)")
			elseif scene == "slow" then
				wait(SLOW)
			end
			local first = 1
			local pages = {}
			local function update()
				pages.IsFinished = first + size > #list
			end
			function pages:GetCurrentPage()
				return table.move(list, first, math.min(first + size - 1, #list), 1, {})
			end
			function pages:AdvanceToNextPageAsync()
				first += size
				update()
			end
			update()
			return pages
		end,
	}
end

-- deps : clock, now, wait, spawn (voir LeaderboardReads) ; scene() (facultatif, pour les tests) -> état voulu
function LeaderboardPreview.New(deps)
	return setmetatable({ _deps = deps, _current = nil }, LeaderboardPreview)
end

local function build(deps, scene)
	local names, values = {}, {}
	for _, board in ipairs(Config.Leaderboards) do
		values[board.id] = {}
	end
	local player = { UserId = BASE_ID + COUNT }
	local prof = { data = me(scene), canSave = scene ~= "nosave" }
	if scene ~= "empty" then
		for i = 1, COUNT do
			local userId = BASE_ID + i
			names[userId] = FIRST[(i - 1) % #FIRST + 1] .. " " .. SECOND[(i - 1) % #SECOND + 1]
			for category, value in pairs(LeaderboardScores.FromData(i == COUNT and prof.data or person(i))) do
				values[category][LeaderboardScores.KeyFor(userId)] = value
			end
		end
	end
	local stores = {}
	for category, list in pairs(values) do
		stores[category] = sampleStore(scene, list, deps.wait)
	end
	return {
		scene = scene,
		player = player,
		prof = prof,
		reads = LeaderboardReads.New({
			store = function(category)
				return stores[category]
			end,
			clock = deps.clock, now = deps.now, wait = deps.wait, spawn = deps.spawn,
			listLimit = function()
				return math.huge -- aucune requête Roblox : pas de limite à respecter
			end,
		}),
		names = {
			Get = function()
				return names, false
			end,
		},
	}
end

-- Exemple du moment : { reads, names, player, prof } ; refait quand l'état voulu change
function LeaderboardPreview:Source()
	local scene
	if self._deps.scene then
		scene = self._deps.scene()
	else
		scene = ServerStorage:GetAttribute("DH_LeaderboardPreview")
	end
	if not self._current or self._current.scene ~= scene then
		self._current = build(self._deps, scene)
	end
	return self._current
end

return LeaderboardPreview
