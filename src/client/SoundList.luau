--!strict
-- Dragon Haven : la table de tous les sons du jeu. Pour en changer un, on ne touche qu'ici.
-- Sons gratuits du Creator Store, des partenaires sous licence de Roblox (PSE = ProSoundEffects,
-- APM = APMOfficial). En commentaire : nom, éditeur, puis second choix.
-- volume : niveau du son dans son groupe (AudioPlayer : 0 à 10), calé sur la force mesurée
-- de chaque fichier (docs/ARCHITECTURE.md) : deux fichiers au même volume ne sonnent pas pareil. speed : hauteur de base. cut : on n'en joue que le début (s).
-- vary : variation de hauteur (0.04 par défaut). gap : écart minimal entre deux lectures (0.08 s par défaut).
-- share : sons qui partagent le même écart. duck : la musique baisse pendant ce temps (s).
export type Def = {
	id: number,
	volume: number,
	speed: number?,
	cut: number?,
	vary: number?,
	gap: number?,
	share: string?,
	duck: number?,
	times: number?,
}

local effects: { [string]: Def } = {
	-- Interface
	click = { id = 9117834439, volume = 0.42 }, -- Pop Airy 16 (PSE) ; 9117834209
	menuOpen = { id = 9117837215, volume = 0.32, speed = 1.2 }, -- Pop Airy 49 (PSE) ; 9117840021
	menuClose = { id = 9117834439, volume = 0.38, speed = 0.8 }, -- Pop Airy 16 (PSE) ; 9117837215 (speed 0.85)
	deny = { id = 9117841338, volume = 0.38, speed = 0.8, gap = 0.4 }, -- Pop Airy 1 (PSE) ; 9117839765 (speed 0.6)
	purchase = { id = 9126073302, volume = 0.63 }, -- Synth Sparkle Ding 2 (PSE) ; 9113728049
	gemsSpent = { id = 9116394876, volume = 1.53 }, -- Chiming Hits 2 (PSE) ; 9116395089
	questClaim = { id = 9126073001, volume = 1.15, vary = 0 }, -- Synth Sparkle Ding 4 (PSE) ; 1841772016
	ready = { id = 9126073026, volume = 0.81, gap = 3 }, -- Synth Sparkle Ding 1 (PSE) ; 9126073318
	-- Actions
	coins = { id = 9113849910, volume = 1.72 }, -- Coin Throws 4 (PSE) ; 9113849722
	place = { id = 9117737054, volume = 3, cut = 1.2 }, -- Pole Plant 5 (PSE) ; 9114105633
	upgrade = { id = 9114756156, volume = 0.42 }, -- Hammer Nail Into Wood 9 (PSE) ; 9114756004
	unlockLand = { id = 9116395179, volume = 2.82, vary = 0 }, -- Chiming Hits 6 (PSE) ; 9116394756
	plant = { id = 9114105633, volume = 2.24 }, -- Dirt Impacts 9 (PSE) ; 9114084927
	harvest = { id = 9116144579, volume = 3 }, -- Kelp Impact Bunch Of 4 (PSE) ; 9114518245
	feed = { id = 9117020129, volume = 1.91, times = 3, gap = 0.9 }, -- Mouth Pop Lip Smacks 4 (PSE) ; 9117834209 (speed 0.7)
	dragonLevel = { id = 9126073318, volume = 0.62, speed = 1.2 }, -- Synth Sparkle Ding (PSE) ; 9116395089
	playerLevel = { id = 94590027038118, volume = 0.35, vary = 0, duck = 4.5 }, -- Victorious Journey Sting (APM) ; 1841391669
	travel = { id = 9116385495, volume = 0.17, cut = 2 }, -- Magic Flight Swooshing 3 (PSE) ; 9126046496
	-- Dragons (à écouter en priorité ; si les « Seahorse » déplaisent : 9113973119 à speed 1.9 et 1.4)
	babyCry = { id = 9118862378, volume = 0.68, speed = 1.2, gap = 2, share = "dragon" }, -- Seahorse Whine 9 (PSE)
	juvenileCry = { id = 9118870970, volume = 0.58, gap = 2, share = "dragon" }, -- Seahorse Whine 18 (PSE)
	adultGrowl = { id = 9113973119, volume = 0.28, gap = 2, share = "dragon" }, -- Creature Growls Lion 7 (PSE) ; 9113971433
	wings = { id = 9113444792, volume = 1.74, gap = 2, share = "dragon" }, -- Bird Wing Flaps Small Two 1 (PSE) ; 9113444620
	-- Éclosion et combat (sons déjà en jeu)
	crack = { id = 9113959343, volume = 0.9 }, -- Crack Egg Crunchy 11 (PSE)
	twinkle = { id = 9116396069, volume = 0.6 }, -- Pixie Dust Twinkles 2 (PSE)
	fanfare = { id = 1839881844, volume = 0.5, vary = 0, duck = 3 }, -- Spinning Around (b) (APM)
	swing = { id = 9120972444, volume = 1.58 }, -- Wood Whoosh Quick Swings 1 (PSE)
	breath = { id = 9114463219, volume = 0.55 }, -- Flame Licks 8 (PSE)
	hit1 = { id = 9117969687, volume = 0.8 }, -- Punch Kit Beefy Hit 2 (PSE)
	hit2 = { id = 9117969717, volume = 0.8 }, -- Punch Kit Beefy Hit 3 (PSE)
	hit3 = { id = 9117969878, volume = 0.8 }, -- Punch Kit Beefy Hit 4 (PSE)
	blast = { id = 9116973611, volume = 0.45 }, -- Mortar Explosion 3 (PSE)
	crit = { id = 9116394545, volume = 3 }, -- Chiming Hits 1 (PSE)
	faint = { id = 9113479620, volume = 0.7 }, -- Body Falls 4 (PSE)
	defeat = { id = 1839846554, volume = 0.5, vary = 0, duck = 3 }, -- Loser Sting 1 (APM)
}

-- Musiques (toutes APM). day1 à day3 se suivent ; les autres tournent en boucle.
local music: { [string]: Def } = {
	day1 = { id = 9038622066, volume = 0.12 }, -- Lakefront Days, Ukulele Underscore ; 1839453796
	day2 = { id = 1838661065, volume = 0.087 }, -- Magical Adventure (Underscore) ; 9047608497
	day3 = { id = 9043255712, volume = 0.17 }, -- Growing Sunshine (Underscore) ; 1842957927
	sanctuary = { id = 1838656995, volume = 0.072 }, -- Magical Dream (Underscore) ; 1837884043
	battle = { id = 1842057745, volume = 0.19 }, -- Action Hero (a 60) ; 1839321669
	boss = { id = 1836104000, volume = 0.16 }, -- Determined Epic Theme (Alt 1) ; 9043602056
}

local ambience: { [string]: Def } = {
	islandAir = { id = 9112832297, volume = 1.08 }, -- Mountain Birds 2 (PSE) ; 9112832288
	sea = { id = 9112829678, volume = 0.91 }, -- Marina Ambience 5 (PSE) ; 9112767684
	lava = { id = 9112823563, volume = 0.02 }, -- Lava Rumble 2 (PSE) ; 9112752570
	coldWind = { id = 9125742262, volume = 0.053 }, -- Plasma Trails Airy Whooshing (PSE) ; 9112811945
	farm = { id = 9112824496, volume = 0.12 }, -- Livestock Chickens 202 (PSE) ; 9112743781
}

return { effects = effects, music = music, ambience = ambience }
