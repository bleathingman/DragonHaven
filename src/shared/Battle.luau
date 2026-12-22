-- Dragon Haven : moteur de combat (tour par tour, équipes de 3), sans rien d'affiché.
-- Le serveur l'utilise pour faire le combat (lui seul décide des dégâts) ; le client, pour montrer les
-- attaques disponibles, leur efficacité, et choisir le coup en mode « Auto ».
--
-- Combattant : { species, level, name, elements, maxHp, hp, attack, defense, speed, cooldowns }
-- Combat : { sides = { player = { fighters, active }, enemy = { fighters, active } }, turn, over, winner }
-- Un tour : chaque dragon actif agit une fois, le plus rapide d'abord (égalité : le joueur).
-- Un dragon K.O. est remplacé en fin de tour par le suivant de son équipe.
local Config = require(script.Parent.Config)

local Battle = {}

local STRIKE = { id = "strike", name = "Strike", power = Config.StrikePower, cooldown = 0 }

-- Coups d'un dragon : l'attaque de base, puis une capacité par élément
function Battle.MovesFor(species)
	local moves = { STRIKE }
	for _, element in ipairs(Config.Dragons[species].elements) do
		table.insert(moves, {
			id = element,
			name = Config.ElementSkills[element] or element,
			element = element,
			power = Config.SkillPower,
			cooldown = Config.SkillCooldown,
		})
	end
	return moves
end

function Battle.Move(species, moveId)
	for _, move in ipairs(Battle.MovesFor(species)) do
		if move.id == moveId then
			return move
		end
	end
	return nil
end

function Battle.NewFighter(species, level, name)
	local stats = Config.DragonStats(species, level)
	return {
		species = species,
		level = level,
		name = name or Config.Dragons[species].name,
		elements = Config.Dragons[species].elements,
		maxHp = stats.hp,
		hp = stats.hp,
		attack = stats.attack,
		defense = stats.defense,
		speed = stats.speed,
		cooldowns = {},
	}
end

-- Efficacité d'un coup contre un dragon (produit sur ses éléments, bornée)
function Battle.Effectiveness(move, defender)
	if not move.element then
		return 1
	end
	local eff = 1
	for _, element in ipairs(defender.elements) do
		eff *= Config.Effectiveness(move.element, element)
	end
	return math.clamp(eff, 0.45, 2.25)
end

-- Dégâts moyens (sans l'aléa de ±10 %)
function Battle.BaseDamage(attacker, move, defender)
	local raw = move.power / Config.StrikePower * attacker.attack * 30 / (30 + defender.defense)
	return raw * Battle.Effectiveness(move, defender)
end

function Battle.CanUse(fighter, move)
	return (fighter.cooldowns[move.id] or 0) <= 0
end

-- Meilleur coup disponible contre la cible (le plus de dégâts) : IA ennemie et mode « Auto »
function Battle.BestMove(attacker, defender)
	local best, bestDamage = STRIKE, -1
	for _, move in ipairs(Battle.MovesFor(attacker.species)) do
		if Battle.CanUse(attacker, move) then
			local d = Battle.BaseDamage(attacker, move, defender)
			if d > bestDamage then
				best, bestDamage = move, d
			end
		end
	end
	return best
end

function Battle.New(playerFighters, enemyFighters)
	return {
		sides = {
			player = { fighters = playerFighters, active = 1 },
			enemy = { fighters = enemyFighters, active = 1 },
		},
		turn = 0,
		over = false,
		winner = nil,
	}
end

function Battle.Active(state, side)
	local s = state.sides[side]
	return s.fighters[s.active]
end

local function other(side)
	return side == "player" and "enemy" or "player"
end

-- Joue un tour. playerMoveId : coup choisi par le joueur. rng : Random (serveur).
-- Renvoie la liste des événements à animer, ou nil si le coup est invalide.
-- Événements : { type = "attack", side, index, targetIndex, move, moveName, element, damage, effectiveness, hp }
--              { type = "faint", side, index } · { type = "enter", side, index } · { type = "end", winner }
function Battle.Resolve(state, playerMoveId, rng)
	if state.over then
		return nil
	end
	local p, e = Battle.Active(state, "player"), Battle.Active(state, "enemy")
	local playerMove = type(playerMoveId) == "string" and Battle.Move(p.species, playerMoveId)
	if not playerMove or not Battle.CanUse(p, playerMove) then
		return nil
	end
	local enemyMove = Battle.BestMove(e, p)
	state.turn += 1
	local events = {}

	local order = { { "player", playerMove }, { "enemy", enemyMove } }
	if e.speed > p.speed then
		order = { order[2], order[1] }
	end
	for _, step in ipairs(order) do
		local side, move = step[1], step[2]
		local actor = Battle.Active(state, side)
		local targetSide = other(side)
		local target = Battle.Active(state, targetSide)
		-- un dragon mis K.O. avant d'agir ne joue pas ce tour
		if actor.hp > 0 and target.hp > 0 then
			local damage = math.max(1, math.floor(Battle.BaseDamage(actor, move, target) * rng:NextNumber(0.9, 1.1) + 0.5))
			target.hp = math.max(0, target.hp - damage)
			if move.cooldown > 0 then
				actor.cooldowns[move.id] = move.cooldown + 1 -- +1 : le décompte de fin de ce tour
			end
			table.insert(events, {
				type = "attack",
				side = side,
				index = state.sides[side].active,
				targetIndex = state.sides[targetSide].active,
				move = move.id,
				moveName = move.name,
				element = move.element,
				damage = damage,
				effectiveness = Battle.Effectiveness(move, target),
				hp = target.hp,
			})
			if target.hp <= 0 then
				table.insert(events, { type = "faint", side = targetSide, index = state.sides[targetSide].active })
			end
		end
	end

	-- fin du tour : temps de recharge, remplacement des dragons K.O.
	for _, side in ipairs({ "player", "enemy" }) do
		for _, f in ipairs(state.sides[side].fighters) do
			for id, cd in pairs(f.cooldowns) do
				f.cooldowns[id] = cd > 1 and cd - 1 or nil
			end
		end
	end
	for _, side in ipairs({ "player", "enemy" }) do
		local s = state.sides[side]
		if s.fighters[s.active].hp <= 0 then
			local nextIndex
			for i = s.active + 1, #s.fighters do
				if s.fighters[i].hp > 0 then
					nextIndex = i
					break
				end
			end
			if nextIndex then
				s.active = nextIndex
				table.insert(events, { type = "enter", side = side, index = nextIndex })
			else
				state.over = true
				state.winner = other(side)
			end
		end
	end
	if not state.over and state.turn >= Config.BattleMaxTurns then
		state.over = true
		state.winner = "enemy"
	end
	if state.over then
		table.insert(events, { type = "end", winner = state.winner })
	end
	return events
end

-- Durée (s) pendant laquelle le client ne peut pas envoyer d'autre coup, d'après les événements d'un tour.
-- Fin du combat comprise : l'arène doit se fermer avant qu'on puisse en rouvrir une.
function Battle.PlayTime(events)
	local T = Config.BattleTimings
	local total = 0
	for _, ev in ipairs(events) do
		if ev.type == "attack" then
			total += (ev.element and T.skill or T.strike) + T.hit
		elseif ev.type == "faint" then
			total += T.faint
		elseif ev.type == "enter" then
			total += T.enter
		elseif ev.type == "end" then
			total += T.close
		end
	end
	return total
end

-- Vue envoyée au client : combattants (sans rien de caché : tout est visible en combat)
function Battle.Snapshot(state)
	local out = {}
	for side, s in pairs(state.sides) do
		local list = {}
		for _, f in ipairs(s.fighters) do
			local cds = {}
			for id, cd in pairs(f.cooldowns) do
				cds[id] = cd
			end
			table.insert(list, {
				species = f.species,
				level = f.level,
				name = f.name,
				maxHp = f.maxHp,
				hp = f.hp,
				attack = f.attack,
				defense = f.defense,
				speed = f.speed,
				elements = f.elements,
				cooldowns = cds,
			})
		end
		out[side] = { fighters = list, active = s.active }
	end
	out.turn, out.over, out.winner = state.turn, state.over, state.winner
	return out
end

return Battle
