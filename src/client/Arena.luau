-- Dragon Haven : arène de combat plein écran (client).
-- Arena.Start(opts) ouvre l'arène d'un combat déjà lancé par le serveur ("startBattle") :
--   opts.stage   : étape de la campagne (Config.Campaign)
--   opts.battle  : état du combat (Battle.Snapshot envoyé par le serveur)
--   opts.send(moveId) -> réponse du serveur à "battleMove" ({ ok, message, data })
--   opts.forfeit()    : abandon ("forfeitBattle")
--   opts.onDone(result) : à la fermeture ; result = { winner, reward } ou { forfeit = true }
-- Le serveur décide de tout (dégâts, coups ennemis, fin) ; ici on ne fait qu'animer ses événements.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local Battle = require(Shared:WaitForChild("Battle"))
local DragonBuilder = require(Shared:WaitForChild("DragonBuilder"))
local DragonRig = require(Shared:WaitForChild("DragonRig"))
local UI = require(script.Parent:WaitForChild("UI"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local new, label, corner, outline, shade, C = UI.new, UI.label, UI.corner, UI.outline, UI.shade, UI.C

local Arena = {}

local current -- fermeture de l'arène ouverte (une seule à la fois)

local VIEW_ASPECT = 2 -- largeur / hauteur de la scène 3D
local DRAGON_SIZE = { 5.5, 6.5, 7.5 } -- plus grande dimension d'un dragon, par stade (bébé, jeune, adulte)
local SLOT_X = 7 -- écart au centre de chaque dragon (studs)
local HOVER = 1.2 -- hauteur de vol au-dessus de l'arène
local CAM_POS = Vector3.new(0, 7.5, -27)
local CAM_TARGET = Vector3.new(0, 3.4, 0)
-- position à l'écran (fraction de la scène) des dégâts affichés au-dessus de chaque camp
local POP_X = { player = 0.3, enemy = 0.7 }

local function tween(obj, time, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function other(side)
	return side == "player" and "enemy" or "player"
end

local function hexColor(c)
	return string.format("#%02X%02X%02X", math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255))
end

local function hpColor(ratio)
	if ratio > 0.5 then
		return C.green
	elseif ratio > 0.2 then
		return C.gold
	end
	return C.red
end

function Arena.IsOpen()
	return current ~= nil
end

function Arena.Start(opts)
	if current then
		current(true)
	end
	local stage = opts.stage
	local snap = opts.battle

	------------------------------------------------------------------
	-- Interface
	------------------------------------------------------------------
	local gui = new("ScreenGui", {
		Name = "DH_Arena",
		DisplayOrder = 40,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local bg = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 1,
		Active = true, -- bloque les clics vers le monde
		Parent = gui,
	}, {
		new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(95, 165, 245)),
				ColorSequenceKeypoint.new(0.6, Color3.fromRGB(150, 120, 230)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(45, 30, 85)),
			}),
		}),
	})
	tween(bg, 0.3, { BackgroundTransparency = 0 })
	local root = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	local rootScale = new("UIScale", { Scale = 0.85, Parent = root })
	tween(rootScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)

	label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 14),
		Size = UDim2.new(0.5, 0, 0, 44),
		Text = (stage.boss and "👑 " or "⚔️ ") .. "Battle " .. stage.index .. " · " .. stage.name,
		Font = UI.TITLE_FONT,
		TextScaled = true,
		Stroke = 3,
		Parent = root,
	})
	local turnLabel = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 60),
		Size = UDim2.fromOffset(240, 26),
		Text = "",
		TextSize = 20,
		Stroke = 2,
		Parent = root,
	})

	-- Scène 3D (rapport largeur/hauteur fixe : chaque camp reste au même endroit de l'écran)
	local stageView = new("ViewportFrame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 0.6),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(175, 175, 175),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-0.4, -1, 0.7),
		Parent = root,
	}, { new("UIAspectRatioConstraint", { AspectRatio = VIEW_ASPECT }) })
	local world = new("WorldModel", { Parent = stageView })
	local camera = new("Camera", { FieldOfView = 38, CFrame = CFrame.lookAt(CAM_POS, CAM_TARGET), Parent = stageView })
	stageView.CurrentCamera = camera
	local right = camera.CFrame.RightVector
	right = Vector3.new(right.X, 0, right.Z).Unit

	-- Plateforme de l'arène et ombres sous chaque emplacement
	new("Part", {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 30, 30),
		CFrame = CFrame.new(0, -0.6, 3) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(110, 190, 95),
		Material = Enum.Material.SmoothPlastic,
		Anchored = true,
		Parent = world,
	})
	new("Part", {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, 32, 32),
		CFrame = CFrame.new(0, -0.75, 3) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(150, 120, 90),
		Material = Enum.Material.SmoothPlastic,
		Anchored = true,
		Parent = world,
	})
	local slots = { player = -right * SLOT_X, enemy = right * SLOT_X }
	for _, slot in pairs(slots) do
		new("Part", {
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.05, 5, 5),
			CFrame = CFrame.new(slot + Vector3.new(0, 0.02, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color = Color3.fromRGB(30, 50, 30),
			Transparency = 0.55,
			Anchored = true,
			Parent = world,
		})
	end

	-- Équipes : une carte par dragon (nom, niveau, PV)
	local cards = { player = {}, enemy = {} }
	local function teamPanel(side)
		local isPlayer = side == "player"
		local panel = new("Frame", {
			AnchorPoint = Vector2.new(isPlayer and 0 or 1, 0),
			Position = isPlayer and UDim2.fromOffset(16, 96) or UDim2.new(1, -16, 0, 96),
			Size = UDim2.fromOffset(250, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = root,
		}, { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
		label({
			Size = UDim2.new(1, 0, 0, 28),
			Text = isPlayer and "Your team" or (stage.boss and "👑 Boss" or "Enemies"),
			TextSize = 24,
			TextXAlignment = isPlayer and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right,
			Stroke = 2,
			LayoutOrder = 0,
			Parent = panel,
		})
		for i, f in ipairs(snap[side].fighters) do
			local card = new("Frame", {
				Size = UDim2.fromOffset(250, 58),
				BackgroundColor3 = C.card,
				LayoutOrder = i,
				Parent = panel,
			}, { corner(12) })
			local stroke = outline(3)
			stroke.Parent = card
			local tint = (Config.DragonColors(f.species))
			local badge = new("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 6, 0.5, 0),
				Size = UDim2.fromOffset(44, 44),
				BackgroundColor3 = tint,
				Parent = card,
			}, { corner(22), outline(2) })
			local badgeText = label({ Size = UDim2.fromScale(1, 1), Text = Config.ElementEmojis(f.species), TextScaled = true, Parent = badge })
			label({
				Position = UDim2.fromOffset(58, 4),
				Size = UDim2.new(1, -64, 0, 22),
				Text = f.name .. "  ·  Lv " .. f.level,
				TextSize = 17,
				TextColor3 = C.text,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = card,
			})
			local bar = new("Frame", {
				Position = UDim2.fromOffset(58, 30),
				Size = UDim2.new(1, -66, 0, 20),
				BackgroundColor3 = Color3.fromRGB(60, 55, 85),
				Parent = card,
			}, { corner(10), outline(2) })
			local fill = new("Frame", { Size = UDim2.fromScale(f.hp / f.maxHp, 1), BackgroundColor3 = hpColor(f.hp / f.maxHp), Parent = bar }, { corner(10) })
			local hpText = label({ Size = UDim2.fromScale(1, 1), Text = f.hp .. " / " .. f.maxHp, TextSize = 14, Stroke = 2, ZIndex = 2, Parent = bar })
			cards[side][i] = { frame = card, stroke = stroke, fill = fill, hpText = hpText, badge = badgeText, maxHp = f.maxHp }
		end
	end
	teamPanel("player")
	teamPanel("enemy")

	local function setCardHp(side, index, hp, instant)
		local card = cards[side][index]
		if not card then
			return
		end
		local ratio = math.clamp(hp / card.maxHp, 0, 1)
		card.hpText.Text = hp .. " / " .. card.maxHp
		if instant then
			card.fill.Size = UDim2.fromScale(ratio, 1)
		else
			tween(card.fill, 0.35, { Size = UDim2.fromScale(ratio, 1) })
		end
		card.fill.BackgroundColor3 = hpColor(ratio)
		if hp <= 0 then
			card.frame.BackgroundColor3 = Color3.fromRGB(200, 200, 210)
			card.badge.Text = "💀"
		end
	end

	local function setActiveCard(side, index)
		for i, card in ipairs(cards[side]) do
			local active = i == index
			card.stroke.Color = active and C.gold or C.outline
			card.stroke.Thickness = active and 4 or 3
		end
	end

	-- Texte du déroulement (« Emberwing used Flame Burst! »)
	local logLabel = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -104),
		Size = UDim2.new(0.8, 0, 0, 34),
		Text = "",
		TextScaled = true,
		Stroke = 3,
		Parent = root,
	})
	local function log(text, color)
		logLabel.Text = text
		logLabel.TextColor3 = color or C.white
	end

	-- Barre des coups (en bas)
	local moveBar = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = UDim2.fromOffset(0, 68),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = root,
	}, {
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 10),
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	-- Écran de fin
	local resultFrame = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 270),
		BackgroundColor3 = C.body,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	}, { corner(20), outline(4) })
	local resultScale = new("UIScale", { Parent = resultFrame })

	------------------------------------------------------------------
	-- Dragons dans la scène
	------------------------------------------------------------------
	local views = {} -- side -> vue du dragon actif { model, rig, base, forward, colors, transparency, ... }
	local rigWorks = true

	local function buildView(side, fighter)
		local model = DragonBuilder.Build(fighter.species, fighter.level)
		model:PivotTo(CFrame.identity)
		local _, size0 = model:GetBoundingBox()
		local target = DRAGON_SIZE[Config.StageIndex(fighter.level)] or DRAGON_SIZE[1]
		model:ScaleTo(model:GetScale() * target / math.max(size0.X, size0.Y, size0.Z))
		model:PivotTo(CFrame.identity)
		local c, size = model:GetBoundingBox()
		-- pivot qui met le bas de la boîte au sol, centrée sur l'emplacement
		local offset = Vector3.new(-c.Position.X, size.Y / 2 - c.Position.Y, -c.Position.Z)
		local slot = slots[side]
		local toFoe = (slots[other(side)] - slot).Unit
		-- tourné vers l'adversaire, un peu vers la caméra (les modèles regardent vers -Z)
		local look = (toFoe + Vector3.new(0, 0, -0.8)).Unit
		local base = CFrame.new(slot) * CFrame.lookAt(Vector3.zero, look) * CFrame.new(offset)
		model:PivotTo(base)
		model.Parent = world
		local colors, transparency = {}, {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				colors[p] = p.Color
				transparency[p] = p.Transparency
			end
		end
		local view = {
			model = model,
			rig = DragonRig.Prepare(model),
			base = base,
			forward = toFoe,
			colors = colors,
			transparency = transparency,
			phase = math.random() * math.pi * 2,
		}
		views[side] = view
		return view
	end

	local function setFade(view, a)
		for p, t0 in view.transparency do
			p.Transparency = math.max(t0, a)
		end
	end

	local function setFlash(view, k)
		local hit = Color3.fromRGB(255, 70, 70)
		for p, c0 in view.colors do
			p.Color = k > 0 and c0:Lerp(hit, k) or c0
		end
	end

	local function poseView(view, t)
		local y = HOVER + math.sin(t * 2 + view.phase) * 0.25
		local offset = Vector3.zero
		if view.lungeAt then
			local u = (t - view.lungeAt) / 0.45
			if u < 1 then
				offset += view.forward * math.sin(u * math.pi) * 2.6
			else
				view.lungeAt = nil
			end
		end
		if view.hitAt then
			local u = (t - view.hitAt) / 0.45
			if u < 1 then
				offset += right * math.sin(u * 45) * 0.35 * (1 - u)
				setFlash(view, 0.75 * (1 - u))
			else
				view.hitAt = nil
				setFlash(view, 0)
			end
		end
		if view.faintAt then
			local u = math.clamp((t - view.faintAt) / 0.7, 0, 1)
			y -= u * u * 3
			setFade(view, u)
		end
		if view.enterAt then
			local u = math.clamp((t - view.enterAt) / 0.5, 0, 1)
			y += (1 - u) ^ 2 * 5
			setFade(view, 1 - u)
			if u >= 1 then
				view.enterAt = nil
			end
		end
		local pivot = CFrame.new(offset + Vector3.new(0, y, 0)) * view.base
		if view.rig and rigWorks then
			if not pcall(DragonRig.Pose, view.rig, pivot, t, "fly") then
				rigWorks = false -- repli : modèle entier déplacé, sans animation des ailes
			end
		end
		if not view.rig or not rigWorks then
			view.model:PivotTo(pivot)
		end
	end

	local function removeView(side)
		local view = views[side]
		if view then
			view.model:Destroy()
			views[side] = nil
		end
	end

	-- Boule d'énergie de la couleur de l'élément, de l'attaquant vers la cible
	local projectiles = {}
	local function shoot(fromSide, element, duration)
		local info = Config.Elements[element]
		local part = new("Part", {
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.4, 1.4, 1.4),
			Color = info and info.color or C.white,
			Material = Enum.Material.Neon,
			Anchored = true,
			CanCollide = false,
			Parent = world,
		})
		local height = Vector3.new(0, HOVER + 3, 0)
		table.insert(projectiles, {
			part = part,
			from = slots[fromSide] + height,
			to = slots[other(fromSide)] + height,
			t0 = os.clock(),
			duration = duration,
		})
	end

	-- Chiffre de dégâts qui monte au-dessus de la cible
	local function popDamage(side, damage, effectiveness)
		local text = "-" .. damage
		local color = C.white
		if effectiveness > 1.01 then
			text ..= "\nSuper effective!"
			color = Color3.fromRGB(255, 200, 60)
		elseif effectiveness < 0.99 then
			text ..= "\nNot very effective…"
			color = Color3.fromRGB(200, 205, 225)
		end
		local pop = label({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(POP_X[side], 0.3),
			Size = UDim2.fromScale(0.3, 0.22),
			Text = text,
			TextColor3 = color,
			Font = UI.TITLE_FONT,
			TextScaled = true,
			Stroke = 3,
			ZIndex = 5,
			Parent = stageView,
		})
		local scale = new("UIScale", { Scale = 0.4, Parent = pop })
		tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		tween(pop, 0.9, { Position = UDim2.fromScale(POP_X[side], 0.15) })
		task.delay(0.6, function()
			tween(pop, 0.3, { TextTransparency = 1 })
			local stroke = pop:FindFirstChildOfClass("UIStroke")
			if stroke then
				tween(stroke, 0.3, { Transparency = 1 })
			end
		end)
		task.delay(1, function()
			pop:Destroy()
		end)
	end

	------------------------------------------------------------------
	-- Déroulement
	------------------------------------------------------------------
	local busy, closing, auto = false, false, false
	local conn
	local refreshMoves -- défini plus bas

	local function active(side)
		local s = snap[side]
		return s.fighters[s.active], s.active
	end

	local function close(replaced, result)
		if closing then
			return
		end
		closing = true
		if current == close then
			current = nil
		end
		tween(bg, 0.3, { BackgroundTransparency = 1 })
		tween(rootScale, 0.3, { Scale = 0.8 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		resultFrame.Visible = false
		root.Visible = false
		task.delay(0.32, function()
			if conn then
				conn:Disconnect()
			end
			gui:Destroy()
			if opts.onDone and not replaced then
				opts.onDone(result or { forfeit = true })
			end
		end)
	end
	current = close

	local function showResult(winner, reward, turns)
		local won = winner == "player"
		auto = false
		moveBar.Visible = false
		resultFrame.Visible = true
		resultScale.Scale = 0.4
		tween(resultScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		label({
			Position = UDim2.fromOffset(0, 18),
			Size = UDim2.new(1, 0, 0, 58),
			Text = won and "VICTORY!" or "DEFEAT",
			TextColor3 = won and C.gold or C.red,
			Font = UI.TITLE_FONT,
			TextSize = 52,
			Stroke = 4,
			ZIndex = 11,
			Parent = resultFrame,
		})
		local lines
		if won then
			Sfx.Play("fanfare")
			if reward and (reward.gold or 0) > 0 then
				lines = (reward.first and "First victory!\n" or "Rematch reward\n") .. "+" .. reward.gold .. " 💰   +" .. reward.xp .. " XP"
			elseif reward and reward.wait then
				lines = "Already won!\nNext reward in " .. Config.FormatTime(reward.wait) .. "."
			else
				lines = "Well fought!"
			end
		else
			Sfx.Play("defeat")
			if turns >= Config.BattleMaxTurns then
				lines = "Out of time! (" .. Config.BattleMaxTurns .. " turns)\nFeed your dragons 🍖 and try again!"
			else
				lines = "Your team was defeated.\nFeed your dragons 🍖 and try again!"
			end
		end
		label({
			Position = UDim2.fromOffset(20, 84),
			Size = UDim2.new(1, -40, 0, 90),
			Text = lines,
			TextColor3 = C.text,
			TextSize = 24,
			TextWrapped = true,
			ZIndex = 11,
			Parent = resultFrame,
		})
		local holder = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -18),
			Size = UDim2.fromOffset(200, 54),
			BackgroundTransparency = 1,
			ZIndex = 11,
			Parent = resultFrame,
		})
		local button = UI.makeButton(holder, {
			text = "Continue",
			color = won and C.green or C.blue,
			size = UDim2.fromScale(1, 1),
			textSize = 24,
			onClick = function()
				close(false, { winner = winner, reward = reward })
			end,
		})
		button.ZIndex = 11
		for _, d in button:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 12
			end
		end
	end

	-- Anime les événements d'un tour, dans l'ordre (cette fonction attend la fin des animations)
	local function play(events, reward, turns)
		for _, ev in ipairs(events) do
			if closing then
				return
			end
			if ev.type == "attack" then
				local actor = snap[ev.side].fighters[ev.index]
				local targetSide = other(ev.side)
				log((ev.side == "enemy" and "Enemy " or "") .. actor.name .. " used " .. ev.moveName .. "!")
				local view = views[ev.side]
				if view then
					view.lungeAt = os.clock()
				end
				if ev.element then
					Sfx.Play("breath", 1.15)
					shoot(ev.side, ev.element, 0.35)
					task.wait(0.35)
				else
					Sfx.Play("swing", 0.95 + math.random() * 0.15)
					task.wait(0.22)
				end
				local targetView = views[targetSide]
				if targetView then
					targetView.hitAt = os.clock()
				end
				-- coup : trois variantes, hauteur un peu au hasard ; capacité : coup + explosion sourde
				Sfx.Play("hit" .. math.random(3), 0.92 + math.random() * 0.16)
				if ev.element then
					Sfx.Play("blast", 1.25)
				end
				if ev.effectiveness > 1.01 then
					Sfx.Play("crit", 1.1)
				end
				popDamage(targetSide, ev.damage, ev.effectiveness)
				setCardHp(targetSide, ev.targetIndex, ev.hp)
				snap[targetSide].fighters[ev.targetIndex].hp = ev.hp
				task.wait(0.6)
			elseif ev.type == "faint" then
				local f = snap[ev.side].fighters[ev.index]
				log((ev.side == "enemy" and "Enemy " or "") .. f.name .. " fainted!", Color3.fromRGB(255, 160, 160))
				local view = views[ev.side]
				if view then
					view.faintAt = os.clock()
				end
				Sfx.Play("faint")
				task.wait(0.8)
				removeView(ev.side)
			elseif ev.type == "enter" then
				local f = snap[ev.side].fighters[ev.index]
				snap[ev.side].active = ev.index
				removeView(ev.side)
				local view = buildView(ev.side, f)
				view.enterAt = os.clock()
				setActiveCard(ev.side, ev.index)
				log(ev.side == "player" and ("Go, " .. f.name .. "!") or ("Enemy sends out " .. f.name .. "!"))
				task.wait(0.65)
			elseif ev.type == "end" then
				showResult(ev.winner, reward, turns)
			end
		end
	end

	local function applySnapshot(newSnap)
		snap = newSnap
		turnLabel.Text = "Turn " .. snap.turn .. " / " .. Config.BattleMaxTurns
		for _, side in ipairs({ "player", "enemy" }) do
			for i, f in ipairs(snap[side].fighters) do
				setCardHp(side, i, f.hp, true)
			end
			setActiveCard(side, snap[side].active)
		end
	end

	local function doMove(moveId)
		if busy or closing or snap.over then
			return
		end
		busy = true
		refreshMoves()
		local res = opts.send(moveId)
		if closing then
			return
		end
		if not res or not res.ok then
			if res and type(res.data) == "table" and res.data.gone then
				close(false) -- le serveur n'a plus ce combat (abandonné, serveur redémarré…)
				return
			end
			log(res and res.message or "Connection error", Color3.fromRGB(255, 150, 150))
			busy = false
			refreshMoves()
			return
		end
		play(res.data.events, res.data.reward, res.data.battle.turn)
		if closing then
			return
		end
		applySnapshot(res.data.battle)
		busy = false
		refreshMoves()
		if auto and not snap.over then
			task.delay(0.25, function()
				if auto and not busy and not closing and not snap.over then
					local me, foe = active("player"), active("enemy")
					doMove(Battle.BestMove(me, foe).id)
				end
			end)
		end
	end

	local runConfirm = false
	refreshMoves = function()
		for _, c in moveBar:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		if snap.over then
			return
		end
		local me, foe = active("player"), active("enemy")
		local canAct = not busy and not auto
		for i, move in ipairs(Battle.MovesFor(me.species)) do
			local cd = me.cooldowns[move.id] or 0
			local emoji = move.element and Config.Elements[move.element].emoji or "⚔️"
			local hint
			if cd > 0 then
				hint = '<font color="#FFE08A">⏳ ' .. cd .. " turn" .. (cd > 1 and "s" or "") .. "</font>"
			else
				local eff = Battle.Effectiveness(move, foe)
				local dmg = math.floor(Battle.BaseDamage(me, move, foe) + 0.5)
				local color = eff > 1.01 and "#B8FF8A" or (eff < 0.99 and "#FFB0B0" or "#FFFFFF")
				hint = '<font color="' .. color .. '">≈' .. dmg .. " dmg" .. (eff > 1.01 and " ▲" or (eff < 0.99 and " ▼" or "")) .. "</font>"
			end
			local info = move.element and Config.Elements[move.element]
			local _, text = UI.makeButton(moveBar, {
				text = emoji .. " " .. move.name .. "\n" .. hint,
				color = info and info.color:Lerp(C.outline, 0.1) or C.orange,
				enabled = canAct and cd <= 0,
				width = 190,
				height = 64,
				textSize = 19,
				order = i,
				onClick = function()
					doMove(move.id)
				end,
			})
			text.RichText = true
		end
		UI.makeButton(moveBar, {
			text = auto and "🤖 Auto: ON" or "🤖 Auto",
			color = auto and C.green or C.purple,
			width = 130,
			height = 64,
			textSize = 20,
			order = 50,
			onClick = function()
				auto = not auto
				refreshMoves()
				if auto then
					doMove(Battle.BestMove(active("player"), active("enemy")).id)
				end
			end,
		})
		UI.makeButton(moveBar, {
			text = runConfirm and "Give up?" or "🏃 Run",
			color = C.red,
			width = 110,
			height = 64,
			textSize = 20,
			enabled = not busy,
			order = 51,
			onClick = function()
				if not runConfirm then
					runConfirm = true
					refreshMoves()
					task.delay(3, function()
						if runConfirm and not closing then
							runConfirm = false
							refreshMoves()
						end
					end)
					return
				end
				opts.forfeit()
				close(false, { forfeit = true })
			end,
		})
	end

	------------------------------------------------------------------
	-- Mise en place et boucle d'animation
	------------------------------------------------------------------
	buildView("player", active("player"))
	buildView("enemy", active("enemy"))
	applySnapshot(snap)
	refreshMoves()
	log("A wild battle begins!")

	conn = RunService.PreRender:Connect(function()
		local t = os.clock()
		for _, view in views do
			poseView(view, t)
		end
		for i = #projectiles, 1, -1 do
			local p = projectiles[i]
			local u = (t - p.t0) / p.duration
			if u >= 1 then
				p.part:Destroy()
				table.remove(projectiles, i)
			else
				local pos = p.from:Lerp(p.to, u) + Vector3.new(0, math.sin(u * math.pi) * 1.5, 0)
				p.part.CFrame = CFrame.new(pos)
				p.part.Size = Vector3.one * (1.2 + 0.6 * math.sin(u * math.pi))
			end
		end
	end)
end

return Arena
