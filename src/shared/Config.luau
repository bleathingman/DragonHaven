-- Dragon Haven : configuration partagée (serveur + client).
-- Tout le contenu du jeu (éléments, raretés, espèces, stades…) est décrit ici : ajouter une espèce
-- ou un élément = ajouter une entrée, sans script dédié. Textes affichés au joueur : en anglais.
local Config = {}

Config.DataVersion = 6
Config.MaxLevel = 10
Config.HatcheryCapacity = 1 -- nids de la couveuse au départ (niveau 1) ; plus en gemmes, voir SlotUpgrades
Config.BreedMinLevel = 3
Config.BreedFoodCost = 500 -- 🍖 (valeur nutritive) payés au lancement d'un croisement (sinon croiser rapporte plus que produire)
Config.BreedHistoryMax = 10 -- croisements gardés dans l'historique du sanctuaire
Config.FarmCost = 60 -- ferme en plus ; la première est gratuite (voir BuildCost)
Config.StartGold = 300
Config.StartFood = { EmberBerries = 30 }
Config.NicknameMaxLength = 20
Config.NicknameCooldown = 60 -- s entre deux renommages (règle Roblox sur le texte filtré)
Config.SoundLevels = { 0, 0.5, 1 } -- seules valeurs des réglages du son (Off, Low, High)
Config.GoldPerXp = 25 -- 1 XP pour 25 or récoltés au total
Config.PrismoraChance = 0.25 -- recette de Prismora (les quatre éléments des deux parents)
Config.PrismoraGuarantee = 4 -- essai auquel Prismora est certaine

-- Grille de construction : 1 case = 4 studs, coordonnées dans le repère de l'île
-- (origine = centre de l'île au niveau du sol, -Z vers le hub / l'entrée).
Config.GridCell = 4
Config.GridLimit = 64 -- |coordonnée de case| maximale acceptée par le serveur (îles bonus jusqu'à 52)

-- Taille des bâtiments en cases (largeur X, profondeur Z, avant rotation)
Config.Buildings = {
	habitat = { name = "Habitat", size = { 5, 5 } },
	farm = { name = "Food Farm", size = { 5, 5 } },
}

-- Niveaux des bâtiments. costMult = multiplicateur du prix de l'habitat ; minLevel = niveau joueur requis
Config.HabitatLevels = {
	{ capacity = 3, goldCap = 1000 },
	{ capacity = 4, goldCap = 2500, costMult = 4, minLevel = 3 },
	{ capacity = 5, goldCap = 4000, costMult = 12, minLevel = 6 },
}
-- Fermes : niveau du bâtiment = palier. slots = productions en même temps ; cost = prix de l'amélioration
-- vers ce palier. Un palier donne accès aux aliments (Config.Foods) du même palier et des précédents.
Config.FarmTiers = {
	{ name = "Basic Food Farm", short = "Basic", slots = 1, cost = 0, minLevel = 1, color = Color3.fromRGB(105, 200, 80) },
	{ name = "Advanced Food Farm", short = "Advanced", slots = 2, cost = 10000, minLevel = 10, color = Color3.fromRGB(60, 150, 255) },
	{ name = "Dragon Food Farm", short = "Premium", slots = 3, cost = 50000, minLevel = 20, color = Color3.fromRGB(170, 95, 240) },
}
Config.SellRefund = 0.5 -- part de l'or investi rendue quand on vend un bâtiment

-- Zones constructibles, en cases [x0, x1[ × [z0, z1[. cost = 0 : débloquée dès le départ.
-- Île de 220 studs de diamètre (rayon 27 cases). Chaque zone contient l'ancienne zone du même nom :
-- les bâtiments des anciennes sauvegardes restent valides.
Config.Zones = {
	{ id = "centre", name = "Center", x0 = -10, z0 = -6, x1 = 10, z1 = 8, cost = 0 },
	{ id = "prairie", name = "Meadow", x0 = -10, z0 = 8, x1 = 10, z1 = 20, cost = 750, minLevel = 3 },
	-- Vu depuis l'entrée (on regarde vers +Z), +X est à gauche : l'ouest
	{ id = "ouest", name = "West Shore", x0 = 10, z0 = -6, x1 = 22, z1 = 12, cost = 2000, minLevel = 5 },
	{ id = "est", name = "East Shore", x0 = -22, z0 = -6, x1 = -10, z1 = 12, cost = 2000, minLevel = 5 },
}
-- Îles bonus : petites îles à thème reliées à l'île du joueur par un pont (construites dans la place,
-- voir tools/studio/islands.luau). Centre en cases dans le repère de l'île ; 4 parcelles de 10 × 10 cases.
-- La 1re parcelle s'achète avec l'île (niveau + or), les 3 autres ensuite. Les habitats de l'élément
-- de l'île y produisent `bonus` d'or en plus. `height` : hauteur du sol de l'île (studs) par rapport à l'île
-- principale ; les zones la reprennent (`zone.y`), voir Grid.HeightAt.
Config.Islands = {
	volcanic = {
		name = "Volcanic Isle", emoji = "🌋", element = "Fire", bonus = 0.25, cx = 38, cz = 42, height = 18,
		minLevel = 6, cost = 4000, parcelCosts = { 2500, 4000, 6000 },
	},
	frozen = {
		name = "Frozen Isle", emoji = "❄️", element = "Ice", bonus = 0.25, cx = -38, cz = 42, height = -14,
		minLevel = 9, cost = 9000, parcelCosts = { 5000, 8000, 12000 },
	},
}
Config.IslandOrder = { "volcanic", "frozen" }
for _, key in ipairs(Config.IslandOrder) do
	local isle = Config.Islands[key]
	-- côté proche de l'île principale d'abord (|x| petit, z petit), puis vers l'extérieur
	local sx = isle.cx >= 0 and 1 or -1
	local inner = { isle.cx - sx * 10, isle.cx }
	local outer = { isle.cx, isle.cx + sx * 10 }
	local cells = { { inner, isle.cz - 10 }, { outer, isle.cz - 10 }, { inner, isle.cz }, { outer, isle.cz } }
	for i, c in ipairs(cells) do
		local xa, xb = c[1][1], c[1][2]
		table.insert(Config.Zones, {
			id = key .. i,
			name = i == 1 and isle.name or (isle.name .. " · Plot " .. i),
			x0 = math.min(xa, xb), x1 = math.max(xa, xb), z0 = c[2], z1 = c[2] + 10,
			cost = i == 1 and isle.cost or isle.parcelCosts[i - 1],
			minLevel = isle.minLevel,
			island = key,
			y = isle.height,
			requires = i > 1 and (key .. "1") or nil,
		})
	end
end

Config.ZoneById = {}
for _, zone in ipairs(Config.Zones) do
	Config.ZoneById[zone.id] = zone
end

-- Île bonus d'un bâtiment (d'après la case de son coin), ou nil s'il est sur l'île principale
function Config.BuildingIsland(b)
	if type(b) ~= "table" or type(b.x) ~= "number" or type(b.z) ~= "number" then
		return nil
	end
	for _, zone in ipairs(Config.Zones) do
		if zone.island and b.x >= zone.x0 and b.x < zone.x1 and b.z >= zone.z0 and b.z < zone.z1 then
			return Config.Islands[zone.island], zone.island
		end
	end
	return nil
end

-- Multiplicateur d'or d'un habitat : bonus de l'île s'il est de l'élément de l'île
function Config.IslandGoldMult(b)
	local isle = Config.BuildingIsland(b)
	if isle and b.kind == "habitat" and b.element == isle.element then
		return 1 + isle.bonus
	end
	return 1
end

-- Croissance (valeur nutritive 🍖 mangée) pour passer du niveau N au niveau N+1 (index = niveau actuel)
Config.FeedCost = { 100, 250, 500, 900, 1500, 2400, 3600, 5200, 7500 }
-- Aliment du palier préféré du stade (bébé : Basic, juvénile : Advanced, adulte : Premium) : croissance × 1,2.
-- Les aliments simples restent donc utiles en fin de partie, pour les bébés.
Config.FavoriteFoodBonus = 1.2

----------------------------------------------------------------------
-- Éléments
----------------------------------------------------------------------
-- minLevel : niveau joueur pour construire l'habitat et acheter les œufs de l'élément.
-- egg : modèle d'œuf 3D (ReplicatedStorage.DragonHavenAssets.Eggs, styles dans EggEffects).
-- strong : éléments contre lesquels il est efficace (table d'efficacité du combat, phase 5).
Config.Elements = {
	Fire = { name = "Fire", emoji = "🔥", color = Color3.fromRGB(235, 85, 40), color2 = Color3.fromRGB(255, 200, 70),
		habitatCost = 100, minLevel = 1, egg = "Ember", strong = { "Nature", "Ice" } },
	Water = { name = "Water", emoji = "💧", color = Color3.fromRGB(45, 130, 240), color2 = Color3.fromRGB(150, 225, 255),
		habitatCost = 150, minLevel = 1, egg = "Aqua", strong = { "Fire", "Earth" } },
	Nature = { name = "Nature", emoji = "🌿", color = Color3.fromRGB(60, 170, 70), color2 = Color3.fromRGB(200, 240, 90),
		habitatCost = 200, minLevel = 1, egg = "Verdant", strong = { "Water", "Earth" } },
	Earth = { name = "Earth", emoji = "⛰️", color = Color3.fromRGB(150, 100, 60), color2 = Color3.fromRGB(215, 180, 120),
		habitatCost = 150, minLevel = 1, egg = "Terra", strong = { "Fire", "Electric" } },
	Electric = { name = "Electric", emoji = "⚡", color = Color3.fromRGB(250, 205, 40), color2 = Color3.fromRGB(70, 70, 160),
		habitatCost = 400, minLevel = 4, egg = "Volt", strong = { "Water", "Wind" } },
	Ice = { name = "Ice", emoji = "❄️", color = Color3.fromRGB(120, 200, 240), color2 = Color3.fromRGB(230, 250, 255),
		habitatCost = 500, minLevel = 5, egg = "Frost", strong = { "Nature", "Wind" } },
	Wind = { name = "Wind", emoji = "🌪️", color = Color3.fromRGB(120, 215, 190), color2 = Color3.fromRGB(240, 255, 250),
		habitatCost = 650, minLevel = 7, egg = "Zephyr", strong = { "Nature", "Electric" } },
	Light = { name = "Light", emoji = "☀️", color = Color3.fromRGB(255, 215, 90), color2 = Color3.fromRGB(255, 250, 225),
		habitatCost = 900, minLevel = 9, egg = "Solstice", strong = { "Shadow", "Arcane" } },
	Shadow = { name = "Shadow", emoji = "🌑", color = Color3.fromRGB(110, 50, 170), color2 = Color3.fromRGB(40, 25, 60),
		habitatCost = 1100, minLevel = 11, egg = "Umbral", strong = { "Light", "Arcane" } },
	Arcane = { name = "Arcane", emoji = "🔮", color = Color3.fromRGB(95, 75, 225), color2 = Color3.fromRGB(110, 240, 255),
		habitatCost = 1500, minLevel = 13, egg = "Astral", strong = { "Light", "Shadow" } },
}
Config.ElementOrder = { "Fire", "Water", "Nature", "Earth", "Electric", "Ice", "Wind", "Light", "Shadow", "Arcane" }

-- Efficacité d'une attaque : ×1.5 si l'attaquant est fort contre la cible, ×0.67 si c'est l'inverse.
Config.StrongMultiplier = 1.5
Config.WeakMultiplier = 0.67
function Config.Effectiveness(attacker, defender)
	local a, d = Config.Elements[attacker], Config.Elements[defender]
	if not a or not d then
		return 1
	end
	if table.find(a.strong, defender) then
		return Config.StrongMultiplier
	elseif table.find(d.strong, attacker) then
		return Config.WeakMultiplier
	end
	return 1
end

-- Œuf mystère (croisement en cours, résultat encore caché)
Config.MysteryEgg = "Astral"

-- Œuf de l'élément principal d'une espèce
function Config.ElementEggKind(species)
	local def = species and Config.Dragons[species]
	local e = def and Config.Elements[def.elements[1]]
	return e and e.egg or Config.MysteryEgg
end

-- Modèle d'œuf d'une espèce : son œuf propre (champ egg, hybrides) sinon celui de son élément principal
function Config.EggKind(species)
	local def = species and Config.Dragons[species]
	if not def then
		return Config.MysteryEgg
	end
	return def.egg or Config.ElementEggKind(species)
end

----------------------------------------------------------------------
-- Raretés
----------------------------------------------------------------------
-- weight : poids dans les tirages de croisement ; statMult : multiplicateur des statistiques de combat.
Config.Rarities = {
	Common = { name = "Common", order = 1, weight = 60, sellBase = 40, statMult = 1, color = Color3.fromRGB(235, 235, 235) },
	Uncommon = { name = "Uncommon", order = 2, weight = 30, sellBase = 80, statMult = 1.1, color = Color3.fromRGB(110, 220, 110) },
	Rare = { name = "Rare", order = 3, weight = 15, sellBase = 150, statMult = 1.25, color = Color3.fromRGB(90, 170, 255) },
	Epic = { name = "Epic", order = 4, weight = 7, sellBase = 350, statMult = 1.45, color = Color3.fromRGB(190, 110, 255) },
	Legendary = { name = "Legendary", order = 5, weight = 3, sellBase = 800, statMult = 1.7, color = Color3.fromRGB(255, 200, 60) },
	Mythic = { name = "Mythic", order = 6, weight = 1, sellBase = 2000, statMult = 2, color = Color3.fromRGB(255, 90, 150) },
}
Config.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

----------------------------------------------------------------------
-- Stades de croissance (ajouter une entrée = un stade de plus)
----------------------------------------------------------------------
-- minLevel : niveau du dragon à partir duquel le stade est atteint ; scale : taille du modèle ;
-- statMult : bonus de statistiques.
Config.Stages = {
	{ id = "Baby", name = "Baby", minLevel = 1, scale = 0.75, statMult = 1 },
	{ id = "Juvenile", name = "Juvenile", minLevel = 4, scale = 0.9, statMult = 1.25 },
	{ id = "Adult", name = "Adult", minLevel = 7, scale = 1.05, statMult = 1.6 },
}

function Config.StageIndex(level)
	local index = 1
	for i, stage in ipairs(Config.Stages) do
		if (level or 1) >= stage.minLevel then
			index = i
		end
	end
	return index
end

function Config.Stage(level)
	return Config.Stages[Config.StageIndex(level)]
end

-- « a Juvenile » / « an Adult »
function Config.WithArticle(word)
	return (word:match("^[AEIOUaeiou]") and "an " or "a ") .. word
end

----------------------------------------------------------------------
-- Espèces
----------------------------------------------------------------------
-- gold = or par minute au niveau 1 ; temps en secondes ; eggCost = vendu en boutique (sinon : croisement).
-- stats = statistiques de base (niveau 1, bébé) avant les multiplicateurs de rareté, niveau et stade.
Config.Dragons = {
	Emberwing = {
		name = "Emberwing", elements = { "Fire" }, rarity = "Common",
		eggCost = 100, hatchTime = 15, breedTime = 20, gold = 4, xp = 10,
		stats = { hp = 90, attack = 24, defense = 12, speed = 14 },
		description = "A slender flyer whose wingtips flicker like candle flames. Its ember-tipped tail glows brighter when it is happy.",
	},
	Aquafin = {
		name = "Aquafin", elements = { "Water" }, rarity = "Common",
		eggCost = 200, hatchTime = 30, breedTime = 30, gold = 5, xp = 15,
		stats = { hp = 110, attack = 18, defense = 16, speed = 13 },
		description = "Swims more than it flies: its broad fins can carry it across a lake in a single glide.",
	},
	Thornback = {
		name = "Thornback", elements = { "Nature" }, rarity = "Common",
		eggCost = 350, hatchTime = 45, breedTime = 45, gold = 6, xp = 20,
		stats = { hp = 120, attack = 17, defense = 20, speed = 9 },
		description = "A stocky dragon with a row of leafy spines along its back. Flowers bloom wherever it naps.",
	},
	Stonehorn = {
		name = "Stonehorn", elements = { "Earth" }, rarity = "Common",
		eggCost = 250, hatchTime = 30, breedTime = 30, gold = 5, xp = 15,
		stats = { hp = 130, attack = 20, defense = 24, speed = 6 },
		description = "Wingless and heavy, it charges with its great front horn. Its scales are as hard as granite.",
	},
	Voltwing = {
		name = "Voltwing", elements = { "Electric" }, rarity = "Uncommon",
		eggCost = 600, hatchTime = 120, breedTime = 120, gold = 8, xp = 40,
		stats = { hp = 85, attack = 27, defense = 11, speed = 19 },
		description = "Its jagged wings crackle with static. The glowing crest on its head lights up before every storm.",
	},
	Frostbite = {
		name = "Frostbite", elements = { "Ice" }, rarity = "Uncommon",
		eggCost = 800, hatchTime = 180, breedTime = 180, gold = 9, xp = 50,
		stats = { hp = 105, attack = 22, defense = 19, speed = 12 },
		description = "Crystals grow on its shoulders as it sleeps. Its breath leaves frost patterns in the air.",
	},
	Skydancer = {
		name = "Skydancer", elements = { "Wind" }, rarity = "Uncommon",
		eggCost = 1000, hatchTime = 240, breedTime = 240, gold = 10, xp = 60,
		stats = { hp = 80, attack = 21, defense = 12, speed = 24 },
		description = "A long, feather-light serpent that rides the breeze. It is almost never seen touching the ground.",
	},
	Solarius = {
		name = "Solarius", elements = { "Light" }, rarity = "Rare",
		eggCost = 1500, hatchTime = 360, breedTime = 360, gold = 13, xp = 90,
		stats = { hp = 105, attack = 25, defense = 18, speed = 15 },
		description = "Golden wings and a soft halo. Gardens grow faster under its warm glow.",
	},
	Nightfang = {
		name = "Nightfang", elements = { "Shadow" }, rarity = "Rare",
		eggCost = 2000, hatchTime = 480, breedTime = 480, gold = 14, xp = 110,
		stats = { hp = 95, attack = 30, defense = 14, speed = 18 },
		description = "Ragged wings, neon eyes and long fangs. It hunts by moonlight and sleeps through the day.",
	},
	Arcanis = {
		name = "Arcanis", elements = { "Arcane" }, rarity = "Epic",
		eggCost = 3000, hatchTime = 600, breedTime = 600, gold = 18, xp = 160,
		stats = { hp = 100, attack = 28, defense = 17, speed = 17 },
		description = "Runes float around its body and tiny crystals orbit its head. Nobody knows where it first came from.",
	},
	-- Hybrides : uniquement par croisement
	Vaporis = {
		name = "Vaporis", elements = { "Fire", "Water" }, rarity = "Rare", egg = "Vaporis",
		hatchTime = 90, breedTime = 90, gold = 9, xp = 40,
		stats = { hp = 100, attack = 22, defense = 15, speed = 14 },
		description = "Born where lava meets the sea. It hides inside its own cloud of steam.",
	},
	Magmor = {
		name = "Magmor", elements = { "Fire", "Earth" }, rarity = "Rare", egg = "Magmor",
		hatchTime = 90, breedTime = 90, gold = 9, xp = 40,
		stats = { hp = 120, attack = 24, defense = 20, speed = 8 },
		description = "Its rocky hide is cracked with glowing magma. Slow, but almost impossible to knock over.",
	},
	Cinderbloom = {
		name = "Cinderbloom", elements = { "Fire", "Nature" }, rarity = "Rare", egg = "Cinderbloom",
		hatchTime = 120, breedTime = 120, gold = 10, xp = 45,
		stats = { hp = 105, attack = 23, defense = 16, speed = 12 },
		description = "Flowers with petals of fire grow on its back. They never burn the plants around it.",
	},
	Mirescale = {
		name = "Mirescale", elements = { "Water", "Earth" }, rarity = "Rare", egg = "Mirescale",
		hatchTime = 120, breedTime = 120, gold = 10, xp = 45,
		stats = { hp = 125, attack = 19, defense = 21, speed = 9 },
		description = "Lives in muddy marshes and loves to roll in the warm clay.",
	},
	Lilyfin = {
		name = "Lilyfin", elements = { "Water", "Nature" }, rarity = "Rare", egg = "Lilyfin",
		hatchTime = 150, breedTime = 150, gold = 11, xp = 50,
		stats = { hp = 115, attack = 18, defense = 18, speed = 13 },
		description = "Floats on calm ponds disguised as a giant water lily.",
	},
	Mossboulder = {
		name = "Mossboulder", elements = { "Earth", "Nature" }, rarity = "Rare", egg = "Mossboulder",
		hatchTime = 150, breedTime = 150, gold = 11, xp = 50,
		stats = { hp = 135, attack = 18, defense = 23, speed = 7 },
		description = "Sleeps so long that moss covers it completely. Hikers often mistake it for a hill.",
	},
	Prismora = {
		name = "Prismora", elements = { "Fire", "Water", "Earth", "Nature" }, rarity = "Legendary", egg = "Prismora",
		hatchTime = 300, breedTime = 300, gold = 20, xp = 200,
		colors = { Color3.fromRGB(175, 140, 255), Color3.fromRGB(255, 225, 110) },
		stats = { hp = 120, attack = 26, defense = 20, speed = 16 },
		description = "Its crystal scales split light into rainbows. Said to appear only to the most patient keepers.",
	},
}
-- Ordre d'affichage (boutique, livre des dragons)
Config.DragonOrder = {
	"Emberwing", "Aquafin", "Thornback", "Stonehorn", "Voltwing", "Frostbite", "Skydancer", "Solarius", "Nightfang", "Arcanis",
	"Vaporis", "Magmor", "Cinderbloom", "Mirescale", "Lilyfin", "Mossboulder", "Prismora",
}

-- Anciens identifiants d'espèces (sauvegardes v2, noms français) -> nouveaux
Config.LegacySpecies = {
	Braise = "Emberwing", Ondine = "Aquafin", Rocaille = "Stonehorn", Fougere = "Thornback",
	Cendrelle = "Cinderbloom", Marecor = "Mirescale", Nenuphyr = "Lilyfin", Mousseroc = "Mossboulder",
}
Config.LegacyElements = { Feu = "Fire", Eau = "Water", Terre = "Earth", Plante = "Nature" }
Config.LegacyRarities = { Commun = "Common", Legendaire = "Legendary" }

-- Niveau joueur pour acheter l'œuf d'une espèce (celui de son premier élément)
function Config.SpeciesMinLevel(species)
	local def = Config.Dragons[species]
	local e = def and Config.Elements[def.elements[1]]
	return e and e.minLevel or 1
end

----------------------------------------------------------------------
-- Aliments : produits par les fermes, mangés par les dragons (modèles 3D : shared/FoodBuilder)
----------------------------------------------------------------------
-- tier : palier de ferme requis ; value : croissance donnée par unité (🍖) ; cost : or au lancement ;
-- time : secondes ; qty : unités récoltées ; xp : XP joueur à la récolte ; icon : emoji des textes.
-- Équilibre : à palier égal, un aliment long rapporte un peu moins par minute, mais plus par pièce d'or.
Config.Foods = {
	{ id = "EmberBerries", name = "Ember Berries", icon = "🍒", tier = 1, value = 10, cost = 50, time = 60, qty = 50, xp = 2,
		color = Color3.fromRGB(235, 60, 45), description = "Warm little berries every hatchling loves." },
	{ id = "SunApples", name = "Sun Apples", icon = "🍎", tier = 1, value = 15, cost = 85, time = 120, qty = 60, xp = 3,
		color = Color3.fromRGB(255, 190, 40), description = "Golden apples that soak up the morning sun." },
	{ id = "SweetRoots", name = "Sweet Roots", icon = "🥕", tier = 1, value = 20, cost = 120, time = 180, qty = 65, xp = 5,
		color = Color3.fromRGB(255, 130, 40), description = "Crunchy roots, sweet as honey." },
	{ id = "SolarMelons", name = "Solar Melons", icon = "🍈", tier = 2, value = 30, cost = 400, time = 300, qty = 150, xp = 10,
		color = Color3.fromRGB(255, 165, 45), description = "Striped melons filled with sunshine." },
	{ id = "MysticNectar", name = "Mystic Nectar", icon = "🍇", tier = 2, value = 40, cost = 650, time = 600, qty = 190, xp = 20,
		color = Color3.fromRGB(175, 80, 240), description = "A glowing fruit brimming with magic nectar." },
	{ id = "DragonRoots", name = "Dragon Roots", icon = "🧅", tier = 2, value = 50, cost = 900, time = 900, qty = 220, xp = 30,
		color = Color3.fromRGB(120, 205, 245), description = "Icy bulbs that make scales grow strong." },
	{ id = "DragonFruits", name = "Dragon Fruits", icon = "🐲", tier = 3, value = 75, cost = 2000, time = 1800, qty = 400, xp = 60,
		color = Color3.fromRGB(240, 60, 130), description = "Spiky royal fruits, a feast for adult dragons." },
	{ id = "AstralFruits", name = "Astral Fruits", icon = "🌟", tier = 3, value = 100, cost = 3500, time = 3600, qty = 560, xp = 120,
		color = Color3.fromRGB(125, 85, 235), description = "Star-shaped fruits fallen from the night sky." },
	{ id = "AncientTruffles", name = "Ancient Truffles", icon = "🍄", tier = 3, value = 125, cost = 5000, time = 7200, qty = 880, xp = 220,
		color = Color3.fromRGB(230, 170, 50), description = "Golden mushrooms older than the islands." },
}
Config.FoodById = {}
for i, food in ipairs(Config.Foods) do
	food.order = i
	Config.FoodById[food.id] = food
end

-- Niveau joueur requis pour cultiver un aliment (celui de son palier de ferme)
function Config.FoodMinLevel(food)
	return Config.FarmTiers[food.tier].minLevel
end

function Config.FoodCount(data, foodId)
	return data.inventory and data.inventory[foodId] or 0
end

-- Valeur nutritive de tout l'inventaire (compteur 🍖 de l'écran)
function Config.InventoryValue(data)
	local total = 0
	for _, food in ipairs(Config.Foods) do
		total += Config.FoodCount(data, food.id) * food.value
	end
	return total
end

-- Aliments pris pour payer une valeur nutritive (croisement) : les moins nourrissants d'abord.
-- Renvoie { [id] = quantité }, ou nil si l'inventaire ne suffit pas.
function Config.PlanFood(data, value)
	local plan, left = {}, value
	for _, food in ipairs(Config.Foods) do
		if left <= 0 then
			break
		end
		local n = math.min(Config.FoodCount(data, food.id), math.ceil(left / food.value))
		if n > 0 then
			plan[food.id] = n
			left -= n * food.value
		end
	end
	return left <= 0 and plan or nil
end

function Config.IsFavoriteFood(food, dragonLevel)
	return food.tier == Config.StageIndex(dragonLevel)
end

-- Croissance donnée par une unité à un dragon de ce niveau
function Config.FoodGrowth(food, dragonLevel)
	return Config.IsFavoriteFood(food, dragonLevel) and math.floor(food.value * Config.FavoriteFoodBonus + 0.5) or food.value
end

-- Effet de count unités sur un dragon : niveau, croissance, unités vraiment mangées (il s'arrête de
-- manger au niveau maximum). untilLevel (facultatif) : s'arrête dès que ce niveau est atteint.
function Config.FeedResult(level, growth, food, count, untilLevel)
	local used = 0
	local stop = math.min(untilLevel or Config.MaxLevel, Config.MaxLevel)
	while used < count and level < stop do
		used += 1
		growth += Config.FoodGrowth(food, level)
		while level < Config.MaxLevel and growth >= Config.FeedCost[level] do
			growth -= Config.FeedCost[level]
			level += 1
		end
	end
	if level >= Config.MaxLevel then
		growth = 0
	end
	return level, growth, used
end

function Config.DragonColors(species)
	local d = species and Config.Dragons[species]
	if not d then
		return Color3.fromRGB(235, 230, 245), Color3.fromRGB(170, 110, 230)
	end
	if d.colors then
		return d.colors[1], d.colors[2]
	end
	local e1 = Config.Elements[d.elements[1]]
	if #d.elements == 1 then
		return e1.color, e1.color2
	end
	return e1.color, Config.Elements[d.elements[2]].color
end

function Config.ElementEmojis(species)
	local out = {}
	for _, e in ipairs(Config.Dragons[species].elements) do
		table.insert(out, Config.Elements[e].emoji)
	end
	return table.concat(out)
end

function Config.ElementNames(species)
	local out = {}
	for _, e in ipairs(Config.Dragons[species].elements) do
		table.insert(out, Config.Elements[e].emoji .. " " .. Config.Elements[e].name)
	end
	return table.concat(out, " / ")
end

function Config.CanLiveIn(species, element)
	return table.find(Config.Dragons[species].elements, element) ~= nil
end

function Config.GoldPerMinute(species, level)
	return Config.Dragons[species].gold * (1 + 0.5 * (level - 1))
end

Config.BreedSellValue = 20 -- œuf ou dragon né d'un croisement (source = "breeding")
function Config.SellValue(dragon)
	if dragon.source == "breeding" then
		return Config.BreedSellValue
	end
	return Config.Rarities[Config.Dragons[dragon.species].rarity].sellBase + 20 * (dragon.level - 1)
end

-- Œufs vendus depuis la couveuse (quand il n'y a plus de place pour le dragon) : la moitié du prix
-- d'achat de base. Œuf sans prix en boutique (hybride) : prix de base = 2 × la vente d'un dragon
-- de cette rareté au niveau 1, pour que vendre l'œuf rapporte autant que relâcher le dragon.
Config.EggSellRefund = 0.5
function Config.EggBasePrice(species)
	local def = Config.Dragons[species]
	return def.eggCost or 2 * Config.Rarities[def.rarity].sellBase
end
function Config.EggSellValue(species, source)
	if source == "breeding" then
		return Config.BreedSellValue
	end
	return math.floor(Config.EggBasePrice(species) * Config.EggSellRefund)
end

-- Statistiques de combat d'un dragon : base de l'espèce × rareté × stade × (+8 % par niveau)
function Config.DragonStats(species, level)
	local def = Config.Dragons[species]
	local mult = Config.Rarities[def.rarity].statMult * Config.Stage(level).statMult * (1 + 0.08 * ((level or 1) - 1))
	local out = {}
	for k, v in pairs(def.stats) do
		out[k] = math.floor(v * mult + 0.5)
	end
	return out
end

-- Nom affiché d'un dragon : surnom filtré s'il en a un, sinon le nom de l'espèce
function Config.DragonDisplayName(dragon)
	if type(dragon.nickname) == "string" and dragon.nickname ~= "" then
		return dragon.nickname
	end
	return Config.Dragons[dragon.species].name
end

-- Caractéristiques d'un habitat selon son niveau : { capacity, goldCap }
function Config.HabitatStats(b)
	return Config.HabitatLevels[math.clamp(b.level or 1, 1, #Config.HabitatLevels)]
end

function Config.MaxBuildingLevel(kind)
	return kind == "habitat" and #Config.HabitatLevels or #Config.FarmTiers
end

-- Prix de construction d'un bâtiment. data (facultatif) : un joueur sans ferme construit la première
-- gratuitement ; elle est marquée free et ne rapporte alors rien à la revente.
function Config.BuildCost(kind, element, data)
	if kind == "habitat" then
		local e = Config.Elements[element]
		return e and e.habitatCost
	elseif kind == "farm" then
		if data and #Config.SortedBuildingIds(data, "farm") == 0 then
			return 0
		end
		return Config.FarmCost
	end
	return nil
end

-- Prix et niveau joueur requis pour passer un bâtiment au niveau suivant (nil si niveau max)
function Config.UpgradeInfo(b)
	local nextLevel = (b.level or 1) + 1
	if b.kind == "habitat" then
		local row = Config.HabitatLevels[nextLevel]
		if row then
			return Config.Elements[b.element].habitatCost * row.costMult, row.minLevel
		end
	elseif b.kind == "farm" then
		local row = Config.FarmTiers[nextLevel]
		if row then
			return row.cost, row.minLevel
		end
	end
	return nil
end

-- Or total dépensé dans un bâtiment (construction + améliorations)
function Config.BuildingInvested(b)
	local total = b.free and 0 or Config.BuildCost(b.kind, b.element) or 0
	for lvl = 2, b.level or 1 do
		local cost = Config.UpgradeInfo({ kind = b.kind, element = b.element, level = lvl - 1 })
		total += cost or 0
	end
	return total
end

function Config.BuildingSellValue(b)
	return math.floor(Config.BuildingInvested(b) * Config.SellRefund)
end

-- Améliorations présentes sur l'île : somme des (niveau - 1) de tous les bâtiments
function Config.UpgradeCount(data)
	local total = 0
	for _, b in pairs(data.buildings) do
		total += (b.level or 1) - 1
	end
	return total
end

-- Palier d'une ferme : { name, slots, … }
function Config.FarmTier(b)
	return Config.FarmTiers[math.clamp(b.level or 1, 1, #Config.FarmTiers)]
end

-- Productions d'une ferme à l'heure now : nombre prêtes, nombre en tout
function Config.FarmStatus(b, now)
	local ready, total = 0, 0
	for _, job in pairs(b.jobs or {}) do
		total += 1
		if job.readyAt <= now then
			ready += 1
		end
	end
	return ready, total
end

function Config.BuildingTitle(b)
	if b.kind == "habitat" then
		local e = Config.Elements[b.element]
		return e.emoji .. " " .. e.name .. " Habitat"
	end
	return "🌾 " .. Config.FarmTier(b).name
end

-- Liste triée des ids de bâtiments, filtrée par type si besoin
function Config.SortedBuildingIds(data, kind)
	local list = {}
	for id, b in pairs(data.buildings) do
		if not kind or b.kind == kind then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		return tonumber(a) < tonumber(b)
	end)
	return list
end

function Config.ZoneUnlocked(data, zone)
	return zone.cost == 0 or (data.expansions ~= nil and data.expansions[zone.id] == true)
end

-- Dragons occupés au sanctuaire (croisement en cours, ou œuf pas encore récolté) : { [id] = true }
function Config.BreedingParents(data)
	local br, busy = data.breeding, {}
	if br and br.idA then
		busy[br.idA] = true
	end
	if br and br.idB then
		busy[br.idB] = true
	end
	return busy
end

-- Liste triée des ids de dragons vivant dans un habitat
function Config.HabitatDragons(data, slotKey)
	local list = {}
	for id, dragon in pairs(data.dragons) do
		if slotKey ~= nil and dragon.habitat == slotKey then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		return tonumber(a) < tonumber(b)
	end)
	return list
end

-- Or produit par seconde par un habitat
function Config.HabitatRate(data, slotKey)
	local rate = 0
	for _, dragon in pairs(data.dragons) do
		if dragon.habitat == slotKey then
			rate += Config.GoldPerMinute(dragon.species, dragon.level) / 60
		end
	end
	return rate * Config.IslandGoldMult(data.buildings[slotKey])
end

-- Or actuellement stocké dans un habitat (non arrondi)
function Config.HabitatGold(data, slotKey, now)
	local b = data.buildings[slotKey]
	if not b or b.kind ~= "habitat" then
		return 0
	end
	local elapsed = math.max(0, now - (b.since or now))
	return math.min(Config.HabitatStats(b).goldCap, (b.stored or 0) + Config.HabitatRate(data, slotKey) * elapsed)
end

-- Renvoie niveau, xp dans le niveau, xp nécessaire pour le suivant
function Config.LevelFromXp(xp)
	local level, need = 1, 50
	while xp >= need and level < 99 do
		xp -= need
		level += 1
		need = math.floor(need * (level <= 15 and 1.35 or 1.3))
	end
	return level, xp, need
end

-- Croisement : poids d'un dragon dont les éléments sont dans le même ordre que ceux des parents
-- (éléments du 1er parent choisi, puis ceux du 2e). Ex. futurs dragons Feu+Eau et Eau+Feu de même
-- rareté : Emberwing puis Aquafin donne 80 % Feu+Eau, 20 % Eau+Feu.
Config.BreedOrderBonus = 4

-- Résultats possibles d'un croisement (speciesA = 1er parent choisi).
-- 1. Les dragons qui ont exactement les éléments réunis des parents (ex. Feu + Eau → Vaporis) sont
--    les seuls résultats possibles : 100 % s'il n'y en a qu'un. S'il y en a plusieurs, tirage
--    pondéré par rareté, et ×BreedOrderBonus pour celui dont l'ordre des éléments suit les parents.
-- 2. Sinon : tous les dragons dont les éléments sont inclus dans ceux des parents, pondérés par rareté.
-- 3. Exception, la recette de Prismora : PrismoraChance, sinon l'espèce d'un parent qui n'est pas Prismora.
--    La 2e valeur renvoyée vaut alors true (garantie côté serveur).
function Config.BreedOdds(speciesA, speciesB)
	local union, order = {}, {}
	for _, s in ipairs({ speciesA, speciesB }) do
		for _, e in ipairs(Config.Dragons[s].elements) do
			if not union[e] then
				union[e] = true
				table.insert(order, e)
			end
		end
	end

	local exactList, subsetList = {}, {}
	for _, species in ipairs(Config.DragonOrder) do
		local elements = Config.Dragons[species].elements
		local subset, sameOrder = true, #elements == #order
		for i, e in ipairs(elements) do
			subset = subset and union[e] == true
			sameOrder = sameOrder and order[i] == e
		end
		if subset then
			local w = Config.Rarities[Config.Dragons[species].rarity].weight
			table.insert(subsetList, { species = species, weight = w })
			if #elements == #order then -- mêmes éléments, ordre quelconque
				table.insert(exactList, { species = species, weight = w * (sameOrder and Config.BreedOrderBonus or 1) })
			end
		end
	end

	if #exactList == 1 and exactList[1].species == "Prismora" then
		local others = {}
		for _, s in ipairs({ speciesA, speciesB }) do
			if s ~= "Prismora" then
				table.insert(others, s)
			end
		end
		if #others > 0 then
			local odds = { { species = "Prismora", chance = Config.PrismoraChance } }
			for _, s in ipairs(others) do
				table.insert(odds, { species = s, chance = (1 - Config.PrismoraChance) / #others })
			end
			return odds, true
		end
	end

	local list = #exactList > 0 and exactList or subsetList
	local total = 0
	for _, item in ipairs(list) do
		total += item.weight
	end
	for _, item in ipairs(list) do
		item.chance = item.weight / total
	end
	return list
end

-- Durée fixe d'un croisement qui peut donner Prismora (la plus longue possible) : le minuteur ne dévoile
-- pas le résultat. nil pour les autres : la durée est celle de l'espèce obtenue.
function Config.BreedFixedTime(odds)
	local prismora, longest = false, 0
	for _, o in ipairs(odds) do
		prismora = prismora or o.species == "Prismora"
		longest = math.max(longest, Config.Dragons[o.species].breedTime)
	end
	return prismora and longest or nil
end

function Config.FormatTime(sec)
	sec = math.max(0, math.ceil(sec))
	if sec >= 3600 then
		return string.format("%dh%02d", sec // 3600, (sec % 3600) // 60)
	elseif sec >= 60 then
		return string.format("%d:%02d", sec // 60, sec % 60)
	end
	return sec .. "s"
end

-- Nombre d'espèces découvertes dans le livre des dragons
function Config.BookProgress(data)
	local found = 0
	for _, species in ipairs(Config.DragonOrder) do
		if data.book and data.book[species] then
			found += 1
		end
	end
	return found, #Config.DragonOrder
end

----------------------------------------------------------------------
-- Combat (phase 5) : contre l'ordinateur, équipes de 3, tour par tour (moteur : shared/Battle)
----------------------------------------------------------------------

Config.TeamSize = 3
Config.BattleMaxTurns = 30 -- au-delà, le combat est perdu (évite les combats sans fin)
Config.StrikePower = 40 -- attaque de base, sans élément, toujours disponible
Config.SkillPower = 65 -- capacité d'élément (une par élément du dragon)
Config.SkillCooldown = 2 -- tours d'attente après une capacité
Config.BattleRepeatReward = 0.15 -- part de la récompense quand le combat est déjà gagné
Config.BattleRepeatCooldown = 1800 -- s entre deux récompenses d'un même combat déjà gagné
-- Durée (s) des animations d'un tour. L'arène les joue ; le serveur refuse un coup envoyé plus tôt
-- qu'elles ne le permettent (Battle.PlayTime), ce qui limite aussi le nombre de victoires à l'heure.
Config.BattleTimings = {
	strike = 0.22, -- élan d'une attaque de base
	skill = 0.35, -- projectile d'une capacité
	hit = 0.6, -- coup reçu
	faint = 1.2, -- K.O. : chute, dragon au sol, disparition
	enter = 0.65, -- arrivée du dragon suivant
	close = 0.32, -- fermeture de l'arène, après la fin du combat
}
Config.BattlePaceTolerance = 0.1 -- s d'avance acceptée par le serveur

-- Nom de la capacité de chaque élément
Config.ElementSkills = {
	Fire = "Flame Burst",
	Water = "Tidal Splash",
	Nature = "Thorn Lash",
	Earth = "Rock Slam",
	Electric = "Thunder Jolt",
	Ice = "Frost Breath",
	Wind = "Gale Slash",
	Light = "Radiant Beam",
	Shadow = "Shadow Bite",
	Arcane = "Arcane Surge",
}

-- Campagne : chaque combat se débloque en gagnant le précédent. enemies = { espèce, niveau }.
-- Récompense : or et XP joueur, entières à la première victoire, puis BattleRepeatReward au plus
-- toutes les BattleRepeatCooldown secondes.
Config.Campaign = {
	{ name = "Wild Hatchling", enemies = { { "Emberwing", 1 } } },
	{ name = "Pond Ambush", enemies = { { "Aquafin", 1 }, { "Thornback", 1 } } },
	{ name = "Rocky Path", enemies = { { "Stonehorn", 2 }, { "Emberwing", 2 } } },
	{ name = "Grove Keeper", enemies = { { "Thornback", 3 }, { "Aquafin", 2 }, { "Stonehorn", 2 } } },
	{ name = "Storm Cub", enemies = { { "Voltwing", 3 }, { "Emberwing", 3 }, { "Aquafin", 3 } } },
	{ name = "Frozen Ridge", enemies = { { "Frostbite", 4 }, { "Stonehorn", 3 }, { "Thornback", 4 } } },
	{ name = "Gale Pass", enemies = { { "Skydancer", 4 }, { "Voltwing", 4 }, { "Frostbite", 4 } } },
	{ name = "Steam Vents", enemies = { { "Vaporis", 5 }, { "Emberwing", 5 }, { "Aquafin", 5 } } },
	{ name = "Molten Hollow", enemies = { { "Magmor", 5 }, { "Stonehorn", 5 }, { "Frostbite", 5 } } },
	{ name = "Guardian of Dawn", boss = true, enemies = { { "Skydancer", 5 }, { "Voltwing", 6 }, { "Solarius", 6 } } },
	{ name = "Ember Meadow", enemies = { { "Thornback", 6 }, { "Emberwing", 6 }, { "Cinderbloom", 6 } } },
	{ name = "Murky Marsh", enemies = { { "Aquafin", 7 }, { "Lilyfin", 6 }, { "Mirescale", 6 } } },
	{ name = "Night Watch", enemies = { { "Skydancer", 6 }, { "Frostbite", 7 }, { "Nightfang", 7 } } },
	{ name = "Mossy Fort", enemies = { { "Stonehorn", 7 }, { "Thornback", 7 }, { "Mossboulder", 7 } } },
	{ name = "Twilight Pair", enemies = { { "Voltwing", 7 }, { "Solarius", 7 }, { "Nightfang", 7 } } },
	{ name = "Lotus Lake", enemies = { { "Mirescale", 8 }, { "Vaporis", 8 }, { "Lilyfin", 8 } } },
	{ name = "Arcane Spire", enemies = { { "Skydancer", 8 }, { "Nightfang", 8 }, { "Arcanis", 8 } } },
	{ name = "Volcano Heart", enemies = { { "Vaporis", 9 }, { "Cinderbloom", 9 }, { "Magmor", 9 } } },
	{ name = "Elder Grove", enemies = { { "Lilyfin", 9 }, { "Mossboulder", 9 }, { "Arcanis", 6 } } },
	{ name = "Prism Guardian", boss = true, enemies = { { "Solarius", 10 }, { "Nightfang", 10 }, { "Prismora", 6 } } },
}
Config.CampaignById = {}
for i, stage in ipairs(Config.Campaign) do
	stage.id = tostring(i)
	stage.index = i
	local bonus = stage.boss and 1.5 or 1
	stage.gold = math.floor((50 + 40 * i) * bonus)
	stage.xp = math.floor((20 + 15 * i) * bonus)
	Config.CampaignById[stage.id] = stage
end

-- Un combat est ouvert si c'est le premier ou si le précédent a été gagné
function Config.StageUnlocked(data, stage)
	return stage.index == 1 or (data.campaign ~= nil and data.campaign[tostring(stage.index - 1)] ~= nil)
end

-- Équipe de combat : celle choisie (dragons existants, sans doublon, TeamSize au plus) ; si elle est
-- vide, les plus forts (niveau, puis rareté). Même calcul côté serveur et côté client.
function Config.BattleTeam(data)
	local ids, seen = {}, {}
	for _, id in ipairs(data.team or {}) do
		if data.dragons[id] and not seen[id] and #ids < Config.TeamSizeFor(data) then
			seen[id] = true
			table.insert(ids, id)
		end
	end
	if #ids > 0 then
		return ids, false
	end
	local all = {}
	for id in pairs(data.dragons) do
		table.insert(all, id)
	end
	table.sort(all, function(a, b)
		local da, db = data.dragons[a], data.dragons[b]
		if da.level ~= db.level then
			return da.level > db.level
		end
		local ra = Config.Rarities[Config.Dragons[da.species].rarity].order
		local rb = Config.Rarities[Config.Dragons[db.species].rarity].order
		if ra ~= rb then
			return ra > rb
		end
		return tonumber(a) < tonumber(b)
	end)
	for i = 1, math.min(Config.TeamSizeFor(data), #all) do
		ids[i] = all[i]
	end
	return ids, true
end

----------------------------------------------------------------------
-- Phase 6 : gemmes 💎, quêtes du jour, succès, récompenses de niveau
----------------------------------------------------------------------

Config.LevelUpGems = 10 -- 💎 par niveau gagné
Config.SkipSecondsPerGem = 30 -- finir un minuteur coûte 1 💎 par tranche de 30 s restantes

-- Prix en gemmes pour finir tout de suite un minuteur (œuf, croisement, culture)
function Config.SkipCost(seconds)
	return math.max(1, math.ceil(seconds / Config.SkipSecondsPerGem))
end

-- Améliorations en gemmes : niveau de la couveuse (1 nid par niveau, 1 → 5), équipe de combat 3 → 4 dragons.
-- slots.eggs = niveaux de couveuse achetés (niveau = 1 + slots.eggs).
Config.SlotUpgrades = {
	eggs = { name = "Hatchery Nest", icon = "🥚", costs = { 15, 40, 100, 250 } },
	team = { name = "Team Slot", icon = "⚔️", costs = { 300 } },
}
Config.HatcheryMaxLevel = Config.HatcheryCapacity + #Config.SlotUpgrades.eggs.costs
function Config.HatcheryLevelFor(data)
	return Config.HatcheryCapacity + (data.slots and data.slots.eggs or 0)
end
Config.HatcheryCapacityFor = Config.HatcheryLevelFor -- un nid par niveau
function Config.TeamSizeFor(data)
	return Config.TeamSize + (data.slots and data.slots.team or 0)
end

-- Dragon mis en avant sur la fiche du joueur : le favori choisi, sinon le plus fort.
-- Renvoie son identifiant (nil sans dragon) et true s'il a été choisi.
function Config.FavoriteDragon(data)
	if data.favorite and data.dragons[data.favorite] then
		return data.favorite, true
	end
	return Config.BattleTeam({ dragons = data.dragons })[1], false
end

-- Œuf exclusif en gemmes : une espèce hybride au hasard (sinon obtenue seulement par croisement)
Config.GemEgg = {
	name = "Mystic Egg",
	cost = 120,
	odds = {
		{ species = "Vaporis", chance = 0.16 },
		{ species = "Magmor", chance = 0.16 },
		{ species = "Cinderbloom", chance = 0.16 },
		{ species = "Mirescale", chance = 0.16 },
		{ species = "Lilyfin", chance = 0.16 },
		{ species = "Mossboulder", chance = 0.15 },
		{ species = "Prismora", chance = 0.05 },
	},
}

-- Échanges : or ou nourriture contre gemmes, montant selon le niveau du joueur
Config.GemPacks = {
	{ id = "gold_s", name = "Pouch of Gold", icon = "💰", gems = 10, gold = 150 },
	{ id = "gold_l", name = "Chest of Gold", icon = "💰", gems = 50, gold = 900 },
	{ id = "food_s", name = "Basket of Ember Berries", icon = "🍒", gems = 10, food = 60, foodId = "EmberBerries" },
	{ id = "food_l", name = "Crate of Ember Berries", icon = "🍒", gems = 50, food = 360, foodId = "EmberBerries" },
}
Config.GemPackById = {}
for _, pack in ipairs(Config.GemPacks) do
	Config.GemPackById[pack.id] = pack
end
-- Contenu d'un pack pour un joueur de ce niveau
function Config.PackAmount(pack, level)
	return (pack.gold or pack.food) * level
end

-- Compteurs du joueur (data.stats), qui font avancer quêtes et succès
Config.StatNames = { "fed", "goldCollected", "harvests", "planted", "hatched", "eggsBought", "breeds", "battlesWon" }

-- Quêtes du jour : 3 tirées au hasard chaque jour (minuit UTC). target : nombre fixe ou fonction (niveau, data).
-- can(data) : le joueur peut la faire (absent = toujours). excludes : jamais tirée le même jour.

-- Au moins n places libres dans les habitats
local function freePlaces(data, n)
	local free = 0
	for id, b in pairs(data.buildings) do
		if b.kind == "habitat" then
			free += math.max(0, Config.HabitatStats(b).capacity - #Config.HabitatDragons(data, id))
		end
	end
	return free >= n
end

local function dragonsFrom(data, level)
	local n = 0
	for _, dragon in pairs(data.dragons) do
		if dragon.level >= level then
			n += 1
		end
	end
	return n
end

-- Or produit en 30 minutes, entre 100 et 300 + 100 × niveau
local function goldTarget(level, data)
	local rate = 0
	for id, b in pairs(data.buildings) do
		if b.kind == "habitat" then
			rate += Config.HabitatRate(data, id)
		end
	end
	return math.clamp(math.floor(rate * 1800 + 1e-6), 100, 300 + 100 * level)
end

local function canHatch(data)
	return freePlaces(data, 2)
end

Config.DailyQuestCount = 3
Config.DailyBonusGems = 20 -- les 3 quêtes du jour réclamées
Config.QuestPool = {
	{ id = "feed", stat = "fed", icon = "🍖", text = "Level up dragons %d times", target = 5, gems = 10,
		can = function(data)
			local left = 0
			for _, dragon in pairs(data.dragons) do
				left += Config.MaxLevel - dragon.level
			end
			return left >= 5
		end },
	{ id = "collect", stat = "goldCollected", icon = "💰", text = "Collect %d gold from habitats",
		target = goldTarget, gems = 10 },
	{ id = "harvest", stat = "harvests", icon = "🌾", text = "Harvest %d foods", target = 3, gems = 10, excludes = "plant" },
	{ id = "plant", stat = "planted", icon = "🌱", text = "Grow %d foods", target = 3, gems = 10, excludes = "harvest" },
	{ id = "hatch", stat = "hatched", icon = "🐣", text = "Hatch %d eggs", target = 2, gems = 15, can = canHatch, excludes = "buyEgg" },
	{ id = "buyEgg", stat = "eggsBought", icon = "🥚", text = "Buy %d eggs", target = 2, gems = 10, can = canHatch, excludes = "hatch" },
	{ id = "breed", stat = "breeds", icon = "💞", text = "Start %d breeding", target = 1, gems = 15,
		can = function(data) return dragonsFrom(data, Config.BreedMinLevel) >= 2 end },
	{ id = "battle", stat = "battlesWon", icon = "⚔️", text = "Win %d battles", target = 2, gems = 15,
		can = function(data)
			return (data.campaign ~= nil and data.campaign["1"] ~= nil) or dragonsFrom(data, 3) >= 1
		end },
}
Config.QuestById = {}
for _, q in ipairs(Config.QuestPool) do
	Config.QuestById[q.id] = q
end

function Config.Today(t)
	return math.floor(t / 86400)
end

-- Quête du jour { id, base, target, claimed } : progression = compteur actuel - compteur au tirage
function Config.QuestProgress(data, quest)
	local def = Config.QuestById[quest.id]
	local value = def and data.stats and data.stats[def.stat] or 0
	return math.clamp(value - (quest.base or 0), 0, quest.target)
end

function Config.QuestText(quest)
	local def = Config.QuestById[quest.id]
	return def and string.format(def.text, quest.target) or "?"
end

-- Récompense en or d'une quête (en plus des gemmes)
function Config.QuestGold(level)
	return 50 * level
end

-- Succès : paliers permanents. value(data) donne la valeur actuelle ; gems[i] = récompense du palier i.
local function count(t)
	local n = 0
	for _ in pairs(t or {}) do
		n += 1
	end
	return n
end
Config.Achievements = {
	{ id = "keeper", name = "Dragon Keeper", icon = "🐉", text = "Own %d dragons", tiers = { 5, 10, 25, 50 },
		value = function(data) return count(data.dragons) end },
	{ id = "collector", name = "Collector", icon = "📖", text = "Discover %d species", tiers = { 5, 10, 15, 17 },
		value = function(data) return count(data.book) end },
	{ id = "level", name = "Rising Star", icon = "⭐", text = "Reach level %d", tiers = { 5, 10, 20, 30 },
		value = function(data) return (Config.LevelFromXp(data.xp)) end },
	{ id = "hatcher", name = "Hatcher", icon = "🐣", text = "Hatch %d eggs", tiers = { 5, 25, 100 }, stat = "hatched" },
	{ id = "caretaker", name = "Caretaker", icon = "🍖", text = "Level up dragons %d times", tiers = { 25, 100, 500 }, stat = "fed" },
	{ id = "matchmaker", name = "Matchmaker", icon = "💞", text = "Breed %d times", tiers = { 1, 10, 50 }, stat = "breeds" },
	{ id = "farmer", name = "Farmer", icon = "🌾", text = "Harvest %d foods", tiers = { 10, 50, 250 }, stat = "harvests" },
	{ id = "hoarder", name = "Treasure Hoarder", icon = "💰", text = "Collect %s gold", tiers = { 10000, 100000, 1000000 },
		stat = "goldCollected" },
	{ id = "champion", name = "Champion", icon = "⚔️", text = "Win %d battles", tiers = { 5, 25, 100 }, stat = "battlesWon" },
	{ id = "conqueror", name = "Conqueror", icon = "👑", text = "Clear %d campaign battles", tiers = { 5, 10, 20 },
		value = function(data) return count(data.campaign) end },
}
Config.AchievementGems = { 15, 30, 60, 100 } -- par palier
Config.AchievementById = {}
for _, a in ipairs(Config.Achievements) do
	Config.AchievementById[a.id] = a
end

function Config.AchievementValue(data, ach)
	if ach.value then
		return ach.value(data)
	end
	return data.stats and data.stats[ach.stat] or 0
end

-- Nombre de paliers atteints d'un succès (récompense réclamée ou non)
function Config.AchievementTier(data, ach)
	local value, tier = Config.AchievementValue(data, ach), 0
	for i, target in ipairs(ach.tiers) do
		if value >= target then
			tier = i
		end
	end
	return tier
end

-- Palier suivant d'un succès : index, objectif (nil si tous réclamés)
function Config.AchievementNext(data, ach)
	local claimed = data.achievements and data.achievements[ach.id] or 0
	local tier = claimed + 1
	return tier, ach.tiers[tier]
end

-- Nombre de récompenses à réclamer (quêtes finies, bonus du jour, paliers de succès atteints)
function Config.ClaimableCount(data, t)
	local n = 0
	local quests = data.quests
	if quests and quests.day == Config.Today(t) then
		local all = #quests.list > 0
		for _, q in ipairs(quests.list) do
			if not q.claimed and Config.QuestProgress(data, q) >= q.target then
				n += 1
			end
			all = all and q.claimed
		end
		if all and not quests.bonus then
			n += 1
		end
	end
	for _, ach in ipairs(Config.Achievements) do
		local _, goal = Config.AchievementNext(data, ach)
		if goal and Config.AchievementValue(data, ach) >= goal then
			n += 1
		end
	end
	return n
end

-- Ce qui se débloque en atteignant ce niveau (pour le message de passage de niveau)
function Config.UnlocksAt(level)
	local out = {}
	for _, element in ipairs(Config.ElementOrder) do
		local e = Config.Elements[element]
		if e.minLevel == level then
			table.insert(out, e.emoji .. " " .. e.name .. " eggs & habitat")
		end
	end
	for tier, row in ipairs(Config.FarmTiers) do
		if tier > 1 and row.minLevel == level then
			table.insert(out, "🌾 " .. row.name .. " upgrade")
		end
	end
	for _, zone in ipairs(Config.Zones) do
		if zone.minLevel == level then
			table.insert(out, "🏝️ " .. zone.name)
		end
	end
	return out
end

----------------------------------------------------------------------
-- Classements mondiaux
----------------------------------------------------------------------

-- Trois classements, chacun dans son OrderedDataStore (clé User_<UserId>, un seul entier par joueur).
-- Cet entier contient le score et le départage : voir server/LeaderboardScores.luau. Un score enregistré ne
-- baissera jamais : rendre LevelFromXp plus dure ou retirer une espèce demandera de nouveaux magasins « _v2 ».
Config.Leaderboards = {
	{ id = "level", name = "Player Level", store = "DragonHaven_PlayerLevel_v1" },
	{ id = "collection", name = "Dragon Collection", store = "DragonHaven_DragonCollection_v1" },
	{ id = "victories", name = "Battle Victories", store = "DragonHaven_BattleVictories_v1" },
}
Config.LeaderboardById = {}
for _, board in ipairs(Config.Leaderboards) do
	Config.LeaderboardById[board.id] = board
end
Config.LeaderboardSize = 100 -- places affichées
Config.LeaderboardPageSize = 20 -- lignes par page

----------------------------------------------------------------------
-- Sauvegarde d'un nouveau joueur
----------------------------------------------------------------------

-- x, z = case du coin du bâtiment ; rot = quart de tour (0 à 3)
-- Ferme : jobs["<emplacement>"] = { food, qty, startedAt, readyAt } (heures serveur, quantité fixée au départ)
-- Dragon : species, level, growth (croissance vers le niveau suivant, absent = 0), habitat, nickname (filtré, facultatif), source (comment il a été obtenu),
-- born (heure serveur d'éclosion). Le stade et les stats se déduisent du niveau (Config.Stage, DragonStats).
-- book[species] = { at = heure de découverte, via = source, count = nombre éclos }
function Config.NewData()
	return {
		version = Config.DataVersion,
		gold = Config.StartGold,
		inventory = table.clone(Config.StartFood), -- aliments : [id de Config.Foods] = quantité
		xp = 0,
		nextId = 2,
		nextBuildingId = 3,
		nextEggId = 1, -- identifiant du prochain œuf de la couveuse
		maxBuildings = 2, -- record du nombre de bâtiments (l'XP de construction n'est donnée qu'au-delà)
		maxUpgrades = 0, -- record de Config.UpgradeCount (l'XP d'amélioration n'est donnée qu'au-delà)
		buildings = {
			["1"] = { kind = "habitat", element = "Fire", x = -7, z = -1, rot = 0, level = 1, stored = 0, since = 0 },
			["2"] = { kind = "farm", x = 2, z = -1, rot = 0, level = 1, free = true, jobs = {} },
		},
		dragons = {
			["1"] = { species = "Emberwing", level = 1, habitat = "1", source = "starter", born = 0 },
		},
		eggs = {},
		breedHistory = {}, -- derniers croisements récoltés : { a, b, result, at, new }
		team = {}, -- équipe de combat : jusqu'à 3 identifiants de dragons, dans l'ordre d'entrée
		campaign = {}, -- combats gagnés : [id du combat] = heure de la dernière récompense
		expansions = {},
		book = {
			Emberwing = { at = 0, via = "starter", count = 1 },
		},
		gems = 0, -- 💎 gagnées par les niveaux, les quêtes et les succès
		stats = {}, -- compteurs (Config.StatNames) : quêtes et succès
		quests = { day = -1, list = {}, bonus = false }, -- quêtes du jour : { id, base, target, claimed }
		achievements = {}, -- [id du succès] = nombre de paliers réclamés
		slots = { eggs = 0, team = 0 }, -- améliorations achetées en gemmes (eggs = niveaux de couveuse en plus)
		prismoraTries = 0, -- essais de la recette de Prismora depuis la dernière obtenue (jamais envoyé au client)
		settings = { music = 1, sounds = 1 }, -- réglages du son (Config.SoundLevels)
	}
end

return Config
