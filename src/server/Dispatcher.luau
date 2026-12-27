-- Dragon Haven : répartiteur des actions du client (remote Action) et envoi des données au joueur.
-- Une instance reçoit ses dépendances, pour que les tests exercent ce même code sans remote.
local Dispatcher = {}
Dispatcher.__index = Dispatcher

local ACTION_INTERVAL = 0.1 -- s entre deux demandes d'un joueur
-- Actions espacées davantage. Achats : deux demandes trop rapprochées (double clic, bouton martelé)
-- n'en font qu'une. Déplacement : gratuit, mais il reconstruit le bâtiment et ses dragons pour tous. Réglages : cadence seule.
local SPACED = { buyEgg = "purchase", buyGemEgg = "purchase", buyPack = "purchase", buySlot = "purchase", expand = "purchase", move = "move", setSettings = "settings" }
local SPACED_INTERVAL = 0.4 -- s entre deux actions acceptées du même groupe

-- Données envoyées au client : tout, sauf l'espèce du croisement en cours (surprise gardée jusqu'à
-- la récolte, qui la révèle) et le compteur de Prismora, qui la trahirait. saveOk = false : la partie
-- n'est pas enregistrée en ce moment. Il n'est ajouté qu'à cette copie, jamais aux données enregistrées.
-- Copie de surface : le reste est partagé.
function Dispatcher.ClientView(prof)
	local view = table.clone(prof.data)
	view.saveOk = prof.canSave == true and not prof.saveFailed
	view.prismoraTries = nil
	if view.breeding then
		view.breeding = table.clone(view.breeding)
		view.breeding.species = nil
	end
	return view
end

-- Appelle fn(clé, valeur) pour chaque joueur, chacun à part : une erreur pour l'un n'arrête ni les
-- autres ni la boucle qui appelle.
function Dispatcher.Each(label, list, fn)
	for key, value in pairs(list) do
		local ok, err = pcall(fn, key, value)
		if not ok then
			warn("[DragonHaven] " .. label .. " :", err)
		end
	end
end

-- deps : services (modules avec Actions et, au besoin, Quiet) ; profiles (joueur -> profil) ;
-- send(joueur, vue) ; accepted(joueur, data), appelée avant chaque envoi après une action ;
-- now() (heure du serveur) ; clock() (anti-spam)
function Dispatcher.New(deps)
	local actions, quiet = {}, {}
	for _, service in ipairs(deps.services) do
		for name, fn in pairs(service.Actions) do
			assert(actions[name] == nil, "Action en double : " .. name)
			actions[name] = fn
		end
		-- Actions « discrètes » : rien à renvoyer au client (lecture, ou réglage qu'il connaît déjà), sauf si leur
		-- payload le signale (payload.dirty) ; sans ça, chaque tour de combat renverrait toutes les données du joueur.
		for name in pairs(service.Quiet or {}) do
			quiet[name] = true
		end
	end
	return setmetatable({ _actions = actions, _quiet = quiet, _deps = deps }, Dispatcher)
end

function Dispatcher:Push(player)
	local prof = self._deps.profiles[player]
	if prof and prof.ready then
		self._deps.send(player, Dispatcher.ClientView(prof))
	end
end

-- Une demande du client. Toutes les actions renvoient ok, message, et parfois des données (payload).
function Dispatcher:Handle(player, name, ...)
	local prof = self._deps.profiles[player]
	-- released : la sauvegarde finale est partie, plus rien de ce que ferait le joueur ne serait gardé
	if not prof or not prof.ready or prof.released then
		return { ok = false }
	end
	local fn = type(name) == "string" and self._actions[name]
	if name ~= "sync" and not fn then
		return { ok = false }
	end
	-- anti-spam, aussi pour sync (qui renvoie toutes les données)
	local clock = self._deps.clock()
	if prof.lastAction and clock - prof.lastAction < ACTION_INTERVAL then
		return { ok = false }
	end
	prof.lastAction = clock
	local group = SPACED[name]
	local last = group and prof.lastSpaced and prof.lastSpaced[group]
	if last and clock - last < SPACED_INTERVAL then
		return { ok = false }
	end
	if name == "sync" then
		return { ok = true, data = Dispatcher.ClientView(prof) }
	end

	local success, ok, msg, payload = pcall(fn, player, prof, self._deps.now(), ...)
	if not success then
		warn("[DragonHaven] Erreur action", name, ok)
		-- l'action a pu changer une partie des données avant l'erreur : le client se resynchronise
		self:Push(player)
		return { ok = false, message = "Oops, something went wrong." }
	end
	local accepted = ok == true
	if accepted and group then
		prof.lastSpaced = prof.lastSpaced or {}
		prof.lastSpaced[group] = clock
	end
	local dirty = type(payload) == "table" and payload.dirty
	if dirty then
		payload.dirty = nil
		if next(payload) == nil then
			payload = nil
		end
	end
	-- Un refus ne change rien, sauf signalement contraire (quêtes renouvelées à minuit) : pas besoin
	-- de renvoyer l'état (ni de reconstruire le menu ouvert)
	if dirty or (accepted and not self._quiet[name]) then
		self._deps.accepted(player, prof.data)
		self:Push(player)
	end
	return { ok = accepted, message = msg, data = payload }
end

return Dispatcher
