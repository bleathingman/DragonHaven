-- Remplace le DataStore des sauvegardes pendant les tests : valeurs en mémoire (JSON, comme le vrai),
-- pannes au choix, et deux points d'arrêt pour rejouer les courses entre deux appels.
local HttpService = game:GetService("HttpService")

return function()
	local store = {
		records = {}, -- clé -> JSON
		calls = 0,
		writes = 0, -- écritures demandées par les transformations et acceptées
		fail = 0, -- nombre d'appels à venir qui échouent (math.huge : toujours)
		failWrite = 0, -- nombre d'appels à venir où la transformation est jouée puis l'écriture échoue
		message = "panne simulée",
		before = nil, -- function() appelée avant la lecture (peut suspendre l'appel avec coroutine.yield)
		after = nil, -- function() appelée après l'écriture
		-- function() : la transformation est jouée une première fois pour rien, puis cette fonction change la
		-- sauvegarde (écriture d'un autre serveur) et la transformation est rejouée sur le nouveau contenu
		conflict = nil,
	}
	local function decode(raw)
		return raw and HttpService:JSONDecode(raw)
	end
	function store:UpdateAsync(key, transform)
		self.calls += 1
		-- un code qui rappelle le magasin sans jamais attendre figerait Studio : au-delà, chaque appel échoue
		assert(self.calls < 500, "appels sans fin")
		if self.before then
			self.before(self.calls)
		end
		if self.fail > 0 then
			self.fail -= 1
			error(self.message, 0)
		end
		if self.conflict then
			local conflict = self.conflict
			self.conflict = nil
			transform(decode(self.records[key]))
			conflict()
		end
		local new = transform(decode(self.records[key]))
		if self.failWrite > 0 then
			self.failWrite -= 1
			error(self.message, 0)
		end
		if new ~= nil then
			self.records[key] = HttpService:JSONEncode(new)
			self.writes += 1
		end
		if self.after then
			self.after(self.calls)
		end
		return new
	end
	function store:Get(key)
		return decode(self.records[key])
	end
	function store:Put(key, value)
		self.records[key] = HttpService:JSONEncode(value)
	end
	return store
end
