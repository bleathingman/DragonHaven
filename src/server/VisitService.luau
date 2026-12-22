-- Dragon Haven : visite des îles des joueurs du même serveur.
-- Le client n'envoie que l'identifiant du joueur à visiter : la destination vient toujours du serveur.
-- Rien n'est enregistré, et un visiteur ne peut rien faire sur l'île (les actions ne touchent que les
-- données de celui qui appelle).
-- Attribut DH_Island du joueur : propriétaire de l'île où il se trouve (0 = île libre, absent = ailleurs).
-- Il suit la position réelle : il marche aussi pour ceux qui viennent à pied par les ponts.
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Net = require(script.Parent:WaitForChild("Net"))

local VisitService = {}
local Actions = {}
VisitService.Actions = Actions
VisitService.Quiet = { visit = true, goHome = true } -- aucune donnée de sauvegarde touchée

local TRAVEL_COOLDOWN = 2 -- s entre deux voyages
local ANNOUNCE_COOLDOWN = 60 -- s entre deux annonces du même visiteur au même hôte
local STREAM_TIMEOUT = 4 -- s d'attente au plus pour charger l'île d'arrivée

local function livingCharacter(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil
end

-- Emmène le joueur à l'entrée de l'île de owner
local function travel(player, prof, owner)
	if prof.travelling or (prof.lastTravel and os.clock() - prof.lastTravel < TRAVEL_COOLDOWN) then
		return false, "Wait a moment before travelling again."
	end
	local spawnCf = PlotService.GetSpawn(owner)
	if not spawnCf then
		return false, "This island isn't available right now."
	end
	if not livingCharacter(player) then
		return false, "You can't travel right now."
	end
	prof.travelling = true
	-- l'île se charge avant l'arrivée ; en cas d'échec, on part quand même (elle se chargera sur place)
	pcall(function()
		player:RequestStreamAroundAsync(spawnCf.Position, STREAM_TIMEOUT)
	end)
	prof.travelling = nil
	-- l'attente a pu durer : départ de l'hôte ou mort du visiteur entre-temps
	spawnCf = PlotService.GetSpawn(owner)
	local character, humanoid, root = livingCharacter(player)
	if not spawnCf then
		return false, "This player just left."
	end
	if not character then
		return false, "You can't travel right now."
	end
	prof.lastTravel = os.clock()
	humanoid.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero
	-- un peu décalé, sans quitter l'allée : les visiteurs n'arrivent pas les uns sur les autres
	local side = owner == player and 0 or math.random(-3, 3)
	character:PivotTo(spawnCf * CFrame.new(side, 4, 0))
	return true
end

function Actions.visit(player, prof, now, userId)
	if type(userId) ~= "number" or userId ~= userId or userId % 1 ~= 0 then
		return false, "This player isn't here."
	end
	local owner = PlotService.FindOwner(userId)
	if not owner then
		return false, "This player isn't here anymore."
	end
	local ok, message = travel(player, prof, owner)
	if ok and owner ~= player then
		prof.announced = prof.announced or {}
		local last = prof.announced[userId]
		if not last or now - last >= ANNOUNCE_COOLDOWN then
			prof.announced[userId] = now
			Net.Notify(owner, "👋 " .. player.DisplayName .. " is visiting your island!", "ok")
		end
	end
	return ok, message
end

function Actions.goHome(player, prof)
	return travel(player, prof, player)
end

-- Met à jour l'attribut DH_Island (appelé régulièrement par Main)
function VisitService.UpdateLocation(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local owner = root and PlotService.OwnerAt(root.Position)
	if player:GetAttribute("DH_Island") ~= owner then
		player:SetAttribute("DH_Island", owner)
	end
end

return VisitService
