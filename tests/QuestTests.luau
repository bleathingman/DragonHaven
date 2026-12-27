-- Dragon Haven : tests des quêtes du jour, du bonus, des succès et du passage de minuit.
-- À lancer en Play, côté serveur : require(game.ServerStorage.DH_Tests.QuestTests)()
return function()
	local kit = require(script.Parent.TestKit)()
	local eq, test = kit.eq, kit.test
	local Config = require(game:GetService("ReplicatedStorage").DragonHaven.Config)
	local Data = require(kit.env.DataService)
	local Net = require(kit.env.Net)
	local Quests = require(kit.env.QuestService)
	local act = Quests.Actions

	local player = { UserId = 1, Name = "Test" }
	local DAY = 86400
	local T = 20000 * DAY + 100

	local function new()
		local prof = { data = Data.Sanitize(nil) }
		Quests.Refresh(prof.data, T)
		return prof, prof.data
	end
	local function finish(d, q)
		local def = Config.QuestById[q.id]
		d.stats[def.stat] = q.base + q.target
	end

	test("01 tirage : 3 quêtes différentes, une fois par jour, depuis les compteurs actuels", function()
		local d = Data.Sanitize(nil)
		d.stats.fed = 7
		eq(Quests.Refresh(d, T), true); eq(#d.quests.list, Config.DailyQuestCount); eq(d.quests.day, 20000)
		local seen = {}
		for _, q in d.quests.list do
			assert(not seen[q.id], "en double")
			seen[q.id] = true
			eq(q.base, d.stats[Config.QuestById[q.id].stat] or 0); eq(Config.QuestProgress(d, q), 0)
		end
		eq(Quests.Refresh(d, T + DAY - 101), false, "même jour")
		eq(Quests.Refresh(d, T + DAY), true, "jour suivant")
	end)

	test("02 compteurs : progression et un seul message à la fin", function()
		local _, d = new()
		local q = d.quests.list[1]
		local stat = Config.QuestById[q.id].stat
		local sent = #Net.sent
		if q.target > 1 then
			Quests.Track(player, d, stat, q.target - 1)
			eq(#Net.sent, sent, "pas encore finie")
		end
		Quests.Track(player, d, stat)
		eq(#Net.sent, sent + 1, "finie")
		Quests.Track(player, d, stat)
		eq(#Net.sent, sent + 1, "pas de second message")
	end)

	test("03 réclamer : récompense du serveur, une seule fois, index vérifié", function()
		local prof, d = new()
		local gold, gems = d.gold, d.gems
		for _, bad in { 0, 4, -1, 1.5, "1", {}, 0 / 0 } do
			eq((act.claimQuest(player, prof, T, bad)), false, tostring(bad))
		end
		eq((act.claimQuest(player, prof, T, 1)), false, "pas finie")
		eq(d.gold, gold); eq(d.gems, gems)
		finish(d, d.quests.list[1])
		eq((act.claimQuest(player, prof, T, 1)), true)
		eq(d.gems, gems + Config.QuestById[d.quests.list[1].id].gems); eq(d.gold, gold + Config.QuestGold(1))
		eq((act.claimQuest(player, prof, T, 1)), false, "déjà réclamée")
		eq(d.gold, gold + Config.QuestGold(1))
	end)

	test("04 bonus du jour : les 3 quêtes réclamées, une seule fois", function()
		local prof, d = new()
		for i, q in d.quests.list do
			eq((act.claimDailyBonus(player, prof, T)), false, "avant la quête " .. i)
			finish(d, q)
			eq((act.claimQuest(player, prof, T, i)), true)
		end
		local gems = d.gems
		eq((act.claimDailyBonus(player, prof, T)), true); eq(d.gems, gems + Config.DailyBonusGems)
		eq((act.claimDailyBonus(player, prof, T)), false); eq(d.gems, gems + Config.DailyBonusGems)
	end)

	test("05 minuit : refus, nouvelles quêtes et demande d'envoi ; rien n'est donné", function()
		local prof, d = new()
		local _, _, same = act.claimQuest(player, prof, T, 1)
		eq(same, nil, "même jour")
		for i, q in d.quests.list do
			finish(d, q)
			q.claimed = i > 1
		end
		local gold, gems = d.gold, d.gems
		local ok, _, extra = act.claimQuest(player, prof, T + DAY, 1)
		eq(ok, false); eq(extra.dirty, true); eq(d.quests.day, 20001)
		prof, d = new()
		for _, q in d.quests.list do
			q.claimed = true
		end
		ok, _, extra = act.claimDailyBonus(player, prof, T + DAY)
		eq(ok, false); eq(extra.dirty, true); eq(d.gems, gems); eq(d.gold, gold); eq(d.quests.bonus, false)
	end)

	test("06 succès : un palier à la fois, au seuil, jusqu'au dernier", function()
		local prof, d = new()
		local ach = Config.AchievementById.hatcher
		for _, bad in { "nope", 1, {} } do
			eq((act.claimAchievement(player, prof, T, bad)), false)
		end
		d.stats.hatched = ach.tiers[1] - 1
		eq((act.claimAchievement(player, prof, T, "hatcher")), false, "sous le seuil")
		d.stats.hatched = ach.tiers[#ach.tiers]
		local gems = d.gems
		for tier = 1, #ach.tiers do
			eq((act.claimAchievement(player, prof, T, "hatcher")), true); eq(d.achievements.hatcher, tier)
			gems += Config.AchievementGems[tier]
			eq(d.gems, gems)
		end
		eq((act.claimAchievement(player, prof, T, "hatcher")), false); eq(d.gems, gems)
		eq(Data.Sanitize(d).achievements.hatcher, #ach.tiers, "gardé")
	end)

	return kit.done()
end
