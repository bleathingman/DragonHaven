-- Dragon Haven : tests des règles du son (modules purs AudioRules et SoundList).
-- En Play, côté serveur : require(game.ServerStorage.DH_Tests.AudioTests)()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

return function()
	local client = StarterPlayer.StarterPlayerScripts.DragonHavenClient
	local AudioRules = require(client.AudioRules)
	local SoundList = require(client.SoundList)
	local Config = require(ReplicatedStorage.DragonHaven.Config)
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test

	local random = Random.new(7)
	local function pick(n)
		return random:NextInteger(1, n)
	end

	test("morceaux : tous présents, pas deux fois de suite le même", function()
		local names = { "day1", "day2", "day3" }
		local last
		for _ = 1, 50 do
			local order = AudioRules.shuffle(names, last, pick)
			eq(order[1] ~= last, true, "premier différent")
			local sorted = table.clone(order)
			table.sort(sorted)
			eq(table.concat(sorted, " "), "day1 day2 day3", "morceaux")
			last = order[#order]
		end
		eq(#AudioRules.shuffle({ "day1" }, "day1", pick), 1, "un seul morceau restant")
		eq(#AudioRules.shuffle({}, nil, pick), 0, "aucun morceau")
	end)

	test("écart minimal entre deux lectures", function()
		eq(AudioRules.canPlay(nil, 0, 2), true, "jamais joué")
		eq(AudioRules.canPlay(10, 11.9, 2), false, "trop tôt")
		eq(AudioRules.canPlay(10, 12, 2), true, "à temps")
	end)

	test("volumes des groupes selon les réglages", function()
		local settings = { music = 0.5, sounds = 2 }
		eq(AudioRules.groupVolume(settings, "music", false), 0.5, "musique")
		eq(AudioRules.groupVolume(settings, "music", true), 0.15, "musique baissée")
		eq(AudioRules.groupVolume(settings, "effects", true), 1, "effets bornés")
		eq(AudioRules.groupVolume(settings, "ambience", false), 1, "ambiance")
	end)

	-- une île de joueur à 300 studs du hub, entrée tournée vers lui
	local plot = CFrame.lookAt(Vector3.new(0, 0, 300), Vector3.zero)
	local function at(localPos, farms)
		local position = plot:PointToWorldSpace(localPos)
		local list = AudioRules.ambienceAt(position, { plot }, farms or {}, Config.Islands, Config.GridCell)
		return table.concat(list, " ")
	end
	local function isle(key)
		local i = Config.Islands[key]
		return Vector3.new(i.cx * Config.GridCell, i.height, i.cz * Config.GridCell)
	end

	test("ambiance selon l'endroit", function()
		eq(at(Vector3.zero), "islandAir", "centre de l'île")
		eq(at(Vector3.new(0, 0, 100)), "islandAir sea", "bord de l'île")
		eq(at(Vector3.new(0, 0, -180)), "sea", "pont vers le hub")
		eq(at(Vector3.new(0, 0, -300)), "islandAir", "centre du hub")
		eq(at(isle("volcanic")), "lava", "île volcanique")
		eq(at(isle("frozen")), "coldWind", "île gelée")
	end)

	test("près d'une ferme : deux boucles au plus", function()
		local spot = Vector3.new(0, 0, 100)
		local farms = { plot:PointToWorldSpace(spot) }
		eq(at(spot, farms), "islandAir farm", "ferme au bord")
		eq(at(Vector3.zero, farms), "islandAir", "ferme lointaine")
	end)

	test("sons : volumes renseignés, musique et ambiance sous les effets", function()
		for group, limit in { effects = 3, music = 0.25, ambience = 1.2 } do
			for name, def in SoundList[group] do
				eq(def.id > 0 and def.volume > 0 and def.volume <= limit, true, name)
			end
		end
	end)

	return kit.done()
end
