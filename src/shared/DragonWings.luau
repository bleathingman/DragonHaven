-- Dragon Haven : ailes en deux segments, par espèce (docs/DRAGON_WINGS.md). FICHIER GÉNÉRÉ par
-- tools/studio/make_dragon_wings.py depuis assets/models/<Espèce>_S8_rig.json : ne pas modifier à la main.
-- arm, hand : de la pose ouverte à la pose repliée ; open : de la pose à plat à la pose ouverte ;
-- close : pièces (matières) qui se resserrent, et facteur sur leur profondeur ;
-- flap : battement permis au sol (ground), en vol à plat (fly) et aile rangée (folded).
return {
	Emberwing = {
		arm = { 1.4564, 0.9491, 0.6196 }, hand = { -1.1061, -1.1982, 0.1035 },
		open = { arm = { 0.5803, 0.154, 0.8151 }, hand = { -0.3085, -0.8992, -0.3866 } },
		close = {
			arm = { k = 0.05, parts = { Membrane = true, Ember = true } },
			hand = { k = 0.4, parts = { Skin = true, Membrane = true, Ember = true } },
		},
		flap = { ground = { 0, 0.55 }, fly = { -0.45, 0.3 }, folded = { -0.6, 0 } },
	},
	Solarius = {
		arm = { 1.3607, 0.6381, 0.8045 }, hand = { -1.3365, -0.778, -0.0072 },
		open = { arm = { 0.6819, 0.1447, 0.7175 }, hand = { -0.3354, -1.0561, -0.3809 } },
		close = {
			arm = { k = 0.05, parts = { Feather = true, Amber = true } },
			hand = { k = 0.48, parts = { Gold = true, Feather = true, Amber = true } },
		},
		flap = { ground = { -0.05, 0.75 }, fly = { -0.6, 0.3 }, folded = { -0.6, 0 } },
	},
	Thornback = {
		arm = { 1.6732, 0.2063, 0.8459 }, hand = { -0.2908, -0.1148, 0.7334 },
		open = { arm = { 0.6743, 0.3409, 0.5644 }, hand = { -0.2042, -0.632, -0.3373 } },
		close = {
			arm = { k = 0.5, parts = { Membrane = true, Sprout = true } },
			hand = { k = 0.7, parts = { Plates = true, Membrane = true, Sprout = true } },
		},
		flap = { ground = { -0.6, 0.7 }, fly = { -0.6, 0.75 }, folded = { -0.6, 0 } },
	},
	Voltwing = {
		arm = { 1.6956, 0.0282, 0.7012 }, hand = { -0.2441, -0.1265, 0.7004 },
		open = { arm = { 0.5765, 0.4078, 0.6132 }, hand = { -0.1469, -0.4748, -0.3129 } },
		close = {
			arm = { k = 0.28, parts = { Membrane = true, Hem = true } },
			hand = { k = 0.7, parts = { Skin = true, Membrane = true, Hem = true } },
		},
		flap = { ground = { -0.6, 0.75 }, fly = { -0.6, 0.6 }, folded = { -0.6, 0 } },
	},
	Frostbite = {
		arm = { 1.9269, 0.2899, 0.8367 }, hand = { -0.3699, -0.2068, 0.5499 },
		open = { arm = { 0.6191, 0.3917, 0.5965 }, hand = { -0.1312, -0.4419, -0.2994 } },
		close = {
			arm = { k = 0.33, parts = { Membrane = true, Hem = true } },
			hand = { k = 0.7, parts = { Frost = true, Membrane = true, Hem = true } },
		},
		flap = { ground = { -0.6, 0.75 }, fly = { -0.6, 0.75 }, folded = { -0.6, 0 } },
	},
}
