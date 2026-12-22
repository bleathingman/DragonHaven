-- Dragon Haven : appel Roblox avec une durée limite.
-- Un appel qui ne répond jamais compte comme un échec : sans ça, il bloquerait les lectures ou les écritures
-- suivantes jusqu'à la fin du serveur. Sa réponse tardive est ignorée.
local LIMIT = 60 -- s
local POLL = 0.1 -- s

-- deps : clock() ; wait(s) ; spawn(fonction). limit (facultatif) : fonction qui renvoie la limite en s, relue
-- pendant l'attente (elle peut baisser). Renvoie le résultat de fn, ou lève son erreur.
return function(deps, fn, limit)
	local done, ok, result = false, false, nil
	deps.spawn(function()
		ok, result = pcall(fn)
		done = true
	end)
	local start = deps.clock()
	while not done do
		local seconds = limit and limit() or LIMIT
		if deps.clock() - start >= seconds then
			error("sans réponse après " .. seconds .. " s", 0)
		end
		deps.wait(POLL)
	end
	if not ok then
		error(result, 0)
	end
	return result
end
