-- Remplace PlotService pendant les tests : aucun rendu.
return setmetatable({ HiddenNicknames = {} }, {
	__index = function()
		return function() end
	end,
})
