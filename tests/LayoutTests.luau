-- Dragon Haven : tests de la mise en page de l'interface (module pur Layout) sur les zones sûres de six
-- appareils. En Play, côté serveur : require(game.ServerStorage.DH_Tests.LayoutTests)()
local StarterPlayer = game:GetService("StarterPlayer")

return function()
	local Layout = require(StarterPlayer.StarterPlayerScripts.DragonHavenClient.Layout)

	local results, failed = {}, 0
	local function test(name, fn)
		local ok, err = pcall(fn)
		failed += ok and 0 or 1
		table.insert(results, (ok and "OK    " or "ECHEC ") .. name .. (ok and "" or " | " .. tostring(err)))
	end
	local function check(cond, what)
		if not cond then
			error(what, 2)
		end
	end

	-- zones sûres relevées dans le simulateur (iPhone 17 en portrait : valeur estimée)
	local DEVICES = {
		{ "Galaxy A06 paysage", 705, 280, "Touch", "phone" },
		{ "iPhone 17 Pro paysage", 750, 323, "Touch", "phone" },
		{ "Galaxy A06 portrait", 359, 660, "Touch", "portrait" },
		{ "iPhone 17 Pro portrait", 402, 750, "Touch", "portrait" },
		{ "iPad 10", 1179, 761, "Touch", "tablet" },
		{ "Ordinateur 1080p", 1920, 1022, "KeyboardAndMouse", "desktop" },
	}

	-- zones des commandes tactiles de Roblox : stick en bas à gauche, saut en bas à droite
	local function controls(w, h)
		local small = h < 500 or w < 500
		local size = small and 74 or 120
		local stick = { x = 0, y = h - size - 30, w = size + 30, h = size + 30 }
		local jump = { x = w - (small and 96 or 180), y = h - (small and 92 or 210), w = small and 70 or 120, h = small and 70 or 120 }
		return stick, jump
	end
	local function overlap(a, b)
		return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
	end

	-- écart entre deux zones à toucher (rectangles côte à côte ou l'un sous l'autre)
	local function spaced(a, b)
		return math.max(b.x - (a.x + a.w), a.x - (b.x + b.w)) >= 8 or math.max(b.y - (a.y + a.h), a.y - (b.y + b.h)) >= 8
	end
	local function touchGrid(rects, maxW, maxH, where)
		for i, r in rects do
			check(r.w >= 44 and r.h >= 44, where .. " : zone " .. i .. " de " .. r.w .. "×" .. r.h)
			check(r.x >= 0 and r.y >= 0 and r.x + r.w <= maxW + 0.5 and r.y + r.h <= maxH + 0.5, where .. " : zone " .. i .. " dépasse")
			for j, o in rects do
				check(i >= j or spaced(r, o), where .. " : moins de 8 px entre " .. i .. " et " .. j)
			end
		end
	end

	for _, d in DEVICES do
		local name, w, h, input, kind = table.unpack(d)
		for _, banner in { false, true } do
			local L = Layout.compute(w, h, input, banner)
			local label = name .. (banner and " (bandeau)" or "")

			test(label .. " : type d'écran et fenêtre entière dans l'écran", function()
				check(L.kind == kind, "type " .. L.kind)
				local pw, ph = L.panelW * L.scale, L.panelH * L.scale
				local top = L.panelY * h - ph / 2
				local bottom = h - (banner and Layout.BANNER_HEIGHT or 0)
				check(pw <= w and top >= 0 and top + ph <= bottom, string.format("fenêtre %d×%d, haut %.0f", pw, ph, top))
			end)

			if kind == "phone" or kind == "portrait" then
				test(label .. " : fenêtre presque plein écran, jamais réduite", function()
					check(L.scale >= 0.85, "échelle " .. L.scale)
					check(L.panelW >= w * 0.95, "largeur " .. L.panelW)
					local free = h - (banner and Layout.BANNER_HEIGHT or 0)
					check(L.panelH >= free * 0.89, "hauteur " .. L.panelH)
					check(L.hideHud and L.stacked, "HUD et lignes")
				end)
			end

			if input == "Touch" then
				test(label .. " : onglets de la boutique (44 px, 8 px d'écart, texte lisible)", function()
					local tabs = Layout.shopTabs(L)
					check(#tabs.rects == 4 and tabs.textSize >= 12, "quatre onglets, texte " .. tabs.textSize)
					if L.split then
						touchGrid(tabs.rects, tabs.width, Layout.sideHeight(L), "colonne")
					else
						touchGrid(tabs.rects, L.panelW - 24, tabs.barHeight, "barre")
					end
				end)

				if L.split then
					test(label .. " : catégories et pages des classements dans la fenêtre", function()
						local side = Layout.leaderboardSide(L)
						local rects = table.clone(side.rects)
						local height = Layout.sideHeight(L)
						if side.pagerY then
							table.insert(rects, { x = 0, y = side.pagerY, w = side.buttonW, h = side.pagerH })
							table.insert(rects, { x = side.width - side.buttonW - 2, y = side.pagerY, w = side.buttonW, h = side.pagerH })
						else
							check(side.pagerH >= 44, "pages dans le contenu : " .. side.pagerH)
						end
						touchGrid(rects, side.width, height, "classements")
						check(L.contentW - side.width - 10 >= 300, "liste trop étroite")
					end)
				end

				if L.compact then
					test(label .. " : textes d'au moins 12 px (compteurs, arène)", function()
						check(L.hud.currency.textSize >= 12 and L.hud.currency.minTextSize >= 12, "compteurs")
						for key, size in Layout.arena(w, h, L.kind, 3).text do
							check(size >= 12, key .. " : " .. size)
						end
					end)
				end

				test(label .. " : HUD hors de la zone du stick dynamique et du saut", function()
					local stick = { x = 0, y = h / 2, w = w / 2, h = h / 2 } -- moitié basse gauche
					local _, jump = controls(w, h)
					for partName, r in { monnaies = L.hud.currency.rect, niveau = L.hud.level.rect, voyage = L.hud.travel.rect, menus = L.hud.grid.rect } do
						check(not overlap(r, stick), partName .. " dans la zone du stick")
						check(not overlap(r, jump), partName .. " sous le saut")
					end
				end)

				test(label .. " : HUD à l'écran, sans chevauchement, hors stick et saut", function()
					local hud = L.hud
					local parts = { monnaies = hud.currency.rect, niveau = hud.level.rect, voyage = hud.travel.rect, menus = hud.grid.rect }
					local stick, jump = controls(w, h)
					for partName, r in parts do
						check(r.x >= 0 and r.y >= 0 and r.x + r.w <= w and r.y + r.h <= h, partName .. " sort de l'écran")
						check(not overlap(r, jump), partName .. " sous le bouton de saut")
						check(not overlap(r, stick), partName .. " sous le stick")
						for otherName, o in parts do
							check(partName == otherName or not overlap(r, o), partName .. " chevauche " .. otherName)
							check(partName == otherName or spaced(r, o), partName .. " à moins de 8 px de " .. otherName)
						end
					end
					check(hud.currency.pillH >= Layout.MIN_TOUCH and hud.grid.cell >= Layout.MIN_TOUCH, "zones à toucher")
					check(hud.level.rect.h >= Layout.MIN_TOUCH and hud.travel.rect.h >= Layout.MIN_TOUCH, "niveau et voyage")
					-- collée au bord droit, centre dans la moitié droite (en portrait, 3 colonnes dépassent un peu le milieu)
					local grid = hud.grid.rect
					check(hud.grid.corner and grid.x + grid.w / 2 > w / 2 and grid.x + grid.w >= w - 16 and grid.y < h / 3, "menus en haut à droite")
					check(L.minButton >= Layout.MIN_TOUCH, "bouton minimal")
				end)
			end
		end
	end

	test("Téléphone en paysage : listes sur 2 colonnes et fiches en 2 colonnes", function()
		for _, size in { { 705, 280 }, { 750, 323 } } do
			local L = Layout.compute(size[1], size[2], "Touch")
			check(L.columns == 2 and L.split, "colonnes")
		end
		local p = Layout.compute(359, 660, "Touch")
		check(p.columns == 1 and not p.split and p.stacked, "portrait")
	end)

	test("Ordinateur : fenêtre et HUD inchangés", function()
		local L = Layout.compute(1920, 1022, "KeyboardAndMouse")
		check(L.scale == 1 and L.panelW == 580 and L.panelH == 600 and L.header == 62, "fenêtre")
		check(math.abs(L.panelY - 0.55) < 1e-6, "position")
		check(L.hud.currency.middle and not L.hud.grid.corner and L.hud.currency.scale == 1, "colonne de gauche")
		check(L.hud.travel.rect.y == 66 and L.minButton == 0 and not L.stacked and not L.hideHud, "voyage et briques")
		-- petite fenêtre : mêmes réductions qu'avant
		local s = Layout.compute(800, 450, "KeyboardAndMouse")
		check(s.kind == "desktop" and math.abs(s.scale - 0.75) < 1e-6, "petite fenêtre")
		check(math.abs(s.panelY - 0.52) < 1e-6, "petite fenêtre : position")
	end)

	test("Arène sur téléphone : équipes, coups et RUN à l'écran, sans chevauchement", function()
		for _, d in DEVICES do
			local w, h, kind = d[2], d[3], d[5]
			if kind == "phone" or kind == "portrait" then
				for _, fighters in { 3, 4 } do
					local a = Layout.arena(w, h, kind, fighters)
					local where = d[1] .. " (" .. fighters .. " dragons)"
					touchGrid({ a.moves, a.run }, w, h, where .. " coups et RUN")
					check(a.moveW >= 44 and a.moveH >= 44 and a.autoW >= 44, where .. " : cartes de coup")
					local parts = { a.teams[1], a.teams[2], a.moves, a.run, a.log }
					for i, r in parts do
						check(r.x >= 0 and r.y >= 0 and r.x + r.w <= w and r.y + r.h <= h, where .. " : bloc " .. i .. " dépasse")
						for j, o in parts do
							check(i >= j or not overlap(r, o), where .. " : blocs " .. i .. " et " .. j)
						end
					end
				end
			end
		end
	end)

	test("Carte d'objectif : à l'écran, hors HUD, stick, saut et messages ; jamais sur un menu", function()
		local all = table.clone(DEVICES)
		table.insert(all, { "Petite fenêtre", 800, 450, "KeyboardAndMouse", "desktop" })
		for _, d in all do
			local name, w, h, input = d[1], d[2], d[3], d[4]
			for _, banner in { false, true } do
				local L = Layout.compute(w, h, input, banner)
				local free = h - (banner and Layout.BANNER_HEIGHT or 0)
				local stick, jump = controls(w, h)
				local half = { x = 0, y = h / 2, w = w / 2, h = h / 2 }
				for part, r in { carte = L.goal, pastille = L.goalPill } do
					local where = name .. (banner and " (bandeau) " or " ") .. part
					check(r.x >= 0 and r.y >= 0 and r.x + r.w <= w and r.y + r.h <= free, where .. " sort de l'écran")
					check(r.w >= Layout.MIN_TOUCH and r.h >= Layout.MIN_TOUCH, where .. " trop petite")
					for hudName, o in { monnaies = L.hud.currency.rect, niveau = L.hud.level.rect, voyage = L.hud.travel.rect, menus = L.hud.grid.rect } do
						-- petite fenêtre d'ordinateur : la colonne de gauche n'est pas centrée dans ce rectangle
						check(not overlap(r, o), where .. " sur " .. hudName)
					end
					if input == "Touch" then
						check(not overlap(r, jump), where .. " sous le saut")
						check(not overlap(r, stick) and not overlap(r, half), where .. " sur le stick")
					else
						check(r.y >= free / 2, where .. " sous la liste des joueurs")
					end
					-- message d'une ligne (46) ou replié (64), à partir de son point d'ancrage
					local top = L.toast.y - 64 * L.toast.anchorY
					check(r.y >= top + 64 or r.y + r.h <= top, where .. " sur les messages")
				end
				if not L.goal.behindMenu then
					local pw, ph = L.panelW * L.scale, L.panelH * L.scale
					local window = { x = w * L.panelX - pw / 2, y = h * L.panelY - ph / 2, w = pw, h = ph }
					check(not overlap(L.goal, window), name .. " : carte sur la fenêtre")
				end
				check(not L.compact or L.goal.behindMenu, name .. " : visible derrière un menu sur téléphone")
			end
		end
		check(not Layout.compute(1920, 1022, "KeyboardAndMouse").goal.behindMenu, "ordinateur : carte visible avec un menu")
	end)

	test("Bouton des réglages : 44 px, à l'écran, hors HUD, carte, stick, saut et messages", function()
		local all = table.clone(DEVICES)
		table.insert(all, { "Petite fenêtre", 800, 450, "KeyboardAndMouse", "desktop" })
		for _, d in all do
			local name, w, h, input = d[1], d[2], d[3], d[4]
			for _, banner in { false, true } do
				local L = Layout.compute(w, h, input, banner)
				local free = h - (banner and Layout.BANNER_HEIGHT or 0)
				local r = L.settings
				local where = name .. (banner and " (bandeau)" or "")
				check(r.w >= Layout.MIN_TOUCH and r.h >= Layout.MIN_TOUCH, where .. " : trop petit")
				check(r.x >= 0 and r.y >= 0 and r.x + r.w <= w and r.y + r.h <= free, where .. " : sort de l'écran")
				local others = { carte = L.goal, pastille = L.goalPill }
				-- sur ordinateur, la colonne de gauche est centrée : son rectangle n'est pas sa place réelle
				if L.kind ~= "desktop" then
					others.monnaies, others.menus = L.hud.currency.rect, L.hud.grid.rect
					others.niveau, others.voyage = L.hud.level.rect, L.hud.travel.rect
				end
				for otherName, o in others do
					check(not overlap(r, o) and spaced(r, o), where .. " : trop près de " .. otherName)
				end
				if input == "Touch" then
					local stick, jump = controls(w, h)
					local half = { x = 0, y = h / 2, w = w / 2, h = h / 2 }
					check(not overlap(r, stick) and not overlap(r, half), where .. " : sur le stick")
					check(not overlap(r, jump), where .. " : sous le saut")
				end
				local top = L.toast.y - 64 * L.toast.anchorY
				check(r.y >= top + 64 or r.y + r.h <= top, where .. " : sur les messages")
			end
		end
	end)

	test("Les notifications ne tombent jamais sur la barre de voyage", function()
		for _, d in DEVICES do
			local L = Layout.compute(d[2], d[3], d[4])
			local travel = L.hud.travel.rect
			local top = L.toast.y - 46 * L.toast.anchorY
			check(top >= travel.y + travel.h or top + 46 <= travel.y, d[1])
		end
	end)

	return string.format("%d tests, %d échec(s)\n%s", #results, failed, table.concat(results, "\n"))
end
