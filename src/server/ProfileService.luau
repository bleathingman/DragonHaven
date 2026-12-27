-- Dragon Haven : fiche publique des joueurs et dragon favori.
-- Une fiche ne contient que ce qui est listé dans Summary : jamais l'or, les gemmes, l'inventaire ni
-- la sauvegarde elle-même.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DragonHaven"):WaitForChild("Config"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))

local ProfileService = {}
local Actions = {}
ProfileService.Actions = Actions
ProfileService.Quiet = { viewProfile = true, setSettings = true } -- rien à renvoyer au client

-- Données d'un joueur présent et chargé, d'après son UserId (fourni par Main)
ProfileService.FindData = function(_userId)
	return nil
end

local function count(t)
	local n = 0
	for _ in pairs(t) do
		n += 1
	end
	return n
end

function ProfileService.Summary(data)
	local favorite = nil
	local id, chosen = Config.FavoriteDragon(data)
	if id then
		local dragon = data.dragons[id]
		-- surnom pas encore vérifié par le filtre Roblox : nom de l'espèce, comme sur l'île
		local hidden = PlotService.HiddenNicknames[dragon]
		favorite = {
			species = dragon.species,
			level = dragon.level,
			name = hidden and Config.Dragons[dragon.species].name or Config.DragonDisplayName(dragon),
			chosen = chosen,
		}
	end
	local badges = {}
	for _, ach in ipairs(Config.Achievements) do
		badges[ach.id] = Config.AchievementTier(data, ach)
	end
	return {
		level = (Config.LevelFromXp(data.xp)),
		dragons = count(data.dragons),
		species = count(data.book),
		hatched = data.stats.hatched or 0,
		breeds = data.stats.breeds or 0,
		battlesWon = data.stats.battlesWon or 0,
		campaign = count(data.campaign),
		favorite = favorite,
		badges = badges,
	}
end

function Actions.viewProfile(_player, _prof, _t, userId)
	if type(userId) ~= "number" or userId % 1 ~= 0 then
		return false, "This player isn't here."
	end
	local data = ProfileService.FindData(userId)
	if not data then
		return false, "This player isn't here anymore."
	end
	return true, nil, ProfileService.Summary(data)
end

-- Réglages du son du joueur : les deux valeurs, prises dans Config.SoundLevels
function Actions.setSettings(_player, prof, _t, music, sounds)
	if not (table.find(Config.SoundLevels, music) and table.find(Config.SoundLevels, sounds)) then
		return false
	end
	prof.data.settings = { music = music, sounds = sounds }
	return true
end

-- Choisit le dragon favori ; le même dragon une seconde fois : plus de favori choisi
function Actions.setFavorite(_player, prof, _t, dragonId)
	local data = prof.data
	local dragon = type(dragonId) == "string" and data.dragons[dragonId]
	if not dragon then
		return false, "This dragon is no longer here."
	end
	if data.favorite == dragonId then
		data.favorite = nil
		return true, "Favorite removed."
	end
	data.favorite = dragonId
	return true, "❤️ " .. Config.DragonDisplayName(dragon) .. " is your favorite!"
end

return ProfileService
