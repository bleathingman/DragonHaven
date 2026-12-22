-- Dragon Haven : valeurs des classements. Fonctions pures : aucun magasin, aucun joueur, aucune attente.
-- Chaque classement range un seul entier par joueur, qui donne à la fois l'ordre et le départage :
--   level      : XP totale (le niveau s'en déduit, donc niveau puis XP)
--   collection : espèces découvertes × 1000 + niveau
--   victories  : victoires × 1000 + niveau
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))

local LeaderboardScores = {}

local TIE = 1000 -- place laissée au niveau (99 au plus) dans les classements à départage
local MAX_VALUE = 2 ^ 53 - 1 -- plus grand entier exact d'un nombre Luau
local MAX_COUNT = 1e9 -- espèces ou victoires : au-delà, plafonné
local KEY_PREFIX = "User_"

local function isInteger(n, min, max)
	return type(n) == "number" and n >= min and n <= max and n % 1 == 0 -- NaN : comparaisons fausses
end

-- Nombre fini, positif ou nul, éventuellement décimal
local function isAmount(n)
	return type(n) == "number" and n >= 0 and n < math.huge
end

function LeaderboardScores.IsCategory(id)
	return type(id) == "string" and Config.LeaderboardById[id] ~= nil
end

function LeaderboardScores.IsPage(page)
	return isInteger(page, 1, math.ceil(Config.LeaderboardSize / Config.LeaderboardPageSize))
end

-- Valeur à classer, d'après { xp } (level) ou { count, level } (collection, victories).
-- nil : rien à classer (données invalides, ou compte à zéro : un joueur sans victoire n'est pas classé).
function LeaderboardScores.Encode(id, score)
	if not LeaderboardScores.IsCategory(id) or type(score) ~= "table" then
		return nil
	end
	if id == "level" then
		local xp = score.xp
		if not isAmount(xp) then
			return nil
		end
		return math.min(math.floor(xp), MAX_VALUE)
	end
	local count, level = score.count, score.level
	if not isInteger(count, 1, MAX_VALUE) or not isInteger(level, 1, TIE - 1) then
		return nil
	end
	return math.min(count, MAX_COUNT) * TIE + level
end

-- Inverse de Encode : { level, xp } ou { count, level }. nil si la valeur lue n'est pas valable.
function LeaderboardScores.Decode(id, value)
	if not LeaderboardScores.IsCategory(id) or not isInteger(value, 0, MAX_VALUE) then
		return nil
	end
	if id == "level" then
		return { level = (Config.LevelFromXp(value)), xp = value }
	end
	local count, level = value // TIE, value % TIE
	if count < 1 or count > MAX_COUNT or level < 1 then
		return nil
	end
	return { count = count, level = level }
end

-- Les trois valeurs d'un joueur, lues dans ses données de sauvegarde : { [catégorie] = entier }.
-- Une catégorie absente n'est pas à classer (aucune victoire, ou données invalides).
-- Mêmes sources que la fiche du joueur : data.xp, data.book (espèces, pas dragons) et data.stats.battlesWon.
function LeaderboardScores.FromData(data)
	if type(data) ~= "table" or not isAmount(data.xp) then
		return {} -- sans XP valable, pas de niveau : aucun départage possible
	end
	local level = (Config.LevelFromXp(data.xp))
	local species = 0
	for id, entry in pairs(type(data.book) == "table" and data.book or {}) do
		if Config.Dragons[id] and type(entry) == "table" then
			species += 1
		end
	end
	local wins = type(data.stats) == "table" and data.stats.battlesWon or 0
	return {
		level = LeaderboardScores.Encode("level", { xp = data.xp }),
		collection = LeaderboardScores.Encode("collection", { count = species, level = level }),
		victories = LeaderboardScores.Encode("victories", { count = wins, level = level }),
	}
end

-- Clé d'un joueur, comme celle de sa sauvegarde ; nil pour les joueurs de test (UserId négatif)
function LeaderboardScores.KeyFor(userId)
	return isInteger(userId, 1, MAX_VALUE) and KEY_PREFIX .. string.format("%.0f", userId) or nil
end

-- UserId d'une clé lue dans un magasin ; nil si elle n'a pas exactement la forme écrite par KeyFor
function LeaderboardScores.UserIdFromKey(key)
	local digits = type(key) == "string" and string.match(key, "^" .. KEY_PREFIX .. "(%d+)$")
	local userId = digits and tonumber(digits)
	return userId and LeaderboardScores.KeyFor(userId) == key and userId or nil
end

return LeaderboardScores
