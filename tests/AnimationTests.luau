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
	local DragonWings = require(Shared.DragonWings)
	local Config = require(Shared.Config)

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
	-- espèces dont le profil s'applique au modèle de la place ; un profil peut attendre l'import du sien
	local PROFILED, FLYERS, WAITING = {}, {}, {}
	for _, species in Config.DragonOrder do
		local profile = DragonProfiles[species]
		local template = ReplicatedStorage.DragonHavenAssets.Dragons:FindFirstChild(species)
		if profile then
			if profile.needs and not template.PrimaryPart:FindFirstChild("Hinge_" .. profile.needs) then
				table.insert(WAITING, species)
			else
				table.insert(PROFILED, species)
				if profile.flies then
					table.insert(FLYERS, species)
				end
			end
		end
	end
	local NO_PROFILE = "SansProfil" -- nom d'espèce inconnu des profils : animation commune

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

	test("01 île : poses continues pour chaque espèce à profil, aux âges 1, 4, 7 et 10", function()
		for _, species in PROFILED do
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

	test("03 espèces volantes sur l'île : volent puis se posent, pattes au sol, sans s'enfoncer", function()
		for _, species in FLYERS do
			local island = DragonProfiles[species].island
			for _, level in LEVELS do
				local rig, model = prepare(species, level)
				DragonRig.Island(rig, BASE, SPOT, island.fly / 2)
				local _, all = lows(rig)
				assert(all > GROUND + 0.3, species .. " ne décolle pas")
				DragonRig.Island(rig, BASE, SPOT, island.fly + 0.2)
				local legs = lows(rig)
				for group, y in legs do
					assert(math.abs(y - GROUND) < 0.08, string.format("%s niv. %d : %s à %.3f du sol", species, level, group, y - GROUND))
				end
				-- posé, gestes compris, sur trois cycles (boîtes englobantes : un peu plus grandes que la pièce)
				local period = island.fly + island.rest
				for t = 0, period * 3, 1 / 20 do
					if t % period >= island.fly then
						DragonRig.Island(rig, BASE, SPOT, t)
						_, all = lows(rig)
						local depth = (GROUND - all) / rig.foot
						assert(depth < 0.12, string.format("%s niv. %d, t=%.2f : %.2f hauteur de hanches sous le sol", species, level, t, depth))
					end
				end
				model:Destroy()
			end
		end
	end)

	test("04 sanctuaire : passage continu entre vol et posé", function()
		for _, species in PROFILED do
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
		for _, species in PROFILED do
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
		for _, species in PROFILED do
			local rig, model = prepare(species, 7)
			local act = {}
			for name, length in { attack = 0.45, hit = 0.45, faint = 0.7, enter = 0.5 } do
				-- même horloge que le jeu : u avance avec le temps
				-- et le coup peut tomber à n'importe quel moment du battement (vérifié sur les ailes articulées)
				for start = 3, if rig.folded then 5 else 3, 0.25 do
					continuous(rig, 0, length, function(t)
						table.clear(act)
						act[name] = math.min(t / length, 1)
						battle(rig, start + t, act)
					end, string.format("%s %s (départ %.2f)", species, name, start))
				end
			end
			continuous(rig, 0, 8, function(t)
				table.clear(act)
				act.win = t
				battle(rig, 3 + t, act)
			end, species .. " victoire")
			model:Destroy()
		end
	end)

	test("07 combat : Stonehorn posé sur le socle ; K.O. sur le socle pour toutes les espèces à profil", function()
		for _, level in LEVELS do
			local rig, model = prepare("Stonehorn", level)
			battle(rig, 1, {})
			local legs = lows(rig)
			for group, y in legs do
				assert(math.abs(y - (GROUND + 0.8)) < 0.08, group .. " ne touche pas le socle")
			end
			model:Destroy()
		end
		for _, species in PROFILED do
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

	-- le modèle bouge exactement comme avant les profils
	local function assertCommon(model, what)
		local rig = assert(DragonRig.Prepare(model))
		assert(rig.profile == nil, what .. " : profil inattendu")
		rig.phase = 1.234
		local pivot = CFrame.new(3, GROUND, 4) * CFrame.Angles(0, 0.7, 0)
		for _, mode in { "fly", "idle" } do
			for _, t in { 0, 1.7, 1234.5 } do
				DragonRig.Pose(rig, pivot, t, mode)
				local g = legacy(rig, t, mode)
				for i, part in rig.parts do
					local expected = pivot * (g[rig.groups[i]] or CFrame.identity) * rig.rel[i]
					assert((part.CFrame.Position - expected.Position).Magnitude < 2e-3, what .. " : " .. part.Name .. " a bougé autrement")
					assert((part.CFrame.LookVector - expected.LookVector).Magnitude < 2e-3, what .. " : " .. part.Name .. " a tourné autrement")
				end
			end
		end
	end

	test("08 sans profil, ou profil qui attend son modèle : animation commune inchangée", function()
		local _, model = prepare("Nightfang", 7)
		model:SetAttribute("Species", NO_PROFILE)
		assertCommon(model, NO_PROFILE)
		model:Destroy()
		for _, species in WAITING do
			_, model = prepare(species, 7)
			assertCommon(model, species)
			model:Destroy()
		end
		-- le même modèle suit son profil dès qu'il a l'articulation demandée
		_, model = prepare("Nightfang", 7)
		model:SetAttribute("Species", "Voltwing")
		local needs = DragonProfiles.Voltwing.needs
		assert(needs and not model.PrimaryPart:FindFirstChild("Hinge_" .. needs), "modèle de test inadapté")
		assertCommon(model, "Voltwing sans poignet")
		local a = Instance.new("Attachment")
		a.Name = "Hinge_" .. needs
		a.Parent = model.PrimaryPart
		assert(DragonRig.Prepare(model).profile == DragonProfiles.Voltwing, "profil non appliqué au nouveau modèle")
		model:Destroy()
	end)

	test("09 habitat plein : les dragons qui volent se posent chacun leur tour", function()
		local slots = require(Shared.BuildingBuilder).GroundSpots
		for _, species in FLYERS do
			local island = DragonProfiles[species].island
			local period = island.fly + island.rest
			local rigs = {}
			for slot = 1, #slots do
				local rig = prepare(species, 1)
				rig.phase = slot -- sans effet sur le tour : seul le décalage compte
				DragonRig.Stagger(rig, slot, 12.3)
				assert(rig.offset, "pas de décalage pour la place " .. slot)
				rigs[slot] = rig
			end
			local most = 0
			for t = 0, period, 0.05 do
				local down = 0
				for slot, rig in rigs do
					local c = (t + rig.offset) % period
					-- vraiment posé (hors montée et descente)
					if c >= island.fly then
						down += 1
						assert(slot ~= 4 or (t + rigs[1].offset) % period < island.fly or c - island.fly > island.rest - 2.5
							or (t + rigs[1].offset) % period - island.fly > island.rest - 2.5, species .. " : places 1 et 4 posées ensemble")
					end
				end
				most = math.max(most, down)
			end
			assert(most <= 4, string.format("%s : %d dragons posés en même temps", species, most))
			for _, rig in rigs do
				rig.parts[1].Parent:Destroy()
			end
		end
		local spots = require(Shared.BuildingBuilder)
		for i = 1, #spots.DragonSpots do
			for j = i + 1, #spots.DragonSpots do
				local gap = spots.DragonSpot(i, "Emberwing", 10) - spots.DragonSpot(j, "Emberwing", 10)
				assert(math.abs(gap.Y) >= 2.9 and gap.Magnitude >= 6, string.format("adultes trop proches en vol : places %d et %d", i, j))
			end
			local adult = spots.DragonSpot(i, "Emberwing", 10).Y
			assert(spots.DragonSpot(i, "Emberwing", 1).Y <= adult, "un bébé vole plus haut qu'un adulte")
			assert(spots.DragonSpot(i, "Mossboulder", 10).Y <= adult, "une espèce qui ne se pose pas vole trop haut")
		end
		local rig, model = prepare("Stonehorn", 1)
		DragonRig.Stagger(rig, 1, 5)
		assert(rig.offset == nil, "Stonehorn ne vole pas : aucun décalage")
		model:Destroy()
	end)

	-- Faux dragon : un corps, et à droite et à gauche un bras puis une main, comme les modèles S8
	local function twoSegments(level)
		local template = Instance.new("Model")
		template.Name = "Emberwing"
		local function piece(name, pos)
			local p = Instance.new("Part")
			p.Name, p.Size, p.Anchored = name, Vector3.one, true
			p.CFrame = CFrame.new(pos)
			p.Parent = template
			return p
		end
		local body = piece("Body_Skin", Vector3.zero)
		template.PrimaryPart = body
		for side, x in { L = -1, R = 1 } do
			piece("Wing" .. side .. "_Skin", Vector3.new(2 * x, 1, 0))
			piece("Wing" .. side .. "2_Skin", Vector3.new(4 * x, 1, 0))
			for name, at in { ["Hinge_Wing" .. side] = Vector3.new(x, 1, 0), ["Hinge_Wing" .. side .. "2"] = Vector3.new(3 * x, 1, 0) } do
				local a = Instance.new("Attachment")
				a.Name, a.Position = name, at
				a.Parent = body
			end
		end
		local dragons = ReplicatedStorage.DragonHavenAssets.Dragons
		local real = dragons.Emberwing
		real.Name, template.Parent = "Emberwing_reel", dragons -- renommé, pas retiré : le client perdrait son PrimaryPart
		local ok, model = pcall(DragonBuilder.Build, "Emberwing", level)
		template:Destroy()
		real.Name = "Emberwing"
		assert(ok, model)
		return model
	end

	test("10 aile en deux segments : la main grandit autour de l'épaule et suit le bras", function()
		for _, level in LEVELS do
			local model = twoSegments(level)
			local body = model.PrimaryPart
			local shoulder = body.Hinge_WingR.WorldPosition - body.Position
			local wrist = body.Hinge_WingR2.WorldPosition - body.Position
			local hand = model.WingR2_Skin.Position - body.Position
			local arm = model.WingR_Skin.Position - body.Position
			-- au départ : épaule 1, bras 2, poignet 3, main 4 ; les écarts restent proportionnels
			local unit = arm.X - shoulder.X
			assert(math.abs((wrist.X - shoulder.X) / unit - 2) < 1e-3, "poignet mal placé au niveau " .. level)
			assert(math.abs((hand.X - shoulder.X) / unit - 3) < 1e-3, "main mal placée au niveau " .. level)
			-- animation commune : la main reste dans le prolongement du bras
			model.Parent = folder
			model:SetAttribute("Species", NO_PROFILE)
			local rig = assert(DragonRig.Prepare(model))
			local before = model.WingR_Skin.CFrame:ToObjectSpace(model.WingR2_Skin.CFrame)
			DragonRig.Pose(rig, CFrame.new(0, GROUND, 0), 0.4, "fly")
			local after = model.WingR_Skin.CFrame:ToObjectSpace(model.WingR2_Skin.CFrame)
			assert((before.Position - after.Position).Magnitude < 2e-3, "la main se détache du bras")
			model:Destroy()
		end
	end)

	test("11 aile en deux segments : repliée au sol, ouverte en vol, jamais levée une fois repliée", function()
		-- réglages de toutes les espèces, même celles dont le modèle n'est pas encore dans la place
		for species, wings in DragonWings do
			assert(wings.flap.folded[1] < 0 and wings.flap.folded[2] <= 0, species .. " : l'aile repliée entrerait dans le corps")
		end
		for _, species in FLYERS do
			local first, firstModel = prepare(species, 1)
			local winged = first.profile.wings ~= nil -- profil du modèle en place (S7, ou S8 à deux segments)
			firstModel:Destroy()
			if winged then
				for _, level in LEVELS do
					local rig, model = prepare(species, level)
					local profile = rig.profile
					assert(rig.folded, species .. " : rotations de repli absentes")
					rig.flyTilt = 0 -- on mesure le repli seul, pas la mise à plat du vol (test 15)
					-- avec des bornes d'espèce, un battement nettement au-delà donne la borne exacte
					local attempt, highest = 0.5, 0
					if rig.flap then
						attempt, highest = 1.5, 2
					end
					-- angle entre la main et sa position ouverte, dans le repère du corps
					local function handAngle(t)
						DragonRig.Island(rig, BASE, SPOT, t)
						local _, angle = (rig.poses.Body:Inverse() * rig.poses.WingR2).Rotation:ToAxisAngle()
						return angle
					end
					local closed = CFrame.Angles(table.unpack(profile.wings.arm)) * CFrame.Angles(table.unpack(profile.wings.hand))
					local _, full = closed:ToAxisAngle()
					assert(full > 1, species .. " : l'aile se replie à peine")
					local island = profile.island
					assert(math.abs(handAngle(island.fly + 0.2) - full) < 0.15, species .. " : aile pas repliée une fois posé")
					for t = island.ramp + 0.5, island.fly - island.ramp - 0.5, 0.1 do
						assert(handAngle(t) < 1.05, species .. " : aile trop repliée en vol")
					end
					-- repliée, un battement au-dessus de la borne est ignoré
					local pose = { fold = 1, wing = attempt }
					local real = profile.ground
					profile.ground = function(p)
						p.fold, p.wing = pose.fold, pose.wing
					end
					local ok, err = pcall(function()
						DragonRig.Pose(rig, BASE, 1, "idle")
						local up = rig.poses.WingR
						pose.wing = highest
						rig.airWeight = 0
						DragonRig.Pose(rig, BASE, 1, "idle")
						assert(up:FuzzyEq(rig.poses.WingR, 1e-4), species .. " : aile repliée qui se lève")
					end)
					profile.ground = real
					assert(ok, err)
					model:Destroy()
				end
			end
		end
	end)

	-- Mannequin aux ailes S8 : construit à plat comme le FBX, puis mis en pose ouverte comme le fait le
	-- script de préparation (tools/studio). Les valeurs d'ailes sont celles du test : il passe quel que
	-- soit l'état de DragonWings.
	local WINGS = {
		arm = { 1.0026, 0.2851, 0.6949 },
		hand = { 1.3737, -0.9961, 0.9392 },
		open = { arm = { 0.96, 0.05, 0.15 }, hand = { 0, 0, 0.05 } },
		close = { arm = { k = 0.7, parts = { Membrane = true } }, hand = { k = 0.4, parts = { Membrane = true } } },
		flap = { ground = { -0.2, 0.4 }, fly = { -0.6, 0.5 }, folded = { -0.15, 0.1 } },
	}
	local function angles(a, side)
		return CFrame.Angles(a[1], side * a[2], side * a[3])
	end
	-- positions de l'aile droite à plat : épaule, poignet, puis pièces (position, taille)
	local SHOULDER, WRIST = Vector3.new(1, 1, 0), Vector3.new(3, 1, 0)
	local FLAT = {
		WingR_Skin = { Vector3.new(2, 1, 0), Vector3.new(2, 0.3, 0.3) },
		WingR_Membrane = { Vector3.new(2, 1, 0.7), Vector3.new(2, 0.2, 1.2) },
		WingR2_Membrane = { Vector3.new(4, 1, 0.8), Vector3.new(2, 0.2, 1.4) },
		WingR2_Claw = { Vector3.new(5, 1, -0.2), Vector3.new(0.3, 0.3, 0.4) },
	}

	local function mannequin(level)
		local template = Instance.new("Model")
		template.Name = "Emberwing"
		local function piece(name, cf, size)
			local p = Instance.new("Part")
			p.Name, p.Size, p.CFrame, p.Anchored = name, size, cf, true
			p.Parent = template
			return p
		end
		local body = piece("Body_Skin", CFrame.identity, Vector3.new(1.6, 1.6, 2))
		template.PrimaryPart = body
		local function hinge(name, at)
			local a = Instance.new("Attachment")
			a.Name, a.Position = "Hinge_" .. name, at
			a.Parent = body
		end
		local function mirror(v)
			return Vector3.new(-v.X, v.Y, v.Z)
		end
		for letter, side in { R = 1, L = -1 } do
			local shoulder = if side == 1 then SHOULDER else mirror(SHOULDER)
			local wrist = if side == 1 then WRIST else mirror(WRIST)
			local open = around(shoulder, angles(WINGS.open.arm, side))
			local openHand = open * around(wrist, angles(WINGS.open.hand, side))
			for name, d in FLAT do
				local at = if side == 1 then d[1] else mirror(d[1])
				local move = if string.match(name, "^WingR2_") then openHand else open
				piece((string.gsub(name, "^WingR", "Wing" .. letter)), move * CFrame.new(at), d[2])
			end
			hinge("Wing" .. letter, shoulder)
			hinge("Wing" .. letter .. "2", open * wrist)
		end
		for name, at in { LegFL = Vector3.new(-0.6, -1, -0.6), LegFR = Vector3.new(0.6, -1, -0.6), LegBL = Vector3.new(-0.6, -1, 0.6), LegBR = Vector3.new(0.6, -1, 0.6) } do
			piece(name .. "_Skin", CFrame.new(at - Vector3.new(0, 1.5, 0)), Vector3.new(0.5, 3, 0.5))
			hinge(name, at)
		end
		local dragons = ReplicatedStorage.DragonHavenAssets.Dragons
		local real = dragons.Emberwing
		real.Name, template.Parent = "Emberwing_reel", dragons -- renommé, pas retiré : le client perdrait son PrimaryPart
		local ok, model = pcall(DragonBuilder.Build, "Emberwing", level)
		template:Destroy()
		real.Name = "Emberwing"
		assert(ok, model)
		model:PivotTo(CFrame.new(0, GROUND, 0))
		model.Parent = folder
		return model
	end

	-- remplace un champ le temps d'un essai, même s'il échoue
	local function with(owner, key, value, fn)
		local real = owner[key]
		owner[key] = value
		local ok, err = pcall(fn)
		owner[key] = real
		assert(ok, err)
	end

	-- mannequin préparé avec le profil de Thornback (ailes en deux segments) et les valeurs du test
	local function winged(level, wings, fn)
		with(DragonProfiles.Thornback, "wings", wings, function()
			local model = mannequin(level)
			model:SetAttribute("Species", "Thornback")
			local rig = assert(DragonRig.Prepare(model))
			rig.phase = 0
			-- pose immobile avec le repli, le battement et la mise à plat donnés
			local function set(fold, wing, tilt)
				with(rig.profile, "ground", function(p)
					p.fold, p.wing, p.tilt = fold, wing or 0, tilt or 0
				end, function()
					rig.airWeight = nil
					DragonRig.Pose(rig, CFrame.new(0, GROUND, 0), 0, "idle")
				end)
			end
			fn(rig, model, set)
			model:Destroy()
		end)
	end

	test("12 ailes S8 : la pose ouverte se reconstruit depuis la pose à plat, en miroir", function()
		for _, level in LEVELS do
			winged(level, WINGS, function(rig, model, set)
				set(0)
				local scale = (rig.hinges.WingR2 - rig.hinges.WingR).Magnitude / (WRIST - SHOULDER).Magnitude
				for name, d in FLAT do
					local group = if string.match(name, "^WingR2_") then "WingR2" else "WingR"
					local turn = angles(WINGS.open.arm, 1)
					if group == "WingR2" then
						turn *= angles(WINGS.open.hand, 1)
					end
					local part = model[name]
					-- la pièce, ramenée à plat par la rotation inverse, retrouve ses axes
					assert((turn:Inverse() * part.CFrame.Rotation).LookVector:Dot(-Vector3.zAxis) > 0.9999, name .. " : axes inattendus")
					assert((part.Size - d[2] * (part.Size.X / d[2].X)).Magnitude < 1e-3, name .. " : taille déformée")
					local hinge = if group == "WingR2" then rig.hinges.WingR2 else rig.hinges.WingR
					local flatHinge = if group == "WingR2" then WRIST else SHOULDER
					local back = turn:Inverse() * (model:GetPivot():PointToObjectSpace(part.Position) - hinge)
					assert((back - (d[1] - flatHinge) * scale).Magnitude < 2e-3, name .. " : mal placée au niveau " .. level)
					local left = model[(string.gsub(name, "^WingR", "WingL"))]
					local a = model:GetPivot():PointToObjectSpace(part.Position)
					local b = model:GetPivot():PointToObjectSpace(left.Position)
					assert((Vector3.new(-a.X, a.Y, a.Z) - b).Magnitude < 2e-3, name .. " : gauche pas en miroir")
				end
			end)
		end
	end)

	test("13 éventail : il se referme, le poignet ne bouge pas, retour exact, aucune écriture inutile", function()
		for _, level in LEVELS do
			winged(level, WINGS, function(rig, model, set)
				assert(rig.close and #rig.close == 4, "quatre pièces à refermer attendues")
				set(0)
				local sizes, rels = {}, table.clone(rig.rel)
				for i, part in rig.parts do
					sizes[i] = part.Size
				end
				local function assertOpen(what)
					for i, part in rig.parts do
						assert(part.Size == sizes[i], what .. " : taille de " .. part.Name .. " non retrouvée")
						assert(rig.rel[i] == rels[i], what .. " : place de " .. part.Name .. " non retrouvée")
					end
				end
				set(1)
				for i, part in rig.parts do
					local group = rig.groups[i]
					local letter, two = string.match(group, "^Wing([LR])(2?)$")
					if not (letter and string.match(part.Name, "_Membrane$")) then
						assert(part.Size == sizes[i] and rig.rel[i] == rels[i], part.Name .. " ne devait pas changer")
						continue
					end
					local k = if two == "2" then WINGS.close.hand.k else WINGS.close.arm.k
					assert((part.Size - sizes[i] * Vector3.new(1, 1, k)).Magnitude < 1e-3, part.Name .. " : profondeur mal réduite")
					local side = if letter == "R" then 1 else -1
					local turn = angles(WINGS.open.arm, side)
					if two == "2" then
						turn *= angles(WINGS.open.hand, side)
					end
					-- dans le repère de la pose à plat, seule la profondeur depuis l'articulation a changé
					local hinge = if two == "2" then rig.hinges[group] else rig.hinges["Wing" .. letter]
					local before = turn:Inverse() * (rels[i].Position - hinge)
					local after = turn:Inverse() * (rig.rel[i].Position - hinge)
					if two == "2" then
						assert((after - before * Vector3.new(1, 1, k)).Magnitude < 2e-3, part.Name .. " : le poignet bouge")
					else
						-- bras : autour de la ligne épaule-poignet
						local line = turn:Inverse() * (rig.hinges["Wing" .. letter .. "2"] - hinge).Unit
						local function off(v)
							return v - line * v:Dot(line)
						end
						local depth = Vector3.zAxis
						assert(math.abs(off(after):Dot(depth) - off(before):Dot(depth) * k) < 2e-3, part.Name .. " : la ligne du bras bouge")
						assert((after - before - depth * (after - before):Dot(depth)).Magnitude < 2e-3, part.Name .. " : glissement")
					end
				end
				for letter, other in { WingR = "WingL", WingR2 = "WingL2" } do
					local a, b = model[letter .. "_Membrane"], model[other .. "_Membrane"]
					assert((a.Size - b.Size).Magnitude < 1e-4, "gauche et droite de tailles différentes")
					local p = model:GetPivot():PointToObjectSpace(a.Position)
					local q = model:GetPivot():PointToObjectSpace(b.Position)
					assert((Vector3.new(-p.X, p.Y, p.Z) - q).Magnitude < 2e-3, "fermeture pas en miroir")
				end
				-- même repli : rien n'est réécrit (une taille changée à la main reste)
				local witness = model.WingR2_Membrane
				local closedSize = witness.Size
				witness.Size = closedSize * 2
				set(1)
				assert(witness.Size == closedSize * 2, "taille réécrite alors que le repli n'a pas changé")
				witness.Size = closedSize
				for _ = 1, 2000 do
					set(1)
					set(0.55)
					set(0)
				end
				assertOpen("après 2000 cycles")
				-- le battement en vol (repli jusqu'à 0,14) ne touche pas aux tailles
				witness.Size = sizes[table.find(rig.parts, witness) :: number] * 2
				set(0.14)
				assert(witness.Size == sizes[table.find(rig.parts, witness) :: number] * 2, "taille écrite pendant le vol")
				witness.Size = sizes[table.find(rig.parts, witness) :: number]
				-- copie et nouveau Prepare d'un modèle refermé : les tailles ouvertes sont retrouvées
				set(1)
				local copy = model:Clone()
				copy.Parent = folder
				for _, again in { assert(DragonRig.Prepare(copy)), assert(DragonRig.Prepare(model)) } do
					again.airWeight = nil
					with(again.profile, "ground", function(p)
						p.fold = 0
					end, function()
						DragonRig.Pose(again, CFrame.new(0, GROUND, 0), 0, "idle")
					end)
					for i, part in again.parts do
						local j = table.find(rig.parts, model:FindFirstChild(part.Name)) :: number
						assert((part.Size - sizes[j]).Magnitude < 1e-4, "nouveau Prepare : " .. part.Name .. " reste refermée")
					end
				end
				copy:Destroy()
				-- retour du streaming : le serveur redonne les tailles ouvertes, les attributs posés ici restent
				set(1)
				local pivot = model:GetPivot()
				for i, part in rig.parts do
					part.Size = sizes[i]
					part.CFrame = pivot * rels[i]
				end
				local back = assert(DragonRig.Prepare(model))
				for _, c in back.close do
					assert((c.size - sizes[c.index]).Magnitude < 1e-3, "streaming : " .. back.parts[c.index].Name .. " déformée")
					assert((c.rel.Position - rels[c.index].Position).Magnitude < 2e-3, "streaming : " .. back.parts[c.index].Name .. " déplacée")
				end
			end)
		end
	end)

	test("14 battement : plages au sol, en vol et repliée, abordées sans à-coup ; constantes sans bloc flap", function()
		winged(7, WINGS, function(rig, _, set)
			-- battement appliqué, lu sur le bras (l'inclinaison et le repli sont retirés)
			local function applied(fold, wing, tilt)
				set(fold, wing, tilt)
				local rot = rig.poses.WingR.Rotation
				rot *= CFrame.Angles(-rig.flyTilt * tilt * (1 - fold), 0, 0)
				rot = CFrame.identity:Lerp(rig.folded.WingR, fold):Inverse() * rot
				local _, _, z = rot:ToEulerAnglesXYZ()
				return z
			end
			local cases = {
				{ fold = 0, tilt = 0, low = -0.2, high = 0.4 },
				{ fold = 0, tilt = 1, low = -0.6, high = 0.5 },
				{ fold = 0, tilt = 1.3, low = -0.6, high = 0.5 }, -- le poids est borné à 1
				{ fold = 0, tilt = 0.5, low = -0.4, high = 0.45 },
				{ fold = 1, tilt = 0, low = -0.15, high = 0.1 },
				{ fold = 1, tilt = 1, low = -0.15, high = 0.1 },
			}
			for _, case in cases do
				local what = string.format("repli %d, mise à plat %.1f", case.fold, case.tilt)
				assert(math.abs(applied(case.fold, 2, case.tilt) - case.high) < 1e-3, what .. " : borne haute")
				assert(math.abs(applied(case.fold, -2, case.tilt) - case.low) < 1e-3, what .. " : borne basse")
				local middle = (case.low + case.high) / 2
				assert(math.abs(applied(case.fold, middle, case.tilt) - middle) < 1e-3, what .. " : milieu modifié")
				-- jamais au-delà, toujours croissant, et la pente diminue peu à peu (pas d'arrêt net)
				local previous, slope = applied(case.fold, case.low - 0.2, case.tilt), 0
				for wing = case.low - 0.19, case.high + 0.2, 0.01 do
					local z = applied(case.fold, wing, case.tilt)
					local step = (z - previous) / 0.01
					assert(z >= case.low - 1e-3 and z <= case.high + 1e-3, what .. " : plage dépassée")
					assert(step > -0.05 and math.abs(step - slope) < 0.2, what .. " : à-coup à " .. wing)
					previous, slope = z, step
				end
			end
		end)
		local plain = table.clone(WINGS)
		plain.flap = nil
		winged(7, plain, function(rig, _, set)
			for _, case in { { fold = 0, high = 0.75 }, { fold = 1, high = 0 } } do
				local function arm(wing)
					set(case.fold, wing)
					return rig.poses.WingR
				end
				local top = arm(case.high)
				assert(arm(2):FuzzyEq(top, 1e-4), "borne commune " .. case.high .. " dépassée")
				assert(not arm(case.high - 0.05):FuzzyEq(top, 1e-4), "borne commune " .. case.high .. " trop basse")
			end
		end)
	end)

	test("15 vol : l'aile se met à plat, jamais une fois repliée ; sans pose ouverte, rien", function()
		winged(7, WINGS, function(rig, _, set)
			-- inclinaison : angle entre la verticale et la normale du bras
			local function incline()
				local normal = (rig.poses.WingR * angles(WINGS.open.arm, 1)).UpVector
				return math.deg(math.acos(math.clamp(normal.Y, -1, 1)))
			end
			-- milieu de plage, pour que les bornes ne jouent pas
			set(0, 0, 0)
			local atRest = incline()
			assert(atRest > 45, "pose ouverte peu inclinée : " .. atRest)
			set(0, 0, 1)
			assert(math.abs(incline() - 30) < 5, "inclinaison en vol : " .. incline())
			local flat = incline()
			set(0, 0, 1.3)
			assert(incline() < flat, "bord d'attaque pas abaissé")
			set(0, 0, 0.7)
			assert(incline() > flat, "bord d'attaque pas relevé")
			set(1, 0, 0)
			local folded = rig.poses.WingR
			set(1, 0, 1)
			assert(rig.poses.WingR:FuzzyEq(folded, 1e-5), "aile repliée déplacée par la mise à plat")
		end)
		local old = { arm = WINGS.arm, hand = WINGS.hand }
		winged(7, old, function(rig)
			assert(rig.flyTilt == 0 and rig.close == nil, "valeurs sans pose ouverte : rien ne doit changer")
		end)
	end)

	test("16 Emberwing et Solarius : profil S7 sans WingR2, profil S8 dès qu'elle existe", function()
		for _, species in { "Emberwing", "Solarius" } do
			local upgrade = DragonProfiles[species].upgrade
			assert(upgrade and upgrade.needs == "WingR2", species .. " : profil S8 absent")
			local _, model = prepare("Nightfang", 7) -- ailes d'un seul tenant
			model:SetAttribute("Species", species)
			local rig = assert(DragonRig.Prepare(model))
			assert(rig.profile == DragonProfiles[species], species .. " : profil S7 remplacé trop tôt")
			assert(not rig.folded and not rig.close and rig.flyTilt == 0, species .. " : réglages S8 sur un ancien modèle")
			local a = Instance.new("Attachment")
			a.Name = "Hinge_WingR2"
			a.Parent = model.PrimaryPart
			assert(DragonRig.Prepare(model).profile == upgrade, species .. " : profil S8 non pris")
			model:Destroy()
		end
	end)

	test("17 ailes en deux segments : animations continues sur l'île et en combat, avec les valeurs de chaque espèce", function()
		-- valeurs du mannequin, puis celles de chaque _rig.json (même avant l'import des modèles)
		local cases = { { "Emberwing", WINGS }, { "Solarius", WINGS } }
		for species, wings in DragonWings do
			table.insert(cases, { species, wings })
		end
		assert(#cases >= 7, "valeurs d'espèces manquantes")
		for _, case in cases do
			local species, wings = case[1], case[2]
			local profile = DragonProfiles[species].upgrade or DragonProfiles[species]
			with(profile, "wings", wings, function()
				local model = mannequin(7)
				model:SetAttribute("Species", species)
				local rig = assert(DragonRig.Prepare(model))
				rig.phase = 0
				assert(rig.profile == profile, species .. " : profil S8 non pris")
				continuous(rig, 0, 52, function(t)
					DragonRig.Island(rig, BASE, SPOT, t)
				end, species .. " île")
				local act = {}
				for name, length in { attack = 0.45, hit = 0.45, faint = 0.7, enter = 0.5, win = 4 } do
					for start = 3, 5, 0.25 do
						continuous(rig, 0, length, function(t)
							table.clear(act)
							act[name] = if name == "win" then t else math.min(t / length, 1)
							battle(rig, start + t, act)
						end, string.format("%s %s (départ %.2f)", species, name, start))
					end
				end
				model:Destroy()
			end)
		end
	end)

	folder:Destroy()
	local waiting = if #WAITING > 0 then "\nEn attente de leur nouveau modèle : " .. table.concat(WAITING, ", ") else ""
	return string.format("%d tests, %d échec(s)\n%s%s", #results, failed, table.concat(results, "\n"), waiting)
end
