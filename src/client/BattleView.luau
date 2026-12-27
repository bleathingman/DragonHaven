-- Dragon Haven : menu de combat (équipe et campagne). Le combat lui-même se joue dans Arena.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local BattleOdds = require(Shared:WaitForChild("BattleOdds"))
local UI = require(script.Parent:WaitForChild("UI"))
local Arena = require(script.Parent:WaitForChild("Arena"))

local BattleView = {}

local C, D = UI.C, UI.D
local MUTED = C.muted
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local bounce, viewport = UI.bounce, UI.viewport
local BLUE_TOP, BLUE_BOTTOM = Color3.fromRGB(110, 190, 255), Color3.fromRGB(40, 120, 230)
local RED_TOP, RED_BOTTOM = Color3.fromRGB(255, 115, 105), Color3.fromRGB(205, 40, 45)
local PURPLE_TOP, PURPLE_BOTTOM = D.headerTop, D.headerBottom

local kit -- briques du script principal

function BattleView.Init(k)
	kit = k
end

----------------------------------------------------------------------
-- Combat
----------------------------------------------------------------------

local teamEditing = false

local function setTeam(ids)
	kit.act("setTeam", ids)
end

local function startBattle(stageId)
	local res = kit.request("startBattle", stageId)
	if not res or not res.ok then
		kit.showToast(res and res.message or "Connection error", "err")
		return
	end
	kit.closeView()
	Arena.Start({
		stage = Config.CampaignById[stageId],
		battle = res.data.battle,
		send = function(moveId)
			return kit.request("battleMove", moveId)
		end,
		forfeit = function()
			kit.request("forfeitBattle")
		end,
		onDone = function()
			if not kit.isOpen() then
				BattleView.Open()
			end
		end,
	})
end

----------------------------------------------------------------------
-- Chances de victoire : calculées par petites tranches tant que le menu est ouvert
----------------------------------------------------------------------

local ODDS_BUDGET = 0.0015 -- secondes par image (un combat de plus coûte 0,4 ms au pire)
local ODDS_COLORS = { Easy = C.green, Fair = C.orange, Hard = C.red }
local oddsKnown = {} -- BattleOdds.Key -> résultat
local oddsJob, oddsKey, oddsLink, oddsShow

local battleView -- défini plus bas

local function stopOdds()
	if oddsLink then
		oddsLink:Disconnect()
		oddsLink = nil
	end
end

-- show(result) est appelé tout de suite si le résultat est connu, sinon quand il le sera
local function watchOdds(state, stageId, show)
	local key = BattleOdds.Key(state, stageId)
	if oddsKnown[key] then
		stopOdds()
		show(oddsKnown[key])
		return
	end
	if key ~= oddsKey then
		oddsKey, oddsJob = key, BattleOdds.New(state, stageId)
	end
	oddsShow = show
	oddsLink = oddsLink or RunService.Heartbeat:Connect(function()
		if not kit.isView(battleView) then
			stopOdds()
			oddsKey, oddsJob = nil, nil -- abandonné avec le menu
			return
		end
		local start = os.clock()
		repeat
			BattleOdds.Step(oddsJob, 1)
		until oddsJob.done or os.clock() - start >= ODDS_BUDGET
		if oddsJob.done then
			stopOdds()
			oddsKnown[oddsKey] = oddsJob.result
			oddsShow(oddsJob.result)
		end
	end)
end

-- Pastille Easy / Fair / Hard à côté du numéro du combat ; le conseil suit sous Hard (dans la carte sur
-- téléphone en paysage, où il n'y a pas la place dessous)
local function oddsSection(card, stage, x, y)
	local state = kit.getState()
	if next(state.dragons) == nil then
		return
	end
	local pill, pillText = UI.pill({
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(72, 28), Text = "…", TextSize = 16,
		Color = D.edge, StrokeThickness = 2, Parent = card,
	})
	local advice
	if kit.layout().kind == "phone" then
		advice = label({
			Position = UDim2.fromOffset(x + 80, y), Size = UDim2.new(1, -(x + 88), 0, 28), Text = "", TextSize = 14,
			TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Visible = false, Parent = card,
		})
		new("UITextSizeConstraint", { MaxTextSize = 15, MinTextSize = 12, Parent = advice })
	else
		advice = kit.hint("", C.orange)
		advice.Visible = false
	end
	watchOdds(state, stage.id, function(result)
		pillText.Text = result.odds
		pill.BackgroundColor3 = ODDS_COLORS[result.odds]
		pill.BackgroundTransparency = 0
		if result.advice then
			advice.Text = "💡 " .. result.advice.text
			advice.Visible = true
		end
	end)
end

-- Prochain combat : carte vedette
local function nextBattleSection(team, campaign)
	local nextStage
	for _, stage in ipairs(Config.Campaign) do
		if campaign[stage.id] == nil then
			nextStage = stage
			break
		end
	end
	if kit.layout().kind ~= "phone" then -- téléphone en paysage : la carte et son bouton tiennent sans défiler
		kit.sectionTitle(nextStage and "Next Battle" or "Campaign")
	end
	if nextStage then
		local stage = nextStage
		local boss = stage.enemies[#stage.enemies]
		-- places : ordinateur et tablette ; téléphone en paysage (carte basse) ; portrait (dragon au-dessus)
		local kind = kit.layout().kind
		local at = { height = 220, preview = { 8, 14, 0, 200, 196 }, textX = 214, tagY = 14, nameY = 46, foesY = 94, namesY = 130,
			fight = UDim2.fromOffset(150, 56), reward = UDim2.fromOffset(120, 40), glow = UDim2.new(0, 110, 0.5, 0) }
		if kind == "phone" then
			at = { height = 184, preview = { 4, 4, 0, 150, 176 }, textX = 162, tagY = 8, nameY = 38, foesY = 76,
				fight = UDim2.fromOffset(150, 54), reward = UDim2.fromOffset(112, 46), glow = UDim2.new(0, 80, 0.5, 0) }
		elseif kind == "portrait" then
			at = { height = 270, preview = { 0, 4, 1, 0, 130 }, textX = 10, tagY = 8, nameY = 134, foesY = 170,
				fight = UDim2.fromOffset(160, 52), reward = UDim2.fromOffset(112, 52), glow = UDim2.new(0.5, 0, 0, 70) }
		end
		local x = at.textX
		local card = new("CanvasGroup", {
			Size = UDim2.new(1, 0, 0, at.height),
			BackgroundTransparency = 1,
			LayoutOrder = kit.nextOrder(),
			Parent = kit.content,
		}, { corner(18) })
		new("UIStroke", { Color = stage.boss and D.gold or D.edge, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = card })
		kit.mark(card, "fight")
		-- fond : dégradé violet (rouge orangé pour un boss), rayons qui tournent derrière le dragon
		new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.white,
			BorderSizePixel = 0,
			Parent = card,
		}, {
			corner(18),
			stage.boss and UI.gradient(Color3.fromRGB(255, 120, 80), Color3.fromRGB(175, 35, 70))
				or UI.gradient(Color3.fromRGB(175, 95, 250), Color3.fromRGB(100, 45, 200)),
		})
		local rays = UI.rays(card, Color3.fromRGB(255, 245, 215), 10, 0.55)
		rays.Position = at.glow
		rays.Size = UDim2.fromScale(1.1, 1.1)
		kit.spin(rays)
		-- le dragon le plus fort du combat, en grand
		local preview = new("Frame", {
			Position = UDim2.fromOffset(at.preview[1], at.preview[2]),
			Size = UDim2.new(at.preview[3], at.preview[4], 0, at.preview[5]),
			BackgroundTransparency = 1,
			Parent = card,
		})
		viewport(preview, kit.dragonModel(boss[1], boss[2])())
		-- badge du numéro de combat
		local tag = UI.badge(card, stage.boss and "👑 BOSS " .. stage.index or "BATTLE " .. stage.index,
			stage.boss and UI.RAINBOW or { BLUE_TOP, BLUE_BOTTOM }, UDim2.fromOffset(stage.boss and 130 or 120, 28))
		tag.AnchorPoint = Vector2.new(0, 0)
		tag.Position = UDim2.fromOffset(x, at.tagY)
		oddsSection(card, stage, x + (stage.boss and 138 or 128), at.tagY)
		label({
			Position = UDim2.fromOffset(x, at.nameY),
			Size = UDim2.new(1, -(x + 12), 0, at.namesY and 44 or 32),
			Text = stage.name,
			TextColor3 = D.gold,
			Font = UI.TITLE_FONT,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Stroke = 3,
			Parent = card,
		})
		-- adversaires : petites pastilles d'élément avec le niveau
		local foes = new("Frame", {
			Position = UDim2.fromOffset(x, at.foesY),
			Size = UDim2.new(1, -(x + 12), 0, 34),
			BackgroundTransparency = 1,
			Parent = card,
		}, {
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		for i, e in ipairs(stage.enemies) do
			UI.pill({
				Size = UDim2.fromOffset(84, 30),
				Text = Config.ElementEmojis(e[1]) .. " Lv " .. e[2],
				TextSize = 15,
				Color = D.edge,
				Transparency = 0.35,
				StrokeThickness = 2,
				LayoutOrder = i,
				Parent = foes,
			})
		end
		local names = {}
		for _, e in ipairs(stage.enemies) do
			table.insert(names, Config.Dragons[e[1]].name)
		end
		label({
			Visible = at.namesY ~= nil,
			Position = UDim2.fromOffset(x, at.namesY or 0),
			Size = UDim2.new(1, -226, 0, 20),
			Text = table.concat(names, " · "),
			TextSize = 14,
			TextColor3 = Color3.fromRGB(235, 225, 255),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Stroke = 2,
			Parent = card,
		})
		-- récompenses et gros bouton
		local _, rewardText = UI.pill({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, x, 1, -12),
			Size = at.reward,
			Text = "",
			TextSize = 15,
			Color = D.edge,
			Transparency = 0.35,
			StrokeThickness = 2,
			Parent = card,
		})
		rewardText.Text = "💰 " .. stage.gold .. "\n⭐ " .. stage.xp .. " XP"
		rewardText.TextColor3 = D.gold
		rewardText.LineHeight = 0.95
		local fight = UI.bigButton(card, {
			text = "⚔️ FIGHT!",
			anchor = Vector2.new(1, 1),
			position = UDim2.new(1, -12, 1, -10),
			size = at.fight,
			font = UI.TITLE_FONT,
			textSize = 26,
			enabled = #team > 0,
			onClick = function()
				startBattle(stage.id)
			end,
		})
		if #team > 0 then
			local new_ = UI.badge(fight, "NEW!", UI.RAINBOW, UDim2.fromOffset(64, 24))
			new_.Position = UDim2.new(1, -8, 0, -4)
			new_.Rotation = 8
		end
		local left = #Config.Campaign - stage.index
		if left > 0 then
			kit.hint("🔒 " .. left .. " more battle" .. (left > 1 and "s" or "") .. " to unlock after this one.")
		end
	else
		kit.hint("🏆 You beat the whole campaign! Replay battles below for more rewards.", D.gold)
	end
end

-- Équipe : 3 cartes (vides comprises)
local function teamSection(team, isAuto)
	local state = kit.getState()
	kit.sectionTitle("Your Team")
	if #team == 0 then
		kit.hint("You need a dragon to battle. Buy an egg at the shop!", C.orange)
		kit.addButtonRow("🛒 Go to the shop", C.gold, function()
			kit.openShop("supplies")
		end)
	else
		local compact = kit.layout().compact
		local two = kit.layout().kind == "portrait" -- cartes sur 2 colonnes : 4 de front seraient trop étroites
		local cards = new("Frame", {
			Size = UDim2.new(1, 0, 0, two and 0 or (compact and 198 or 214)),
			AutomaticSize = two and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
			BackgroundTransparency = 1,
			LayoutOrder = kit.nextOrder(),
			Parent = kit.content,
		}, {
			two and new("UIGridLayout", {
				CellSize = UDim2.new(0.5, -5, 0, 198),
				CellPadding = UDim2.fromOffset(8, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}) or new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 10),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		for slot = 1, Config.TeamSizeFor(state) do
			local id = team[slot]
			local dragon = id and state.dragons[id]
			if dragon then
				local tint = (Config.DragonColors(dragon.species))
				local stats = Config.DragonStats(dragon.species, dragon.level)
				local card = new("Frame", {
					Size = UDim2.new(1 / Config.TeamSizeFor(state), -7, 1, 0),
					BackgroundColor3 = C.white,
					LayoutOrder = slot,
					Parent = cards,
				}, { corner(16), outline(4, D.edge), UI.gradient(kit.lighter(tint, 0.2), kit.darker(tint, 0.35)) })
				UI.stripes(card, 16)
				local glow = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, compact and 6 or 10),
					Size = UDim2.fromOffset(compact and 66 or 96, compact and 66 or 96),
					BackgroundColor3 = C.white,
					BackgroundTransparency = 0.6,
					Parent = card,
				}, { corner(48) })
				viewport(glow, kit.dragonModel(dragon.species, dragon.level)())
				-- numéro d'ordre d'entrée
				local number = new("Frame", {
					Position = UDim2.fromOffset(6, 6),
					Size = UDim2.fromOffset(30, 30),
					BackgroundColor3 = C.white,
					ZIndex = 3,
					Parent = card,
				}, { corner(15), outline(3, D.edge), UI.gradient(Color3.fromRGB(255, 232, 95), Color3.fromRGB(255, 155, 20)) })
				label({ Size = UDim2.fromScale(1, 1), Text = tostring(slot), Font = UI.TITLE_FONT, TextSize = 20, Stroke = 2, ZIndex = 4, Parent = number })
				label({
					Position = UDim2.new(0, 6, 0, compact and 74 or 108),
					Size = UDim2.new(1, -12, 0, 22),
					Text = Config.DragonDisplayName(dragon),
					TextSize = 18,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Stroke = 2,
					Parent = card,
				})
				UI.pill({
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, compact and 96 or 132),
					Size = UDim2.fromOffset(104, 24),
					Text = "Lv " .. dragon.level .. " " .. Config.ElementEmojis(dragon.species),
					TextSize = 14,
					Color = D.edge,
					Transparency = 0.35,
					StrokeThickness = 2,
					Parent = card,
				})
				local statLine = label({
					Position = UDim2.new(0, 4, 0, compact and 119 or 158),
					Size = UDim2.new(1, -8, 0, compact and 30 or 16),
					Text = string.format(compact and "❤️%d ⚔️%d\n🛡️%d 💨%d" or "❤️%d ⚔️%d 🛡️%d 💨%d", stats.hp, stats.attack, stats.defense, stats.speed),
					TextScaled = true,
					Stroke = 2,
					Parent = card,
				})
				new("UITextSizeConstraint", { MaxTextSize = 14, Parent = statLine })
				-- boutons : avancer d'une place, retirer
				local actions = new("Frame", {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, compact and -4 or -8),
					Size = UDim2.new(1, -12, 0, kit.tall(30)),
					BackgroundTransparency = 1,
					Parent = card,
				}, {
					new("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						Padding = UDim.new(0, 8),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
				})
				if slot > 1 then
					UI.bigButton(actions, {
						text = "◀",
						size = UDim2.fromOffset(kit.tall(44), kit.tall(30)),
						textSize = 16,
						order = 1,
						top = BLUE_TOP,
						bottom = BLUE_BOTTOM,
						onClick = function()
							local ids = table.clone(team)
							ids[slot], ids[slot - 1] = ids[slot - 1], ids[slot]
							setTeam(ids)
						end,
					})
				end
				UI.bigButton(actions, {
					text = "✖",
					size = UDim2.fromOffset(kit.tall(44), kit.tall(30)),
					textSize = 16,
					order = 2,
					top = RED_TOP,
					bottom = RED_BOTTOM,
					enabled = #team > 1,
					onClick = function()
						local ids = table.clone(team)
						table.remove(ids, slot)
						setTeam(ids)
					end,
				})
			else
				-- place libre : un clic ouvre la liste des dragons à ajouter
				local empty = new("TextButton", {
					Size = UDim2.new(1 / Config.TeamSizeFor(state), -7, 1, 0),
					BackgroundColor3 = D.tile,
					BackgroundTransparency = 0.2,
					AutoButtonColor = false,
					Text = "",
					LayoutOrder = slot,
					Parent = cards,
				}, { corner(16), outline(3, Color3.fromRGB(85, 90, 140)) })
				label({ Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 60), Text = "+", Font = UI.TITLE_FONT, TextSize = 60, TextColor3 = Color3.fromRGB(120, 125, 175), Parent = empty })
				label({ Position = UDim2.fromOffset(0, 120), Size = UDim2.new(1, 0, 0, 24), Text = "Empty slot", TextSize = 17, TextColor3 = MUTED, Parent = empty })
				bounce(empty)
				empty.Activated:Connect(function()
					teamEditing = true
					kit.rerender()
				end)
			end
		end
		kit.hint(isAuto and "Your strongest dragons fight, in this order. Change the team to pick your own!"
			or "Your dragons fight in this order. When one faints, the next one comes in.")
		local row = new("Frame", {
			Size = UDim2.new(1, 0, 0, 56),
			BackgroundTransparency = 1,
			LayoutOrder = kit.nextOrder(),
			Parent = kit.content,
		}, {
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, 12),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		UI.bigButton(row, {
			text = teamEditing and "✅ Done" or "✏️ Change Team",
			size = UDim2.new(isAuto and 0.6 or 0.5, -6, 0, 52),
			textSize = 22,
			order = 1,
			top = teamEditing and D.limeTop or BLUE_TOP,
			bottom = teamEditing and D.limeBottom or BLUE_BOTTOM,
			onClick = function()
				teamEditing = not teamEditing
				kit.rerender()
			end,
		})
		if not isAuto then
			UI.bigButton(row, {
				text = "⭐ Strongest",
				size = UDim2.new(0.5, -6, 0, 52),
				textSize = 22,
				order = 2,
				top = PURPLE_TOP,
				bottom = PURPLE_BOTTOM,
				onClick = function()
					setTeam({})
				end,
			})
		end
	end
end

-- Dragons à ajouter à l'équipe (pendant « Change Team »)
local function addDragonSection(team)
	local state = kit.getState()
	if teamEditing and #team > 0 then
		kit.sectionTitle("Add a Dragon")
		if #team >= Config.TeamSizeFor(state) then
			kit.hint("Your team is full (" .. Config.TeamSizeFor(state) .. " dragons). Remove one to add another.", C.orange)
		end
		for _, id in ipairs(kit.sortedDragonIds()) do
			if not table.find(team, id) then
				local dragon = state.dragons[id]
				kit.darkRow({
					title = Config.DragonDisplayName(dragon) .. " · Lv " .. dragon.level,
					subtitle = Config.ElementEmojis(dragon.species) .. " " .. Config.Rarities[Config.Dragons[dragon.species].rarity].name,
					species = dragon.species,
					model = kit.dragonModel(dragon.species, dragon.level),
					buttons = {
						{
							text = "ADD",
							size = UDim2.fromOffset(96, 46),
							textSize = 22,
							enabled = #team < Config.TeamSizeFor(state),
							onClick = function()
								local ids = table.clone(team)
								table.insert(ids, id)
								setTeam(ids)
							end,
						},
					},
				})
			end
		end
	end
end

-- Combats gagnés, du plus récent au plus ancien
local function completedSection(team, campaign)
	local cleared = {}
	for _, stage in ipairs(Config.Campaign) do
		if campaign[stage.id] ~= nil then
			table.insert(cleared, 1, stage)
		end
	end
	if #cleared > 0 then
		kit.sectionTitle("Completed")
	end
	for _, stage in ipairs(cleared) do
		local boss = stage.enemies[#stage.enemies]
		local repGold = math.floor(stage.gold * Config.BattleRepeatReward)
		local repXp = math.floor(stage.xp * Config.BattleRepeatReward)
		kit.darkRow({
			title = (stage.boss and "👑 " or "") .. stage.index .. ". " .. stage.name .. " ✅",
			subtitle = function()
				local left = (campaign[stage.id] or 0) + Config.BattleRepeatCooldown - kit.now()
				if left > 0 then
					return "⏳ Reward in " .. Config.FormatTime(math.ceil(left))
				end
				return "Reward ready: 💰 " .. repGold .. "  ⭐ " .. repXp .. " XP"
			end,
			species = boss[1],
			model = kit.dragonModel(boss[1], boss[2]),
			buttons = {
				{
					text = "REPLAY",
					size = UDim2.fromOffset(110, 46),
					textSize = 20,
					top = BLUE_TOP,
					bottom = BLUE_BOTTOM,
					enabled = #team > 0,
					onClick = function()
						startBattle(stage.id)
					end,
				},
			},
		})
	end
end

battleView = function()
	local state = kit.getState()
	local team, isAuto = Config.BattleTeam(state)
	local campaign = state.campaign or {}
	nextBattleSection(team, campaign)
	teamSection(team, isAuto)
	addDragonSection(team)
	completedSection(team, campaign)
end

function BattleView.Open()
	kit.openView("⚔️ Battle", C.red, battleView)
end

return BattleView
