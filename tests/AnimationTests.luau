-- Dragon Haven : tests de l'animation par profils (poses continues, pattes au sol, espèces sans
-- profil inchangées). À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.AnimationTests)()
-- Construit de vrais modèles dans un dossier temporaire très haut au-dessus de la carte, puis le
-- retire. Aucune sauvegarde touchée.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function()
	local Shared = ReplicatedStorage.DragonHaven
	local DragonBuilder = require(Shared.DragonBuilder)
	local DragonRig = require(Shared.DragonRig)
	local DragonProfiles = require(Shared.DragonProfiles)

	local folder = Instance.new("Folder")
	folder.Name = "DH_AnimationTest"
	folder.Parent = workspace

	local results, failed = {}, 0
	local function test(name, fn)
		local ok, err = pcall(fn)
		failed += ok and 0 or 1
		table.insert(results, (ok and "OK    " or "ECHEC ") .. name .. (ok and "" or " | " .. tostring(err)))
	end

	local GROUND = 2000
	local LEVELS = { 1, 4, 7, 10 }

	local function prepare(species, level)
		local model = DragonBuilder.Build(species, level)
		model:PivotTo(CFrame.new(0, GROUND, 0))
		model.Parent = folder
		local rig = assert(DragonRig.Prepare(model), species .. " : modèle sans rig (modèle 3D absent ?)")
		rig.phase = 0
		return rig, model
	end

	local function lowest(part: BasePart): number
		local cf, size = part.CFrame, part.Size
		return cf.Position.Y
			- (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z) / 2
	end

	-- plus bas point de chaque patte, et de tout le dragon
	local function lows(rig)
		local legs, all = {}, math.huge
		for i, part in rig.parts do
			local y = lowest(part)
			all = math.min(all, y)
			local group = rig.groups[i]
			if string.sub(group, 1, 3) == "Leg" then
				legs[group] = math.min(legs[group] or math.huge, y)
			end
		end
		return legs, all
	end

	-- plus grand déplacement d'une pièce entre deux images, en fraction de la hauteur des hanches
	local function maxStep(rig, from, to, dt, pose)
		local previous = {}
		local worst = 0
		for t = from, to, dt do
			pose(t)
			for i, part in rig.parts do
				local cf = part.CFrame
				local p = previous[i]
				if p then
					local moved = (cf.Position - p.Position).Magnitude
					local turned = math.acos(math.clamp(cf.LookVector:Dot(p.LookVector), -1, 1)) * rig.foot
					worst = math.max(worst, moved, turned)
				end
				previous[i] = cf
			end
		end
		return worst / rig.foot
	end

	-- continu = petit pas à 60 images par seconde, et un pas qui diminue quand on échantillonne plus fin
	local function continuous(rig, from, to, pose, what)
		local coarse = maxStep(rig, from, to, 1 / 60, pose)
		local fine = maxStep(rig, from, to, 1 / 240, pose)
		assert(coarse < 0.25, string.format("%s : saut de %.3f hauteur de hanches en une image", what, coarse))
		assert(fine < coarse * 0.4 + 1e-3, string.format("%s : discontinuité (%.3f à 60 i/s, %.3f à 240 i/s)", what, coarse, fine))
	end

	local BASE = CFrame.new(0, GROUND + 4.8, 0) -- comme une place d'habitat au-dessus de son sol
	local SPOT = Vector3.new(1.4, GROUND, -3.4) -- sa place au sol

	test("01 île : poses continues pour les deux espèces, aux âges 1, 4, 7 et 10", function()
		for _, species in { "Stonehorn", "Solarius" } do
			for _, level in LEVELS do
				local rig, model = prepare(species, level)
				continuous(rig, 0, 52, function(t)
					DragonRig.Island(rig, BASE, SPOT, t)
				end, species .. " niv. " .. level)
				model:Destroy()
			end
		end
	end)

	test("02 Stonehorn sur l'île : pattes au sol à tous les âges, jamais sous le sol", function()
		for _, level in LEVELS do
			local rig, model = prepare("Stonehorn", level)
			local tolerance = 0.06
			for t = 0, 60, 1 / 20 do
				local pivot = DragonRig.Island(rig, BASE, SPOT, t)
				local legs, all = lows(rig)
				assert(all >= GROUND - tolerance, string.format("niv. %d, t=%.2f : %.3f sous le sol", level, t, GROUND - all))
				assert(math.abs(pivot.Position.Y - GROUND - rig.foot) < 1e-3, "pivot à la mauvaise hauteur")
				local down = 0
				for _, y in legs do
					if y - GROUND < tolerance then
						down += 1
					end
				end
				assert(down >= 3, string.format("niv. %d, t=%.2f : %d pattes au sol", level, t, down))
			end
			DragonRig.Island(rig, BASE, SPOT, 1) -- hors geste : les quatre
			local legs = lows(rig)
			local count = 0
			for group, y in legs do
				count += 1
				assert(math.abs(y - GROUND) < tolerance, group .. " ne touche pas le sol")
			end
			assert(count == 4, "quatre pattes attendues")
			model:Destroy()
		end
	end)

	test("03 Solarius sur l'île : vole puis se pose, pattes au sol", function()
		local island = DragonProfiles.Solarius.island
		for _, level in LEVELS do
			local rig, model = prepare("Solarius", level)
			DragonRig.Island(rig, BASE, SPOT, island.fly / 2)
			local _, all = lows(rig)
			assert(all > GROUND + 0.3, "ne décolle pas")
			DragonRig.Island(rig, BASE, SPOT, island.fly + island.rest / 3)
			local legs = lows(rig)
			for group, y in legs do
				assert(math.abs(y - GROUND) < 0.08, string.format("niv. %d : %s à %.3f du sol", level, group, y - GROUND))
			end
			model:Destroy()
		end
	end)

	test("04 sanctuaire : passage continu entre vol et posé", function()
		for _, species in { "Stonehorn", "Solarius" } do
			local rig, model = prepare(species, 7)
			continuous(rig, 0, 6, function(t)
				rig.airWeight = if t == 0 then nil else rig.airWeight
				DragonRig.Pose(rig, BASE, t, if t < 2 then "fly" else "idle")
			end, species)
			model:Destroy()
		end
	end)

	local function battle(rig, t, act)
		return DragonRig.Battle(rig, CFrame.new(0, GROUND + rig.foot, 0), t, act, 0.8, 1.6, 0)
	end

	local function snapshot(rig)
		local out = {}
		for i, part in rig.parts do
			out[i] = part.CFrame
		end
		return out
	end

	local function same(rig, saved, what)
		for i, part in rig.parts do
			local d = (part.CFrame.Position - saved[i].Position).Magnitude
				+ (part.CFrame.LookVector - saved[i].LookVector).Magnitude
			assert(d < 1e-3, string.format("%s : %s diffère de %.4f", what, part.Name, d))
		end
	end

	test("05 combat : attaque, coup reçu et arrivée partent de la pose normale et y reviennent", function()
		for _, species in { "Stonehorn", "Solarius" } do
			local rig, model = prepare(species, 7)
			for _, at in { 0.3, 6.4, 11.9 } do
				battle(rig, at, {})
				local rest = snapshot(rig)
				for _, name in { "attack", "hit" } do
					for _, u in { 0, 1 } do
						battle(rig, at, { [name] = u })
						same(rig, rest, species .. " " .. name .. " u=" .. u)
					end
				end
				battle(rig, at, { enter = 1 })
				same(rig, rest, species .. " enter u=1")
			end
			model:Destroy()
		end
	end)

	test("06 combat : animations continues (attaque, coup, K.O., victoire)", function()
		for _, species in { "Stonehorn", "Solarius" } do
			local rig, model = prepare(species, 7)
			local act = {}
			for name, length in { attack = 0.45, hit = 0.45, faint = 0.7, enter = 0.5 } do
				-- même horloge que le jeu : u avance avec le temps
				continuous(rig, 0, length, function(t)
					table.clear(act)
					act[name] = math.min(t / length, 1)
					battle(rig, 3 + t, act)
				end, species .. " " .. name)
			end
			continuous(rig, 0, 8, function(t)
				table.clear(act)
				act.win = t
				battle(rig, 3 + t, act)
			end, species .. " victoire")
			model:Destroy()
		end
	end)

	test("07 combat : Stonehorn posé sur le socle ; K.O. sur le socle pour les deux", function()
		for _, level in LEVELS do
			local rig, model = prepare("Stonehorn", level)
			battle(rig, 1, {})
			local legs = lows(rig)
			for group, y in legs do
				assert(math.abs(y - (GROUND + 0.8)) < 0.08, group .. " ne touche pas le socle")
			end
			model:Destroy()
		end
		for _, species in { "Stonehorn", "Solarius" } do
			for _, level in LEVELS do
				local rig, model = prepare(species, level)
				battle(rig, 1, { faint = 1 })
				local _, all = lows(rig)
				local gap = (all - (GROUND + 0.8)) / rig.foot
				assert(gap > -0.3 and gap < 0.15, string.format("%s niv. %d : K.O. à %.2f hauteur du socle", species, level, gap))
				model:Destroy()
			end
		end
	end)

	-- Référence figée de l'animation commune (celle d'avant les profils)
	local function around(h, rot)
		if not h then
			return CFrame.identity
		end
		return CFrame.new(h) * rot * CFrame.new(-h)
	end
	local function legacy(rig, t, mode)
		local h = rig.hinges
		t += rig.phase
		local fly = mode == "fly"
		local flap = fly and (0.25 + 0.5 * math.sin(t * 7)) or (0.12 + 0.08 * math.sin(t * 1.8))
		local tuck = fly and (0.45 + 0.08 * math.sin(t * 7 + 1)) or 0
		local g = {}
		g.Head = around(h.Head, CFrame.Angles(0.07 * math.sin(t * 1.3), 0.28 * math.sin(t * 0.55), 0.05 * math.sin(t * 0.8)))
		g.WingL = around(h.WingL, CFrame.Angles(0, 0, -flap))
		g.WingR = around(h.WingR, CFrame.Angles(0, 0, flap))
		g.LegFL = around(h.LegFL, CFrame.Angles(tuck, 0, 0))
		g.LegFR = around(h.LegFR, CFrame.Angles(tuck * 0.9, 0, 0))
		g.LegBL = around(h.LegBL, CFrame.Angles(-tuck, 0, 0))
		g.LegBR = around(h.LegBR, CFrame.Angles(-tuck * 0.9, 0, 0))
		g.Tail1 = around(h.Tail1, CFrame.Angles(0.06 * math.sin(t * 1.6 + 0.5), 0.2 * math.sin(t * 1.6), 0))
		g.Tail2 = g.Tail1 * around(h.Tail2, CFrame.Angles(0, 0.32 * math.sin(t * 1.6 - 0.9), 0))
		return g
	end

	test("08 espèce sans profil : animation commune inchangée (Emberwing)", function()
		assert(DragonProfiles.Emberwing == nil, "Emberwing a maintenant un profil : choisir une autre espèce")
		local rig, model = prepare("Emberwing", 7)
		assert(rig.profile == nil, "profil inattendu")
		rig.phase = 1.234
		local pivot = CFrame.new(3, GROUND, 4) * CFrame.Angles(0, 0.7, 0)
		for _, mode in { "fly", "idle" } do
			for _, t in { 0, 1.7, 1234.5 } do
				DragonRig.Pose(rig, pivot, t, mode)
				local g = legacy(rig, t, mode)
				for i, part in rig.parts do
					local expected = pivot * (g[rig.groups[i]] or CFrame.identity) * rig.rel[i]
					assert((part.CFrame.Position - expected.Position).Magnitude < 2e-3, part.Name .. " a bougé autrement")
					assert((part.CFrame.LookVector - expected.LookVector).Magnitude < 2e-3, part.Name .. " a tourné autrement")
				end
			end
		end
		model:Destroy()
	end)

	folder:Destroy()
	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
