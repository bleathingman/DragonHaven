-- Dragon Haven : parcours du nouveau joueur. Carte d'objectif du HUD, « Go » (bon menu ou flèche vers un
-- bâtiment), avis « prêt », pastilles des menus et avertissement « pas de place pour ce dragon ».
-- Rien n'est décidé ni enregistré ici : tout se déduit de l'état reçu (Goals, EggHome, ReadyNews).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local Grid = require(Shared:WaitForChild("Grid"))
local Goals = require(Shared:WaitForChild("Goals"))
local EggHome = require(Shared:WaitForChild("EggHome"))
local ReadyNews = require(Shared:WaitForChild("ReadyNews"))
local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local MenuKit = require(script.Parent:WaitForChild("MenuKit"))
local Arena = require(script.Parent:WaitForChild("Arena"))
local Hatch = require(script.Parent:WaitForChild("Hatch"))
local Placement = require(script.Parent:WaitForChild("Placement"))
local VisitView = require(script.Parent:WaitForChild("VisitView"))
local BuildView = require(script.Parent:WaitForChild("BuildView"))
local BattleView = require(script.Parent:WaitForChild("BattleView"))
local SanctuaryView = require(script.Parent:WaitForChild("SanctuaryView"))
local FarmView = require(script.Parent:WaitForChild("FarmView"))

local GuideView = {}

local player = Players.LocalPlayer
local C, D = UI.C, UI.D
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline

local FRONT = CFrame.new(0, 0, -11) -- devant le bâtiment, là où PlotService met ses invites (« Collect gold »)
local ARRIVE = 12 -- studs de ce point : l'invite, visible à 16, est déjà là
local ARROW_TIME = 30 -- secondes avant que la flèche s'efface d'elle-même

local kit -- briques du script principal
local badges -- { dragons = fn(n), build = fn(n) } : pastilles des boutons de menu

local target, rank, total -- objectif d'après le dernier état
local shown, shownRank, shownTotal -- objectif affiché (reste le temps de la coche)
local celebrating = false
local collapsed = false -- choix du joueur, jusqu'à la fin de la session
local card -- instances de la carte, refaites quand le type d'écran change
local placedFor -- mise en page pour laquelle la carte est faite
local goalData, goalClock -- état et situation horaire du dernier calcul
local newsMemory, pendingNews = {}, {} -- nouvelles « prêt » en attente, montrées une à une
local showingNews = false

----------------------------------------------------------------------
-- Flèche et tracé au sol : une seule paire, côté client, réutilisée
----------------------------------------------------------------------

local arrow -- { folder, foot, target, from, to, icon, board }
local heading -- { goal, till, connection }

local function buildArrow()
	local folder = new("Folder", { Name = "DH_Guide" })
	local function anchor(name)
		return new("Part", {
			Name = name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			CastShadow = false, Transparency = 1, Size = Vector3.one, Parent = folder,
		})
	end
	local foot, spot = anchor("Foot"), anchor("Target")
	local from = new("Attachment", { Parent = foot })
	local to = new("Attachment", { Parent = spot })
	new("Beam", {
		Attachment0 = from, Attachment1 = to, Width0 = 2.2, Width1 = 2.2, FaceCamera = false, Segments = 1,
		Color = ColorSequence.new(D.gold), LightEmission = 0.4, LightInfluence = 0,
		-- discret sous les pieds, franc à l'arrivée : on lit le sens
		Transparency = NumberSequence.new(0.6, 0.1),
		Parent = foot,
	})
	local board = new("BillboardGui", {
		Size = UDim2.fromOffset(64, 100), AlwaysOnTop = true, LightInfluence = 0, Parent = spot,
	})
	local badge = new("Frame", {
		Size = UDim2.fromOffset(58, 58), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.white, Parent = board,
	}, { corner(29), outline(4, D.edge), UI.gradient(D.gold, C.orange) })
	local icon = label({ Size = UDim2.fromScale(1, 1), TextSize = 30, Text = "", Parent = badge })
	label({ Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 40), Text = "⬇️", TextSize = 36, Parent = board })
	arrow = { folder = folder, foot = foot, target = spot, from = from, to = to, icon = icon, board = board }
end

local function stopArrow()
	if heading then
		heading.connection:Disconnect()
		heading = nil
		arrow.folder.Parent = nil
	end
end

-- Devant l'habitat : on dit quoi faire (la flèche n'a plus rien à montrer)
local function arrived(buildingId)
	local data = kit.getState()
	local gold = data.buildings[buildingId] and Config.HabitatGold(data, buildingId, kit.now()) or 0
	UI.showToast(gold >= 1 and "Here it is! Collect your gold 💰" or "Here it is! Your dragons are earning gold ⏳", "ok")
end

local function buildingCFrame(id)
	local plots = workspace:FindFirstChild("DragonHaven") and workspace.DragonHaven:FindFirstChild("Plots")
	local b = kit.getState().buildings[id]
	for _, plot in ipairs(plots and plots:GetChildren() or {}) do
		local origin = plot:GetAttribute("OwnerUserId") == player.UserId and Grid.PlotOrigin(plot)
		if origin and b then
			return origin * Grid.LocalCFrame(b.kind, b.x, b.z, b.rot)
		end
	end
	return nil
end

local function pointAt(buildingId, goal)
	stopArrow()
	-- rien sur l'île d'un autre : on rentre d'abord
	if not VisitView.EnsureHome() then
		return
	end
	if not arrow then
		buildArrow()
	end
	local function update()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local cf = buildingCFrame(buildingId) -- relu : déplacé ou vendu depuis le « Go »
		if not cf or os.clock() > heading.till or not VisitView.IsHome() then
			stopArrow()
			return
		end
		if not (root and humanoid) then
			return
		end
		local position = (cf * FRONT).Position
		local flat = (position - root.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude <= ARRIVE then
			stopArrow()
			arrived(buildingId)
			return
		end
		local start = root.Position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight - 0.3, 0)
		local finish = position - flat.Unit * (ARRIVE - 6) + Vector3.new(0, 0.4, 0) -- s'arrête devant le bâtiment
		local along = (finish - start).Unit
		-- ruban à plat : l'axe des attachments suit le tracé, leur « haut » reste horizontal
		local rotation = CFrame.fromMatrix(Vector3.zero, along, along:Cross(Vector3.yAxis).Unit)
		arrow.foot.CFrame = rotation + start
		arrow.target.CFrame = CFrame.new(finish)
		arrow.from.CFrame = CFrame.identity
		arrow.to.CFrame = rotation
		arrow.board.StudsOffsetWorldSpace = cf.Position - finish + Vector3.new(0, 20 + math.sin(os.clock() * 4) * 1.5, 0)
	end
	arrow.icon.Text = goal and goal.icon or "💰"
	heading = { goal = goal and goal.id, till = os.clock() + ARROW_TIME }
	heading.connection = RunService.PreRender:Connect(update)
	arrow.folder.Parent = workspace
	update()
end

----------------------------------------------------------------------
-- « Go » : mène à la destination décrite par Goals (ou ReadyNews)
----------------------------------------------------------------------

function GuideView.Go(go, goal)
	Placement.Stop()
	stopArrow()
	if go.menu == "world" then
		kit.closeView()
		pointAt(go.building, goal)
	elseif go.menu == "farm" then
		kit.openBuilding(go.building)
		MenuKit.reveal({ "ready", "growing", "food" })
	elseif go.menu == "build" and go.kind == "expand" then
		kit.openShop("buildings") -- les terrains s'achètent à la boutique
		MenuKit.reveal({ "land" })
	elseif go.menu == "build" then
		BuildView.Open()
		if go.kind == "farm" then
			MenuKit.reveal({ "farm" })
		elseif go.element then
			MenuKit.reveal({ "habitat:" .. go.element })
		end
	elseif go.menu == "shop" then
		kit.openShop(go.tab)
		MenuKit.reveal({ "egg:" .. tostring(go.species) })
	elseif go.menu == "hatchery" then
		kit.openHatchery()
		MenuKit.reveal({ "egg:" .. tostring(go.egg) })
	elseif go.menu == "dragon" then
		FarmView.OpenFeed(go.dragon)
		MenuKit.reveal({ "feed" })
	elseif go.menu == "battle" then
		BattleView.Open()
		MenuKit.reveal({ "fight" })
	elseif go.menu == "sanctuary" then
		SanctuaryView.Open()
	end
end

----------------------------------------------------------------------
-- Carte d'objectif
----------------------------------------------------------------------

local goKeys -- InputContext de la manette (croix haut = « Go »)

local function press()
	if shown and target and not celebrating then
		GuideView.Go(target.go, target)
	end
end

local function fitText(props, max)
	props.TextScaled = true
	local lbl = label(props)
	new("UITextSizeConstraint", { MaxTextSize = max, MinTextSize = 12, Parent = lbl })
	return lbl
end

local function roundIcon(parent, size, position)
	local circle = new("Frame", {
		Position = position, Size = UDim2.fromOffset(size, size), BackgroundColor3 = C.white, Parent = parent,
	}, { corner(size), outline(3, D.edge), UI.gradient(D.headerTop, D.headerBottom) })
	return label({ Size = UDim2.fromScale(1, 1), Text = "", TextSize = math.floor(size * 0.58), Parent = circle })
end

local function paint()
	if not (card and shown) then
		return
	end
	card.icon.Text, card.pillIcon.Text = shown.icon, shown.icon
	card.text.Text = shown.text
	card.count.Text = shownRank .. " / " .. shownTotal
	card.pillCount.Text = shownRank .. "/" .. shownTotal
end

local function buildCard(L)
	if card then
		card.root:Destroy()
	end
	local at, style = L.goal, L.goal.style
	local root = new("Frame", {
		Name = "DH_Goal", Position = UDim2.fromOffset(at.x, at.y), Size = UDim2.fromOffset(at.w, at.h),
		BackgroundTransparency = 1, Visible = false, ZIndex = 4, Parent = UI.gui,
	})
	-- toucher la carte la replie en pastille
	local body = new("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = D.panel, BackgroundTransparency = 0.08, AutoButtonColor = false,
		Selectable = false, Text = "", Parent = root,
	}, { corner(style == "slim" and 12 or 16), outline(3, D.edge) })

	local icon, count, text, goAt, goSize
	local left = Enum.TextXAlignment.Left
	if style == "slim" then
		icon = roundIcon(body, 30, UDim2.fromOffset(6, 7))
		count = { Position = UDim2.fromOffset(42, 2), Size = UDim2.new(1, -100, 0, 12) }
		text = { Position = UDim2.fromOffset(42, 15), Size = UDim2.new(1, -100, 0, 27) }
		goSize, goAt = UDim2.fromOffset(50, at.h), UDim2.new(1, -50, 0, 0)
	elseif style == "tall" then
		icon = roundIcon(body, 30, UDim2.fromOffset(8, 7))
		count = { Position = UDim2.fromOffset(44, 7), Size = UDim2.new(1, -50, 0, 30) }
		text = { Position = UDim2.fromOffset(6, 40), Size = UDim2.new(1, -12, 0, 50) }
		goSize, goAt = UDim2.new(1, -16, 0, 44), UDim2.new(0, 8, 1, -50)
	else
		icon = roundIcon(body, 48, UDim2.new(0, 10, 0.5, -24))
		count = { Position = UDim2.fromOffset(68, 9), Size = UDim2.new(1, -144, 0, 18) }
		text = { Position = UDim2.fromOffset(68, 29), Size = UDim2.new(1, -144, 1, -36) }
		goSize, goAt = UDim2.fromOffset(62, 52), UDim2.new(1, -72, 0.5, -26)
	end
	count.Text, count.Font, count.TextColor3, count.TextXAlignment, count.Stroke = "", UI.TITLE_FONT, D.gold, left, 2
	count.Parent = body
	local countLabel = fitText(count, 16)
	text.Text, text.TextWrapped, text.TextXAlignment, text.Stroke, text.Parent = "", true, left, 1.5, body
	local textLabel = fitText(text, style == "wide" and 17 or 14)

	local go = UI.makeButton(root, { text = "Go", textSize = style == "slim" and 19 or 22, size = goSize, onClick = press })
	go.Position, go.ZIndex = goAt, 2
	-- manette : le bouton de la croix qui fait « Go »
	local glyph = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 2, 0, 2), Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1, Image = UserInputService:GetImageForKeyCode(Enum.KeyCode.DPadUp), ZIndex = 3, Parent = go,
	})

	local pill = new("TextButton", {
		Position = UDim2.fromOffset(L.goalPill.x - at.x, L.goalPill.y - at.y),
		Size = UDim2.fromOffset(L.goalPill.w, L.goalPill.h),
		BackgroundColor3 = D.panel, AutoButtonColor = false, Text = "", Parent = root,
	}, { corner(24), outline(3, D.gold) })
	UI.bounce(pill)
	local pillIcon = label({ Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, 28), Text = "", TextSize = 22, Parent = pill })
	local pillCount = label({ Position = UDim2.new(0, 0, 1, -18), Size = UDim2.new(1, 0, 0, 14), Text = "", TextSize = 12, Stroke = 1.5, Parent = pill })

	card = {
		root = root, body = body, go = go, glyph = glyph, pill = pill,
		icon = icon, pillIcon = pillIcon, count = countLabel, pillCount = pillCount, text = textLabel,
	}
	local function fold(value)
		collapsed = value
		body.Visible, go.Visible, pill.Visible = not value, not value, value
	end
	body.Activated:Connect(function()
		fold(true)
	end)
	pill.Activated:Connect(function()
		fold(false)
	end)
	fold(collapsed)
	paint()
end

-- Vrai si l'objectif est rempli (et non retiré parce que le joueur connaît désormais le jeu)
local function fulfilled(id)
	for _, goal in ipairs(Goals.List) do
		if goal.id == id then
			return goal.done(kit.getState())
		end
	end
	return false
end

-- Coche et petite gerbe d'étoiles par-dessus la carte (ou la pastille)
local function celebrate()
	celebrating = true
	local host = collapsed and card.pill or card.body
	card.go.Visible = false
	local done = new("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, ZIndex = 5, Parent = host,
	}, { corner(collapsed and 24 or 14), UI.gradient(D.limeTop, D.limeBottom) })
	local word = label({
		Size = UDim2.fromScale(1, 1), Text = collapsed and "✅" or "✅ Done!", Font = UI.TITLE_FONT,
		TextSize = 24, Stroke = 3, ZIndex = 6, Parent = done,
	})
	local scale = new("UIScale", { Scale = 0.3, Parent = word })
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	for i = 1, 6 do
		local angle = i * math.pi / 3
		local star = label({
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(24, 24),
			Text = "⭐", TextSize = 18, ZIndex = 7, Parent = done,
		})
		TweenService:Create(star, TweenInfo.new(0.7, Enum.EasingStyle.Quad), {
			Position = UDim2.new(0.5, math.cos(angle) * 70, 0.5, math.sin(angle) * 40), TextTransparency = 1, Rotation = 180,
		}):Play()
	end
	Sfx.Play("twinkle", 1.3)
	task.delay(1.6, function()
		celebrating = false
		done:Destroy()
		card.go.Visible = not collapsed
		shown, shownRank, shownTotal = target, rank, total
		if shown then
			paint()
		else
			UI.showToast("🏆 All goals done! Your island is yours to grow.", "level")
		end
	end)
end

-- Combat, placement, éclosion ou évolution : rien ne doit se superposer
local function busy()
	return Arena.IsOpen() or Hatch.IsActive() or Placement.IsActive() or not UI.gui.Enabled
end

local function display()
	local L = kit.layout()
	if placedFor ~= L and not celebrating then
		placedFor = L
		buildCard(L)
	end
	if not card then
		return
	end
	if not shown and target and not celebrating then
		shown, shownRank, shownTotal = target, rank, total
		paint()
	end
	local island = player:GetAttribute("DH_Island")
	local visible = shown ~= nil and not busy() and MenuKit.modal() == nil
		and (island == nil or island == player.UserId)
		and not (L.goal.behindMenu and kit.isOpen())
	card.root.Visible = visible
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	card.glyph.Visible = gamepad
	goKeys.Enabled = visible and gamepad and not collapsed and not kit.isOpen()

	if visible and not celebrating then
		if not target or target.id ~= shown.id then
			if fulfilled(shown.id) then
				celebrate()
			else
				shown, shownRank, shownTotal = target, rank, total
				card.root.Visible = shown ~= nil
				paint()
			end
		elseif target.text ~= shown.text then
			shown, shownRank, shownTotal = target, rank, total
			paint()
		end
	end

	-- « prêt » : attend qu'aucun autre message ne soit à l'écran
	local item = pendingNews[1]
	if item and not showingNews and not busy() and not UI.toastBusy() then
		showingNews = true
		UI.showToast(item.text .. "  👉", "level", function()
			GuideView.Go(item.go)
		end, function(seen)
			showingNews = false
			-- remplacée par un autre message ou cachée : elle reviendra
			local i = table.find(pendingNews, item)
			if seen and i and not busy() then
				table.remove(pendingNews, i)
			end
		end)
		if not item.rang then -- un seul carillon, même si l'avis revient
			item.rang = true
			Sfx.Play("ready")
		end
	end
end

----------------------------------------------------------------------
-- Ce qui attend le joueur : pastilles et raccourcis des menus
----------------------------------------------------------------------

-- Œufs prêts, croisement fini, cultures mûres (et la première ferme concernée)
local function waiting(data)
	local now = kit.now()
	local eggs, crops, farm = 0, 0, nil
	for _, egg in ipairs(data.eggs) do
		eggs += egg.readyAt <= now and 1 or 0
	end
	for _, id in ipairs(Config.SortedBuildingIds(data, "farm")) do
		local ready = Config.FarmStatus(data.buildings[id], now)
		if ready > 0 then
			crops += ready
			farm = farm or id
		end
	end
	local breeding = data.breeding ~= nil and data.breeding.readyAt <= now
	return eggs, breeding, crops, farm
end

-- En tête des menus Dragons ("dragons") et Build ("build") : une ligne par chose qui attend
function GuideView.ReadyRows(menu)
	local eggs, breeding, crops, farm = waiting(kit.getState())
	local function row(title, subtitle, icon, color, onClick)
		kit.addRow({
			full = true, selected = true, title = title, subtitle = subtitle, icon = icon, color = color,
			buttons = { { text = "Open", width = 90, onClick = onClick } },
		})
	end
	if menu == "dragons" then
		if eggs > 0 then
			row(eggs == 1 and "An egg is ready!" or (eggs .. " eggs are ready!"), "Hatch it in your hatchery", "🥚", C.pink, kit.openHatchery)
		end
		if breeding then
			row("Breeding finished!", "Collect your new egg", "💞", C.purple, SanctuaryView.Open)
		end
	elseif crops > 0 then
		row(crops == 1 and "A crop is ready!" or (crops .. " crops are ready!"), "Harvest your farm", "🌾", C.brown, function()
			GuideView.Go({ menu = "farm", building = farm })
		end)
	end
end

----------------------------------------------------------------------
-- Avertissement avant un œuf : son dragon aura-t-il une place ?
----------------------------------------------------------------------

local function notice(text, detail, buttonText, onClick)
	local L = kit.layout()
	local height = L.compact and 58 or 68
	local tile = new("Frame", {
		Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = Color3.fromRGB(86, 56, 44),
		LayoutOrder = kit.nextOrder(), Parent = kit.content,
	}, { corner(14), outline(3, C.orange) })
	local function line(str, y, h, size, color)
		fitText({
			Position = UDim2.new(0, 10, y, 0), Size = UDim2.new(1, -136, h, 0), Text = str, TextColor3 = color,
			TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = tile,
		}, size)
	end
	line("⚠️ " .. text, 0.04, detail and 0.52 or 0.92, 17, C.white)
	if detail then
		line(detail, 0.56, 0.4, 14, C.muted)
	end
	local button = UI.makeButton(tile, {
		text = buttonText, textSize = 17, color = C.orange, size = UDim2.fromOffset(112, 46), onClick = onClick,
	})
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -8, 0.5, 0)
end

-- egg : voir EggHome.For. N'affiche rien s'il n'y a rien à signaler ; l'achat reste possible.
function GuideView.HomeNotice(egg)
	local data = kit.getState()
	local res = EggHome.For(data, egg)
	if not res then
		return
	end
	-- la boutique explique déjà sa couveuse pleine : seul le croisement a besoin de l'avis
	if res.hatcheryFull and egg.kind == "breeding" then
		notice("Your hatchery is full", "Free a nest before the egg is ready.", "🥚 Open", kit.openHatchery)
	end
	if res.homeless <= 0 then
		return
	end
	local buy
	for _, entry in ipairs(res.list) do
		local b = entry.buy
		if b and (not buy or (buy.missingLevel and not b.missingLevel) or (not b.missingLevel and b.cost < buy.cost)) then
			buy = b
		end
	end
	local element = Config.Elements[buy.element].name
	local price = buy.missingLevel and ("level " .. buy.missingLevel) or (buy.cost .. " gold")
	local text, detail
	if #res.list == 1 then
		text = "No free " .. element .. " habitat yet: " .. price
		if egg.kind == "gold" then
			local short = buy.cost - buy.goldLeft
			detail = "After this egg: " .. buy.goldLeft .. " gold left" .. (short > 0 and (", " .. short .. " short") or "")
		end
	else
		text = res.homeless >= 0.995 and "No free habitat for this dragon yet"
			or (math.floor(res.homeless * 100 + 0.5) .. "% chance of no free habitat")
		detail = element .. " habitat: " .. price
	end
	local go = { menu = "build", kind = "habitat", element = buy.element }
	if not buy.space then
		detail, go = "Your island is full: get more land", { menu = "build", kind = "expand" }
	end
	notice(text, detail, buy.space and "🔨 Habitat" or "🏝️ Land", function()
		GuideView.Go(go)
	end)
end

----------------------------------------------------------------------
-- État
----------------------------------------------------------------------

-- Ce que Goals lit de l'heure : quels habitats ont de l'or, quelles fermes ont une récolte mûre
local function clockKey(data, now)
	local bits = {}
	for _, id in ipairs(Config.SortedBuildingIds(data, "habitat")) do
		table.insert(bits, Config.HabitatGold(data, id, now) >= 1 and "1" or "0")
	end
	for _, id in ipairs(Config.SortedBuildingIds(data, "farm")) do
		table.insert(bits, Config.FarmStatus(data.buildings[id], now) > 0 and "1" or "0")
	end
	return table.concat(bits)
end

-- Après chaque état reçu, et chaque seconde (minuteurs, or des habitats)
function GuideView.Update()
	local data = kit.getState()
	if not data then
		return
	end
	local now = kit.now()
	local key = clockKey(data, now)
	if data ~= goalData or key ~= goalClock then -- chercher une place libre coûte cher
		goalData, goalClock = data, key
		target, rank, total = Goals.Current(data, now)
	end
	-- la flèche s'efface quand l'objectif change ou ne mène plus dans le monde
	if heading and heading.goal and (not target or target.id ~= heading.goal or target.go.menu ~= "world") then
		stopArrow()
	end
	local eggs, breeding, crops = waiting(data)
	-- ce qui a été ramassé avant d'être annoncé ne l'est plus
	local still = { egg = eggs > 0, breeding = breeding, harvest = crops > 0 }
	for i = #pendingNews, 1, -1 do
		if not still[pendingNews[i].kind] then
			table.remove(pendingNews, i)
		end
	end
	badges.dragons(eggs + (breeding and 1 or 0))
	badges.build(crops)
	-- jamais pendant un combat : les nouvelles sortiront après
	if not Arena.IsOpen() then
		local news = ReadyNews.Update(newsMemory, data, now)
		if news then
			-- une seule phrase par sorte : la plus récente remplace celle qui attendait
			for _, item in ipairs(news.list) do
				for i = #pendingNews, 1, -1 do
					if pendingNews[i].kind == item.kind then
						table.remove(pendingNews, i)
					end
				end
				table.insert(pendingNews, item)
			end
		end
	end
	display()
end

function GuideView.Init(k, menuBadges)
	kit, badges = k, menuBadges
	local folder = ReplicatedStorage:FindFirstChild("DH_Inputs") or new("Folder", { Name = "DH_Inputs", Parent = ReplicatedStorage })
	goKeys = new("InputContext", { Name = "GuideKeys", Enabled = false, Parent = folder })
	local action = new("InputAction", { Name = "Go", Type = Enum.InputActionType.Bool, Parent = goKeys })
	new("InputBinding", { Name = "DPadUp", KeyCode = Enum.KeyCode.DPadUp, Parent = action })
	action.Pressed:Connect(press)
	task.spawn(function()
		local beat = 0
		while true do
			task.wait(0.2)
			beat += 1
			if kit.getState() then
				if beat % 5 == 0 then
					GuideView.Update()
				else
					display()
				end
			end
		end
	end)
end

return GuideView
