-- Dragon Haven : lance toutes les suites (modules de ce dossier dont le nom finit par « Tests »).
-- En Play, côté serveur : require(game.ServerStorage.DH_Tests.RunAll)()
-- Renvoie le total réussi, le détail par suite et la liste des échecs.
return function()
	local suites = {}
	for _, module in script.Parent:GetChildren() do
		if module:IsA("ModuleScript") and module.Name:match("Tests$") then
			table.insert(suites, module)
		end
	end
	table.sort(suites, function(a, b)
		return a.Name < b.Name
	end)

	local total, failed, lines, failures = 0, 0, {}, {}
	for _, module in suites do
		local ok, report = pcall(function()
			return require(module)()
		end)
		local count, bad
		if ok then
			count, bad = tostring(report):match("(%d+) tests, (%d+) échec")
		end
		if count then
			total += tonumber(count)
			failed += tonumber(bad)
			table.insert(lines, string.format("%s : %d sur %d", module.Name, count - bad, count))
			for line in tostring(report):gmatch("[^\n]+") do
				if line:match("^ECHEC") then
					table.insert(failures, module.Name .. " : " .. line)
				end
			end
		else
			-- une suite qui ne s'est pas lancée compte comme un échec
			total += 1
			failed += 1
			table.insert(failures, module.Name .. " : " .. tostring(report))
		end
	end
	return string.format("TOTAL %d sur %d (%d suites)\n%s%s", total - failed, total, #suites,
		table.concat(lines, "\n"), #failures > 0 and "\nÉCHECS\n" .. table.concat(failures, "\n") or "")
end
