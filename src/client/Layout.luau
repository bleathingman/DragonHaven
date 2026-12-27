-- Dragon Haven : mise en page de l'interface selon l'écran. Module pur (aucune instance, aucun service),
-- testé par tests/LayoutTests.luau. Toutes les tailles sont en pixels de la zone sûre (celle du ScreenGui :
-- hors encoche et hors barre de Roblox).
--   compute(largeur, hauteur, entrée, bandeau) ; entrée = "Touch" | "Gamepad" | "KeyboardAndMouse"
-- kind : "desktop" (inchangé), "tablet", "phone" (paysage), "portrait" (étroit et haut)
local Layout = {}

Layout.BANNER_HEIGHT = 30 -- bandeau « progression non sauvegardée »
Layout.MIN_TOUCH = 44 -- zone à toucher la plus petite
Layout.GAP = 8 -- écart entre deux zones à toucher
Layout.MIN_TEXT = 12 -- texte le plus petit à l'écran

local function rect(x, y, w, h)
	return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h) }
end

local function kindOf(w, h, input)
	if w < 560 and h > w then
		return "portrait"
	elseif h < 500 and input ~= "KeyboardAndMouse" then
		return "phone"
	elseif input == "Touch" then
		return "tablet"
	end
	return "desktop"
end

local function panelFor(L, w, h, free)
	if L.kind == "phone" or L.kind == "portrait" then
		-- presque tout l'écran, sans réduction : les tailles des briques sont des pixels à l'écran
		L.scale = 1
		L.panelW = math.floor(w * 0.96)
		L.panelH = math.floor(free * (L.kind == "phone" and 0.94 or 0.9))
		L.panelX, L.panelY = 0.5, (free / 2) / h
		L.header = 48
		return
	end
	-- ordinateur et tablette : fenêtre dessinée pour 600 px de haut et 480 px de large, réduite en dessous
	local fit = math.clamp(math.min(h / 600, w / 480), 0.6, 1)
	local small = fit < 1
	L.scale = fit
	L.panelW = math.floor(math.min(580, w * (small and 0.94 / fit or 0.9)))
	L.panelH = math.floor(math.min(600, free * (small and 0.92 / fit or 0.74)))
	L.panelX, L.panelY = 0.5, (small and 0.52 or 0.55) * free / h
	L.header = 62
end

local function hudFor(L, w, h)
	local hud = {}
	L.hud = hud
	local fit = L.scale
	if L.kind == "phone" or L.kind == "portrait" then
		-- monnaies en ligne en haut à gauche : le bas gauche reste au joystick
		local pillW = math.min(100, math.floor((w - 32) / 3))
		-- le montant rétrécit s'il déborde (« 999.9k »), sans passer sous MIN_TEXT
		hud.currency = { row = true, middle = false, scale = 1, rect = rect(8, 0, pillW * 3 + 16, 44), pillW = pillW, pillH = 44, gap = 8,
			textSize = 18, minTextSize = Layout.MIN_TEXT, plus = true }
		local cell = 60
		local gridW, gridH = cell * 3 + 16, cell * 2 + 8
		if L.kind == "phone" then
			hud.grid = { corner = true, cell = cell, gap = 8, scale = 1, rect = rect(w - 8 - gridW, 0, gridW, gridH) }
			hud.level = { scale = 1, rect = rect(8, 52, 200, 44) }
			local left, right = 216, w - 16 - gridW
			local travelW = math.min(270, right - left)
			hud.travel = { scale = 1, compact = true, rect = rect((left + right - travelW) / 2, 52, travelW, 44) }
		else
			hud.level = { scale = 1, rect = rect((w - 260) / 2, 52, 260, 44) }
			hud.travel = { scale = 1, compact = true, rect = rect(8, 104, w - 16, 44) }
			hud.grid = { corner = true, cell = cell, gap = 8, scale = 1, rect = rect(w - 8 - gridW, 156, gridW, gridH) }
		end
		return
	end
	local scale = math.clamp(math.min((h - 12) / 440, w / 480), 0.5, 1)
	local travelScale = math.max(fit, 0.8) -- boutons encore assez grands pour le doigt
	hud.level = { scale = fit, rect = rect((w - 290 * fit) / 2, 8, 290 * fit, 50 * fit) }
	hud.travel = { scale = travelScale, compact = false, rect = rect((w - 360 * travelScale) / 2, 16 + 50 * fit, 360 * travelScale, 44 * travelScale) }
	if L.kind == "tablet" then
		-- menus en haut à droite, monnaies en haut à gauche : ni joystick ni bouton de saut
		local cell = w < 900 and 72 or 82
		local gridW = cell * 3 + 20
		hud.currency = { row = false, middle = false, scale = 1, rect = rect(14, 8, 180, 160), pillW = 180, pillH = 48, gap = 8, textSize = 22, plus = true }
		hud.grid = { corner = true, cell = cell, gap = 10, scale = 1, rect = rect(w - 14 - gridW, 8, gridW, cell * 2 + 10) }
		return
	end
	-- ordinateur (et manette) : colonne de gauche centrée, comme avant
	hud.currency = { row = false, middle = true, scale = scale, rect = rect(14, 0, 180 * scale, 158 * scale), pillW = 180, pillH = 46, gap = 10, textSize = 22, plus = false }
	hud.grid = { corner = false, cell = 82, gap = 10, scale = 1, rect = rect(14, 0, 174 * scale, 266 * scale) }
end

local function toastFor(L, w, h, free)
	if L.kind == "phone" then
		L.toast = { anchorY = 1, y = free - 6 } -- en bas, entre le joystick et le saut
	elseif L.kind == "portrait" then
		L.toast = { anchorY = 1, y = free - 140 }
	else
		-- sous la barre de voyage : jamais sur le bouton Visit
		local travel = L.hud.travel.rect
		L.toast = { anchorY = 0, y = travel.y + travel.h + 8 }
	end
end

----------------------------------------------------------------------
-- Carte d'objectif
----------------------------------------------------------------------

-- L.goal : la carte (style "wide", "slim" en paysage bas, "tall" en portrait) ; L.goalPill : repliée.
-- behindMenu : elle se cache quand un menu est ouvert.
local function goalFor(L, w, h, free)
	local grid = L.hud.grid.rect
	local at, style
	if L.kind == "phone" then
		-- sous les menus, au-dessus du bouton de saut
		at, style = rect(w - 8 - 240, grid.y + grid.h + Layout.GAP, 240, Layout.MIN_TOUCH), "slim"
	elseif L.kind == "portrait" then
		-- à gauche des menus : plus bas, on tomberait sur le stick
		at, style = rect(8, grid.y, w - 24 - grid.w, 144), "tall" -- trois lignes de texte
	elseif L.kind == "tablet" then
		at, style = rect(w - 14 - 280, grid.y + grid.h + 12, 280, 96), "wide"
	else
		-- en bas à droite : la liste des joueurs de Roblox occupe le haut
		at, style = rect(w - 14 - 280, free - 14 - 96, 280, 96), "wide"
	end
	local x = style == "tall" and at.x or at.x + at.w - 48
	local y = L.kind == "desktop" and at.y + at.h - 48 or at.y
	L.goalPill = rect(x, y, 48, math.min(48, at.h)) -- jamais plus haute que la carte
	local half = L.panelW * L.scale / 2 + 16 -- le X dépasse du coin de la fenêtre
	local middleX, middleY = w * L.panelX, h * L.panelY
	local tall = L.panelH * L.scale / 2 + 16
	local covered = at.x < middleX + half and at.x + at.w > middleX - half and at.y < middleY + tall and at.y + at.h > middleY - tall
	at.style, at.behindMenu = style, L.hideHud or covered
	L.goal = at
end

-- Bouton des réglages : une petite place libre, hors HUD, carte d'objectif, messages, stick et saut
local function settingsFor(L, w, free)
	local x, y
	if L.kind == "phone" then
		x, y = L.hud.currency.rect.x + L.hud.currency.rect.w + Layout.GAP, 0 -- à droite des monnaies
	elseif L.kind == "portrait" then
		x, y = w - 8 - Layout.MIN_TOUCH, L.hud.grid.rect.y + L.hud.grid.rect.h + Layout.GAP -- sous les menus
	elseif L.kind == "tablet" then
		x, y = 14, L.toast.y + 64 + Layout.GAP -- sous les monnaies et la ligne des messages
	else
		x, y = L.goal.x - Layout.GAP - Layout.MIN_TOUCH, free - 14 - Layout.MIN_TOUCH -- à gauche de la carte
	end
	L.settings = rect(x, y, Layout.MIN_TOUCH, Layout.MIN_TOUCH)
end

----------------------------------------------------------------------
-- Boutique et classements
----------------------------------------------------------------------

-- Hauteur d'une colonne fixe à gauche du contenu (voir MenuKit.useSide)
function Layout.sideHeight(L)
	return L.panelH - L.header - 12
end

-- Onglets de la boutique, en pixels dans leur parent. Paysage (split) : colonne à gauche, les 4 l'un sous
-- l'autre, ou en 2 x 2 si la hauteur ne permet pas 44 px. Sinon : barre fixe sous les soldes.
function Layout.shopTabs(L)
	local tabs = { rects = {}, textSize = 17 }
	local gap = L.touch and Layout.GAP or 6
	if L.split then
		local height = Layout.sideHeight(L)
		local stacked = math.floor((height - 3 * Layout.GAP) / 4)
		if stacked >= Layout.MIN_TOUCH then
			tabs.width, tabs.textSize = 128, 16
			for i = 1, 4 do
				tabs.rects[i] = rect(0, (i - 1) * (stacked + Layout.GAP), 126, stacked)
			end
		else
			tabs.width, tabs.textSize = 172, 15
			local cell = math.floor((height - Layout.GAP) / 2)
			for i = 1, 4 do
				tabs.rects[i] = rect((i - 1) % 2 * 89, math.floor((i - 1) / 2) * (cell + Layout.GAP), 81, cell)
			end
		end
		return tabs
	end
	local width = L.panelW - 24
	if L.kind == "portrait" then
		local cell = (width - Layout.GAP) / 2
		tabs.barHeight = 142
		for i = 1, 4 do
			tabs.rects[i] = rect((i - 1) % 2 * (cell + Layout.GAP), 40 + math.floor((i - 1) / 2) * 54, cell, 46)
		end
	else
		tabs.barHeight = 98
		for i = 1, 4 do
			tabs.rects[i] = rect((i - 1) * width / 4 + 2, 46, width / 4 - gap, 46)
		end
	end
	return tabs
end

-- Classements sur téléphone en paysage : catégories dans la colonne, pages dessous si elles tiennent
-- (sinon pagerY = nil et elles passent dans le contenu qui défile)
function Layout.leaderboardSide(L)
	local side = { width = 140, rects = {}, pagerH = Layout.MIN_TOUCH, buttonW = 46 }
	for i = 1, 3 do
		side.rects[i] = rect(0, (i - 1) * (Layout.MIN_TOUCH + Layout.GAP), 138, Layout.MIN_TOUCH)
	end
	local pagerY = 3 * (Layout.MIN_TOUCH + Layout.GAP)
	if pagerY + side.pagerH <= Layout.sideHeight(L) then
		side.pagerY = pagerY
	end
	return side
end

----------------------------------------------------------------------
-- Arène sur téléphone (ordinateur et tablette gardent leur mise en page)
----------------------------------------------------------------------

-- w, h : zone sûre ; kind : "phone" ou "portrait" ; fighters : dragons dans la plus grande équipe
function Layout.arena(w, h, kind, fighters)
	local portrait = kind == "portrait"
	local tight = not portrait and fighters > 3
	local a = {
		text = { name = 13, hp = 12, turn = 13, log = 13, move = 14, damage = 12, badge = 12, auto = 12, run = 18 },
		tight = tight,
		cardH = tight and 34 or 40,
		teamW = portrait and math.floor((w - 18) / 2) or 150,
		moveW = portrait and math.floor((w - 36) / 2) or math.clamp(math.floor((w - 232) / 3), 120, 180),
		moveH = portrait and 64 or 68,
		autoW = 64,
		logBottom = portrait and 216 or 98, -- du bas de l'écran au bas du texte de déroulement
		movesBottom = portrait and 60 or 4,
		movesShift = portrait and 0 or -52, -- décalage du centre : la place du bouton RUN
	}
	if portrait then
		a.autoW = a.moveW
	end
	local teamY = portrait and 72 or 4
	local teamH = 6 + 22 + fighters * (a.cardH + 4) + 6
	a.teamY = teamY
	a.teams = { rect(6, teamY, a.teamW, teamH), rect(w - 6 - a.teamW, teamY, a.teamW, teamH) }
	-- barre des coups : 3 coups au plus, puis Auto
	local movesW = portrait and w - 12 or 3 * a.moveW + a.autoW + 3 * Layout.GAP + 16
	local movesH = portrait and 2 * a.moveH + Layout.GAP + 16 or a.moveH + 16
	a.moves = rect((w - movesW) / 2 + a.movesShift, h - a.movesBottom - movesH, movesW, movesH)
	a.run = portrait and rect((w - 150) / 2, h - 52, 150, 48) or rect(w - 98, h - 72, 92, 68)
	a.log = rect(a.teamW + 12, h - a.logBottom - 24, w - 2 * (a.teamW + 12), 24)
	if portrait then
		a.log = rect(6, h - a.logBottom - 24, w - 12, 24)
	end
	return a
end

function Layout.compute(w, h, input, banner)
	local L = { kind = kindOf(w, h, input), touch = input == "Touch", gamepad = input == "Gamepad" }
	local compact = L.kind == "phone" or L.kind == "portrait"
	local free = h - (banner and Layout.BANNER_HEIGHT or 0) -- hauteur laissée par le bandeau
	panelFor(L, w, h, free)
	L.compact = compact -- téléphone : tailles pensées pour le doigt
	L.stacked = compact -- lignes en cartes à deux niveaux (texte, puis boutons)
	L.split = L.kind == "phone" -- fiches : aperçu fixe à gauche, texte et boutons à droite
	L.contentW = L.panelW - 24
	L.contentH = L.panelH - L.header - (compact and 12 or 24)
	L.columns = (L.kind == "phone" and L.contentW >= 520) and 2 or 1
	L.hideHud = compact -- HUD caché derrière un menu ouvert
	L.minButton = (L.touch or compact) and 46 or 0
	hudFor(L, w, h)
	goalFor(L, w, h, free)
	toastFor(L, w, h, free)
	settingsFor(L, w, free)
	-- étiquettes du monde : plus petites et visibles de moins loin sur les petits écrans
	L.labelScale = L.kind == "desktop" and 1 or math.clamp(math.min(w, h) / 800, 0.55, 1)
	L.labelRange = compact and 0.75 or 1
	return L
end

return Layout
