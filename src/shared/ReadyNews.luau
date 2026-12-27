-- Dragon Haven : ce qui vient d'être prêt (œufs, croisement, récoltes). Module pur.
-- L'appelant garde une table vide au départ (memory) et la repasse à chaque fois, avec l'état reçu du
-- serveur et l'heure du serveur. Pendant un combat, ne pas appeler : les nouvelles sortiront après.
local Config = require(script.Parent.Config)

local ReadyNews = {}

-- Renvoie nil s'il n'y a rien de nouveau, sinon :
--   { summary = true au premier appel (connexion), text = tout en une ligne,
--     list = { { kind = "egg" | "breeding" | "harvest", count, text, go } } }
function ReadyNews.Update(memory, data, now)
	memory.seen = memory.seen or {}
	local first = not memory.started
	memory.started = true

	local present = {} -- clés encore dans les données
	local function fresh(key, ready)
		present[key] = true
		if not ready or memory.seen[key] then
			return false
		end
		memory.seen[key] = true
		return true
	end

	local list = {}
	local function add(kind, count, one, many, go)
		if count > 0 then
			table.insert(list, { kind = kind, count = count, text = count == 1 and one or string.format(many, count), go = go })
		end
	end

	local eggs = 0
	for _, egg in ipairs(data.eggs) do
		if fresh("egg:" .. egg.id, egg.readyAt <= now) then
			eggs += 1
		end
	end
	add("egg", eggs, "An egg is ready to hatch!", "%d eggs are ready to hatch!", { menu = "hatchery" })

	local br = data.breeding
	-- startedAt ne change pas quand on finit le croisement en gemmes (absent des vieux croisements)
	if br and fresh("breed:" .. tostring(br.startedAt or br.readyAt), br.readyAt <= now) then
		add("breeding", 1, "Your breeding is finished!", "%d breedings are finished!", { menu = "sanctuary" })
	end

	local crops, farm = 0, nil
	for _, id in ipairs(Config.SortedBuildingIds(data, "farm")) do
		for slot, job in pairs(data.buildings[id].jobs or {}) do
			if fresh("crop:" .. id .. ":" .. slot .. ":" .. tostring(job.startedAt), job.readyAt <= now) then
				crops += 1
				farm = farm or id
			end
		end
	end
	add("harvest", crops, "A crop is ready to harvest!", "%d crops are ready to harvest!", { menu = "farm", building = farm })

	-- œuf éclos, croisement récupéré, culture ramassée : on les oublie
	for key in pairs(memory.seen) do
		if not present[key] then
			memory.seen[key] = nil
		end
	end

	if #list == 0 then
		return nil
	end
	local texts = {}
	for _, item in ipairs(list) do
		table.insert(texts, item.text)
	end
	return { summary = first, text = table.concat(texts, " · "), list = list }
end

return ReadyNews
