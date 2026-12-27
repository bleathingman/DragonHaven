-- Dragon Haven : arrivée, départ, sauvegarde et fermeture du serveur. Main ne fait que brancher les
-- événements. Une instance reçoit ses dépendances, pour que les tests exercent ce même code.
local DataService = require(script.Parent:WaitForChild("DataService"))

local PlayerSessions = {}
PlayerSessions.__index = PlayerSessions

local CLOSE_WAIT = 25 -- s d'attente au plus à la fermeture

-- deps : data (instance de DataService) ; profiles (joueur -> profil) ; plots (PlotService) ;
-- leaderboards ; progression (MakeLeaderstats, UpdateLeaderstats) ; setupCharacter(joueur) ;
-- refilter(joueur, data) ; refreshQuests(data, t) ; readyCount(data, t) ; notify(joueur, texte, genre) ;
-- push(joueur) ; now() (heure du serveur) ; clock() ; wait(s) ; spawn(fonction)
function PlayerSessions.New(deps)
	return setmetatable({ _deps = deps, activeSaves = 0, loading = 0 }, PlayerSessions)
end

-- Les classements ne doivent jamais empêcher ni faire échouer une sauvegarde
function PlayerSessions:_rank(method, ...)
	local board = self._deps.leaderboards
	local ok, result = pcall(board[method], board, ...)
	if not ok then
		warn("[DragonHaven] Classements :", result)
		return nil
	end
	return result
end

-- Libère le verrou sans rien enregistrer ; compté pour que la fermeture l'attende
function PlayerSessions:_releaseLock(userId, connection)
	self.activeSaves += 1
	self._deps.data:ReleaseLock(userId, connection)
	self.activeSaves -= 1
end

function PlayerSessions:Save(player, release)
	local deps = self._deps
	local prof = deps.profiles[player]
	-- released : la sauvegarde finale (qui libère le verrou) est déjà partie, on n'écrit plus
	if not prof or not prof.ready or not prof.canSave or prof.released then
		return
	end
	if release then
		prof.released = true
	end
	self.activeSaves += 1
	local scores = self:_rank("Capture", prof.data)
	local saved, lost = deps.data:Save(player.UserId, prof.data, release, prof.connection)
	-- avant activeSaves : à la fermeture, l'attente ne doit pas se terminer entre les deux
	self:_rank("AfterSave", player.UserId, scores, saved)
	self.activeSaves -= 1
	if lost then
		-- Un autre serveur a repris la sauvegarde : on arrête d'écrire pour ne rien écraser
		prof.canSave = false
		warn("[DragonHaven] Sauvegarde reprise par un autre serveur pour", player.Name)
		if player.Parent then
			deps.push(player)
			player:Kick("Your game was opened on another server.")
		end
	elseif not release and player.Parent and prof.saveFailed ~= not saved then
		-- la vue envoyée au client le porte (saveOk) ; son affichage reste à faire côté client
		prof.saveFailed = not saved
		deps.push(player)
	end
end

-- Départ du joueur (ou fermeture du serveur) : sauvegarde finale, ou au moins libération du verrou
-- quand il n'y a rien à enregistrer (chargement pas fini, jeu sans sauvegarde), pour que le serveur
-- suivant n'attende pas ~12 s.
function PlayerSessions:Finish(player, prof)
	if not prof or prof.released then
		return
	end
	local userId = player.UserId
	if prof.ready and prof.canSave then
		self:Save(player, true) -- appelé avant que le profil ne soit retiré de profiles
		self:_rank("Release", userId)
	else
		prof.released = true
		self:_rank("Release", userId) -- avant l'attente : ne pas toucher au classement d'un retour rapide
		self:_releaseLock(userId, prof.connection)
	end
end

function PlayerSessions:Join(player)
	local deps = self._deps
	local prof = { ready = false, canSave = false, saveFailed = false }
	deps.profiles[player] = prof
	deps.progression.MakeLeaderstats(player)

	if not deps.plots.Assign(player) then
		deps.profiles[player] = nil
		player:Kick("This server is full, please join another one!")
		return
	end
	-- numéro de connexion pris seulement pour un joueur admis, sans attente depuis son arrivée
	prof.connection = deps.data:Connect(player.UserId)
	deps.setupCharacter(player)

	-- compté pour que la fermeture attende la fin du chargement, qui peut avoir un verrou à rendre
	self.loading += 1
	local ok, data, canSave, refusal = pcall(deps.data.Load, deps.data, player, prof.connection)
	self.loading -= 1
	if not ok then
		warn("[DragonHaven] Chargement en erreur pour", player.Name, data)
		data, canSave, refusal = nil, false, "failed"
	end
	local message = refusal and DataService.Refusals[refusal]
	if message then
		-- sauvegarde plus récente, départ précédent pas enregistré, fermeture ou erreur : on ne joue pas
		player:Kick(message)
	end
	-- départ signalé pendant le chargement, joueur pas encore retiré : le verrou tout juste pris est à libérer
	if data and prof.released then
		self:_releaseLock(player.UserId, prof.connection)
	end
	if not player.Parent or not data or prof.released then
		self:Finish(player, prof)
		return
	end

	prof.data = data
	prof.canSave = canSave
	-- Surnoms visibles par tous : filtrés à nouveau à chaque arrivée (règle Roblox)
	deps.refilter(player, data)
	-- parti, ou serveur en fermeture pendant le filtrage : plus rien ne serait enregistré
	if not player.Parent or prof.released then
		self:Finish(player, prof)
		return
	end
	local t = deps.now()
	for _, b in pairs(data.buildings) do
		if b.kind == "habitat" and (not b.since or b.since == 0) then
			b.since = t
		end
	end
	deps.refreshQuests(data, t) -- quêtes du jour (nouveau tirage si on a changé de jour)
	prof.ready = true
	deps.plots.RenderAll(player, data, t)
	deps.progression.UpdateLeaderstats(player, data)
	deps.push(player)
	self:_rank("AfterLoad", player.UserId, data, canSave)
	if not canSave then
		deps.notify(player, "⚠️ Saving is unavailable: your progress will not be saved.", "warn")
	elseif data.farmRefund then
		deps.notify(player, "🌾 Farms are new! Your old upgrades were refunded: +" .. data.farmRefund .. " 💰", "level")
	else
		local ready = deps.readyCount(data, t)
		if ready > 0 then
			deps.notify(player, "🌾 " .. ready .. (ready > 1 and " harvests are" or " harvest is") .. " ready at your farm!", "ok")
		end
	end
	data.farmRefund = nil
end

function PlayerSessions:Leave(player)
	local profiles = self._deps.profiles
	local prof = profiles[player]
	-- l'île est libérée tout de suite (un joueur qui revient la retrouve libre, même serveur plein) ;
	-- la sauvegarde n'a besoin que des données
	self._deps.plots.Release(player)
	self:Finish(player, prof)
	if profiles[player] == prof then
		profiles[player] = nil
	end
end

-- Fermeture du serveur (BindToClose)
function PlayerSessions:Close()
	local deps = self._deps
	deps.data:Close() -- avant tout : un chargement en cours ne doit plus prendre de verrou
	local pending = 0
	for player, prof in pairs(deps.profiles) do
		pending += 1
		deps.spawn(function()
			self:Finish(player, prof)
			pending -= 1
		end)
	end
	self:_rank("Close") -- après le lancement des sauvegardes, qui passent avant tout
	-- On attend aussi les sauvegardes lancées par les départs, puis les classements s'il reste du temps
	-- (une écriture perdue est rattrapée à la prochaine arrivée du joueur)
	local start = deps.clock()
	while (pending > 0 or self.loading > 0 or self.activeSaves > 0 or (self:_rank("Pending") or 0) > 0) and deps.clock() - start < CLOSE_WAIT do
		deps.wait(0.1)
	end
end

return PlayerSessions
