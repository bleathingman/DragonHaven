-- Dragon Haven : menu des quêtes du jour et des succès.
-- Rien n'est décidé ici : le client demande (claimQuest, claimDailyBonus, claimAchievement), le serveur vérifie.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("DragonHaven")
local Config = require(Shared:WaitForChild("Config"))
local UI = require(script.Parent:WaitForChild("UI"))

local QuestView = {}

local C, D = UI.C, UI.D
local TEXT, MUTED = C.white, C.muted
local new, label, corner, outline = UI.new, UI.label, UI.corner, UI.outline
local fmtBig = UI.fmtBig

local kit -- briques du script principal

function QuestView.Init(k)
	kit = k
end

-- Tuile de quête / succès : pastille, titre, barre de progression, récompense, bouton Claim (ou ✅)
-- spec : icon, color, title, stars (texte), value, goal, valueText, reward, claimable, done, onClaim
-- Téléphone : tuile sur trois niveaux (titre, progression, récompense et bouton), 2 par ligne en paysage
local function compactTile(spec)
	local parent, order = kit.rowPlace(132)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 132),
		BackgroundColor3 = spec.claimable and Color3.fromRGB(56, 82, 70) or D.tile,
		LayoutOrder = order,
		Parent = parent,
	}, { corner(16), outline(spec.claimable and 4 or 3, spec.claimable and D.limeTop or D.edge) })
	kit.iconBadge(row, spec.done and Color3.fromRGB(110, 200, 120) or spec.color, nil, spec.icon, 46, UDim2.fromOffset(8, 8))
	label({
		Position = UDim2.fromOffset(62, 8), Size = UDim2.new(1, -70, 0, spec.stars and 26 or 46), Text = spec.title, TextSize = 16,
		TextColor3 = TEXT, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Parent = row,
	})
	if spec.stars then
		label({
			Position = UDim2.fromOffset(62, 34), Size = UDim2.new(1, -70, 0, 20), Text = spec.stars, TextSize = 18, TextColor3 = D.gold,
			TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Parent = row,
		})
	end
	local bar = new("Frame", {
		Position = UDim2.fromOffset(8, 58), Size = UDim2.new(1, -16, 0, 18), BackgroundColor3 = Color3.fromRGB(22, 22, 36), Parent = row,
	}, { corner(9), outline(2, D.edge) })
	local ratio = spec.goal and spec.goal > 0 and math.clamp(spec.value / spec.goal, 0, 1) or 1
	if ratio > 0 then
		new("Frame", { Size = UDim2.fromScale(ratio, 1), BackgroundColor3 = C.white, Parent = bar }, { corner(9), UI.gradient(D.limeTop, D.limeBottom) })
	end
	label({ Size = UDim2.fromScale(1, 1), Text = spec.valueText, TextSize = 13, Stroke = 2, ZIndex = 2, Parent = bar })
	label({
		Position = UDim2.fromOffset(10, 82), Size = UDim2.new(1, -126, 0, 44), Text = spec.reward, TextSize = 13, TextColor3 = MUTED,
		TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = row,
	})
	if spec.done then
		UI.pill({
			Position = UDim2.new(1, -110, 0, 82), Size = UDim2.fromOffset(100, 42), Text = "✅ Done", TextSize = 17,
			Color = D.edge, Transparency = 0.2, Parent = row,
		})
	else
		UI.bigButton(row, {
			text = "CLAIM", position = UDim2.new(1, -110, 0, 80), size = UDim2.fromOffset(100, 46), textSize = 20,
			font = UI.TITLE_FONT, enabled = spec.claimable, onClick = spec.onClaim,
		})
	end
	return row
end

local function progressTile(spec)
	if kit.layout().compact then
		return compactTile(spec)
	end
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 96),
		BackgroundColor3 = spec.claimable and Color3.fromRGB(56, 82, 70) or D.tile,
		LayoutOrder = kit.nextOrder(),
		Parent = kit.content,
	}, { corner(16), outline(spec.claimable and 4 or 3, spec.claimable and D.limeTop or D.edge) })
	kit.iconBadge(row, spec.done and Color3.fromRGB(110, 200, 120) or spec.color, nil, spec.icon, 64, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))
	local right = 150
	label({
		Position = UDim2.fromOffset(86, 10),
		Size = UDim2.new(1, -(86 + right), 0, 26),
		Text = spec.title,
		TextSize = 19,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Stroke = 2,
		Parent = row,
	})
	if spec.stars then
		label({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -right, 0, 10),
			Size = UDim2.fromOffset(90, 26),
			Text = spec.stars,
			TextSize = 20,
			TextColor3 = D.gold,
			TextXAlignment = Enum.TextXAlignment.Right,
			Stroke = 2,
			Parent = row,
		})
	end
	local bar = new("Frame", {
		Position = UDim2.fromOffset(86, 42),
		Size = UDim2.new(1, -(86 + right), 0, 20),
		BackgroundColor3 = Color3.fromRGB(22, 22, 36),
		Parent = row,
	}, { corner(10), outline(2, D.edge) })
	local ratio = spec.goal and spec.goal > 0 and math.clamp(spec.value / spec.goal, 0, 1) or 1
	if ratio > 0 then
		new("Frame", {
			Size = UDim2.fromScale(ratio, 1),
			BackgroundColor3 = C.white,
			Parent = bar,
		}, { corner(10), UI.gradient(D.limeTop, D.limeBottom) })
	end
	label({
		Size = UDim2.fromScale(1, 1),
		Text = spec.valueText,
		TextSize = 14,
		Stroke = 2,
		ZIndex = 2,
		Parent = bar,
	})
	label({
		Position = UDim2.fromOffset(86, 66),
		Size = UDim2.new(1, -(86 + right), 0, 22),
		Text = spec.reward,
		TextSize = 15,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	if spec.done then
		UI.pill({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
			Size = UDim2.fromOffset(124, 44),
			Text = "✅ Done",
			TextSize = 19,
			Color = D.edge,
			Transparency = 0.2,
			Parent = row,
		})
	else
		UI.bigButton(row, {
			text = "CLAIM",
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -14, 0.5, 0),
			size = UDim2.fromOffset(124, 50),
			textSize = 22,
			font = UI.TITLE_FONT,
			enabled = spec.claimable,
			onClick = spec.onClaim,
		})
	end
	return row
end

local function questsView()
	local state = kit.getState()
	local t = kit.now()
	local quests = state.quests
	local level = kit.playerLevel()

	-- quêtes du jour (renouvelées à minuit UTC)
	kit.sectionTitle("📜 Daily Quests", 240)
	local resetAt = (Config.Today(t) + 1) * 86400
	kit.dynamicText(kit.hint("", MUTED), function()
		return "🕛 New quests in " .. Config.FormatTime(math.max(0, resetAt - kit.now()))
	end)
	if not quests or quests.day ~= Config.Today(t) or #quests.list == 0 then
		kit.addText("New quests loading…", TEXT, 18)
	else
		local claimedCount = 0
		for i, q in ipairs(quests.list) do
			local def = Config.QuestById[q.id]
			if def then
				local progress = Config.QuestProgress(state, q)
				local complete = progress >= q.target
				if q.claimed then
					claimedCount += 1
				end
				progressTile({
					icon = def.icon,
					color = C.blue,
					title = Config.QuestText(q),
					value = progress,
					goal = q.target,
					valueText = fmtBig(progress) .. " / " .. fmtBig(q.target),
					reward = "Reward: 💎 " .. def.gems .. "  💰 " .. Config.QuestGold(level),
					claimable = complete and not q.claimed,
					done = q.claimed,
					onClaim = function()
						kit.act("claimQuest", i)
					end,
				})
			end
		end
		-- bonus quand les 3 quêtes sont réclamées
		progressTile({
			icon = "🎁",
			color = C.purple,
			title = "Daily Bonus",
			value = claimedCount,
			goal = #quests.list,
			valueText = claimedCount .. " / " .. #quests.list .. " quests claimed",
			reward = "Reward: 💎 " .. Config.DailyBonusGems,
			claimable = claimedCount >= #quests.list and not quests.bonus,
			done = quests.bonus,
			onClaim = function()
				kit.act("claimDailyBonus")
			end,
		})
	end

	-- succès : paliers permanents ; à réclamer d'abord, puis en cours, puis finis
	kit.sectionTitle("🏆 Achievements", 240)
	local list = {}
	for i, ach in ipairs(Config.Achievements) do
		local tier, goal = Config.AchievementNext(state, ach)
		local value = Config.AchievementValue(state, ach)
		local rank = not goal and 3 or (value >= goal and 1 or 2)
		table.insert(list, { ach = ach, tier = tier, goal = goal, value = value, rank = rank, index = i })
	end
	table.sort(list, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.index < b.index
	end)
	for _, item in ipairs(list) do
		local ach, goal = item.ach, item.goal
		local tiers = #ach.tiers
		local owned = item.tier - 1
		local shown = goal or ach.tiers[tiers]
		local goalText = ach.text:find("%%s") and fmtBig(shown) or shown
		progressTile({
			icon = ach.icon,
			color = C.gold,
			title = ach.name,
			stars = string.rep("★", owned) .. string.rep("☆", tiers - owned),
			value = item.value,
			goal = shown,
			valueText = goal and (fmtBig(item.value) .. " / " .. fmtBig(goal)) or "Completed!",
			reward = (shown == 1 and string.gsub(string.format(ach.text, goalText), " times$", " time") or string.format(ach.text, goalText))
				.. (goal and ("  ·  💎 " .. Config.AchievementGems[item.tier]) or ""),
			claimable = goal ~= nil and item.value >= goal,
			done = goal == nil,
			onClaim = function()
				kit.act("claimAchievement", ach.id)
			end,
		})
	end
	kit.hint("💡 Gems 💎 finish timers, buy the Mystic Egg and more space at the shop 🥚.")
end

function QuestView.Open()
	kit.openView("📜 Quests", C.green, questsView)
end

return QuestView
