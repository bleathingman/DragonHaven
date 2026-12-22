-- Remplace un OrderedDataStore pendant les tests : valeurs en mémoire, pannes et concurrence au choix.
--   store.failures : erreurs à lever pour les prochains appels ; { before = "texte" } échoue sans écrire,
--                    { after = "texte" } écrit puis échoue (réponse perdue)
--   store.listFailures : [n] = erreur de la n-ième lecture triée ; store.listed : heure de chacune
--   store.onList(n)    : fonction appelée pendant chaque lecture triée (attendre, changer des valeurs…)
--   store.during   : fonction appelée pendant l'appel, avant l'écriture (un autre serveur, un joueur…)
return function(values)
	local store = { values = values or {}, failures = {}, calls = {}, listFailures = {}, listed = 0 }

	-- Lecture triée : comme Roblox, chaque page se lit au moment demandé, après la dernière ligne vue.
	-- À égalité, ordre des clés inversé (Roblox n'en garantit aucun).
	local function readPage(pages)
		store.listed += 1
		local n = store.listed
		if store.onList then
			store.onList(n)
		end
		if store.listFailures[n] then
			error(store.listFailures[n])
		end
		local all, last = {}, pages.last
		for key, value in store.values do
			if not last or value < last.value or (value == last.value and key < last.key) then
				table.insert(all, { key = key, value = value })
			end
		end
		table.sort(all, function(a, b)
			return a.value > b.value or (a.value == b.value and a.key > b.key)
		end)
		pages.IsFinished = #all <= pages.size
		pages.page = table.move(all, 1, math.min(pages.size, #all), 1, {})
		pages.last = pages.page[#pages.page] or last
	end
	function store:GetSortedAsync(ascending, pageSize)
		assert(ascending == false and pageSize >= 1 and pageSize <= 100, "arguments de lecture")
		local pages = { size = pageSize }
		function pages:GetCurrentPage()
			return self.page
		end
		function pages:AdvanceToNextPageAsync()
			assert(not self.IsFinished, "No pages to advance to")
			readPage(self)
		end
		readPage(pages)
		return pages
	end

	function store:UpdateAsync(key, transform)
		table.insert(self.calls, key)
		local failure = table.remove(self.failures, 1)
		if failure and failure.before then
			error(failure.before)
		end
		local seen = self.values[key]
		local new = transform(seen)
		if self.during then
			local during = self.during
			self.during = nil
			during(self)
			-- comme Roblox : la valeur a changé entre-temps, la fonction est rappelée
			if self.values[key] ~= seen then
				new = transform(self.values[key])
			end
		end
		if new ~= nil then
			assert(type(new) == "number" and new % 1 == 0, "entier attendu")
			self.values[key] = new
		end
		if failure and failure.after then
			error(failure.after)
		end
		return new
	end
	return store
end
