-- Dragon Haven : prépare les dragons importés (File > Import 3D, sans fusion, dans Workspace, nom du FBX conservé).
-- À lancer en mode Edit. Range une copie prête dans ServerStorage.DH_Import, ne supprime et ne remplace rien.
-- Généré par tools/studio/make_setup_dragons.py. Lire le compte rendu à la fin.
-- c : couleurs ; p : pièces (centre puis taille, en studs, depuis Body_Skin) ; h : articulations. xxR_ vaut aussi pour xxL_ (et xxR2_ pour xxL2_).
-- p et h décrivent le FBX (ailes à plat) ; o : rotations qui mettent ensuite les ailes en pose ouverte (aile droite).
local DATA = {
	{ name = "Emberwing", import = "Emberwing_S8",
		c = "Belly=255,191,89 Ember=206,41,44 Eye=255,206,39 Flame=255,206,63 Horn=253,239,209 Membrane=255,170,60 Mouth=89,18,29 Plates=77,56,61 Pupil=29,18,22 Rim=89,36,29 Shade=173,29,41 Shine=255,255,255 Skin=243,69,47 White=255,255,255",
		p = "Body_Belly=0,-.011,-.945,1.756,3.052,2.971 Body_Flame=0,.917,.292,.255,1.499,2.825 Body_Skin=0,0,0,2.37,2.846,4.2 Head_Belly=0,3.74,-.41,2.257,.547,.634 Head_Eye=0,1.974,-3.209,2.137,.637,.247 Head_Flame=0,2.857,-.996,1.435,2.579,3.344 Head_Mouth=.046,1.419,-3.224,1.983,.667,1.454 Head_Plates=0,2.965,-1.878,2.341,1.445,2.586 Head_Pupil=0,1.982,-3.265,1.939,.426,.144 Head_Rim=0,1.971,-3.185,2.169,.686,.258 Head_Shade=0,2.066,-2.056,4.596,.925,2.452 Head_Shine=0,2.013,-3.231,1.971,.464,.215 Head_Skin=0,1.732,-2.415,2.609,2.36,3.044 Head_White=0,1.671,-2.992,2.296,1.53,1.106 LegBR_Horn=1.077,-2.556,.43,.802,.35,.633 LegBR_Plates=1.082,-2.35,1.028,.896,.86,1.326 LegBR_Skin=.817,-1.002,.941,1.098,2.146,1.667 LegFR_Horn=1.152,-2.557,-1.88,.802,.348,.633 LegFR_Plates=1.156,-2.299,-1.276,.904,.993,1.345 LegFR_Skin=.974,-.887,-.966,.951,2.154,1.385 Tail1_Flame=0,-.103,2.544,.17,.684,1.784 Tail1_Skin=0,-.439,2,1.381,1.665,2.752 Tail2_Plates=0,1.529,3.446,.364,1.639,1.167 Tail2_Skin=0,.17,3.424,.629,2.314,1.488 WingR2_Ember=3.479,.39,-.206,1.654,.326,2.049 WingR2_Horn=2.094,.65,-.216,.407,.646,.333 WingR2_Membrane=3.231,.376,-.16,2.089,.316,2.08 WingR2_Skin=3.187,.396,-.149,2.415,.428,2.224 WingR_Ember=1.414,.316,.993,1.258,.132,.69 WingR_Membrane=1.33,.34,.598,1.719,.161,1.628 WingR_Skin=1.319,.43,-.13,2.073,.611,.713",
		h = "Head=0,.469,-1.565 Tail1=0,-.431,1.495 Tail2=0,-.671,3.055 LegFR=.9,-.611,-.965 LegBR=.81,-.791,.955 WingR=.555,.394,-.215 WingR2=2.187,.394,-.215",
		o = "arm=.58,.154,.815 hand=-.309,-.899,-.387" },
	{ name = "Solarius", import = "Solarius_S8",
		c = "Amber=249,137,39 Eye=48,149,255 Feather=255,218,115 Gold=253,179,53 Mouth=139,29,44 Plume=255,223,158 Pupil=18,22,56 Rim=129,69,29 Scale=239,188,115 Shine=255,255,255 Skin=249,240,223 Tongue=250,134,129 White=255,255,255",
		p = "Body_Gold=-.001,.881,.511,.251,1.802,2.759 Body_Plume=0,-.274,-.981,1.892,2.983,2.958 Body_Skin=0,0,0,2.727,3.652,4.471 Head_Amber=0,2.713,-2.966,2.401,.177,.538 Head_Eye=0,2.323,-3.282,2.221,.693,.278 Head_Feather=0,4.665,.562,3.991,2.71,1.97 Head_Gold=0,3.407,-1.072,3.719,3.676,4.154 Head_Mouth=0,1.563,-3.407,1.326,1.035,1.275 Head_Plume=0,1.082,-2.922,1.702,.694,1.433 Head_Pupil=0,2.333,-3.346,2.011,.463,.159 Head_Rim=0,2.32,-3.255,2.252,.744,.289 Head_Shine=0,2.364,-3.314,2.027,.48,.226 Head_Skin=0,2.017,-2.466,2.669,2.458,3.127 Head_Tongue=0,1.142,-3.401,.669,.251,.533 Head_White=0,2.085,-3.152,2.362,1.444,1.301 LegBR_Gold=1.216,-3.085,.262,.932,.389,.7 LegBR_Scale=1.216,-2.851,.947,1.03,.964,1.499 LegBR_Skin=.989,-1.394,.975,1.192,2.331,1.819 LegFR_Gold=1.321,-3.085,-2.092,.932,.389,.701 LegFR_Scale=1.319,-2.78,-1.426,1.036,1.105,1.467 LegFR_Skin=1.169,-1.016,-1.018,1.011,2.805,1.535 Tail1_Gold=0,-.681,2.702,.167,.831,1.153 Tail1_Skin=0,-1.031,2.383,1.671,2.253,3.006 Tail2_Feather=0,.122,4.936,.286,1.79,.543 Tail2_Gold=0,-.212,4.934,.237,1.136,1.572 Tail2_Skin=0,-1.264,4.063,.79,1.751,2.1 WingR2_Amber=3.553,.397,-.094,1.684,.368,2.8 WingR2_Feather=3.444,.387,-.037,1.848,.346,2.831 WingR2_Gold=3.351,.559,-.043,2.268,.685,3.023 WingR_Amber=1.465,.386,1.361,.983,.131,.882 WingR_Feather=1.551,.418,.888,1.943,.17,1.988 WingR_Skin=1.541,.511,-.002,2.364,.684,.804",
		h = "Head=0,1.118,-1.665 Tail1=0,-1.042,1.695 Tail2=0,-1.762,3.495 LegBR=.96,-.982,1.035 LegFR=1.08,-.382,-1.005 WingR=.66,.473,-.105 WingR2=2.521,.473,-.105",
		o = "arm=.682,.145,.718 hand=-.335,-1.056,-.381" },
	{ name = "Thornback", import = "Thornback_S8",
		c = "Belly=212,175,118 Eye=255,173,18 Horn=203,170,121 Leaf=97,162,47 Light=155,116,69 Membrane=132,182,56 Mouth=60,31,18 Plates=99,69,43 Pupil=22,18,7 Rim=82,48,13 Shade=48,82,41 Shine=255,255,255 Skin=75,116,56 Sprout=188,212,60 Thorn=234,206,158 White=255,250,236",
		p = "Body_Belly=0,-.153,-1.075,1.987,3.269,3.623 Body_Leaf=0,.57,.013,3.016,2.406,4.702 Body_Plates=0,.599,-.209,3.338,2.088,3.966 Body_Skin=0,0,0,2.869,3.257,5.085 Body_Sprout=0,.615,-1.225,3.099,2.41,1.856 Body_Thorn=0,.927,.08,1.542,1.914,3.929 Head_Eye=0,1.56,-3.638,1.859,.51,.26 Head_Horn=0,2.982,-2.297,3.288,2.527,1.049 Head_Leaf=0,1.359,-2.029,4.229,1.123,.943 Head_Light=0,.504,-3.756,2.212,.982,1.931 Head_Mouth=0,1.044,-3.855,2.163,.406,1.687 Head_Plates=0,1.857,-3.682,1.776,.841,1.484 Head_Pupil=0,1.564,-3.699,1.637,.376,.103 Head_Rim=0,1.558,-3.622,1.873,.554,.283 Head_Shade=0,1.537,-3.417,1.776,.836,.702 Head_Shine=0,1.586,-3.674,1.731,.318,.174 Head_Skin=0,1.21,-3.212,2.262,1.94,3.042 Head_Sprout=0,2.569,-2.262,4.152,3.311,1.134 Head_Thorn=0,.506,-3.006,2.327,.477,1.15 Head_White=0,1.536,-3.412,1.894,.763,.694 LegBR_Plates=1.384,-1.406,1.258,1.101,2.415,1.917 LegBR_Skin=1.14,-1.377,1.309,1.323,2.576,1.706 LegFR_Plates=1.609,-1.119,-1.168,1.144,3.008,2.16 LegFR_Skin=1.511,-1.096,-.999,1.266,3.138,1.964 Tail1_Leaf=0,-.599,2.877,1.257,.232,.604 Tail1_Plates=-.003,-.626,2.767,.296,.62,1.096 Tail1_Skin=0,-.879,2.561,1.71,1.992,3 Tail1_Thorn=-.005,-.482,2.847,.288,1.149,1.328 Tail2_Leaf=0,.02,5.833,2.58,1.923,1.042 Tail2_Light=.002,-.671,5.495,.626,.592,.649 Tail2_Plates=0,-1.163,4.345,1.001,1.634,2.304 Tail2_Skin=.003,-1.144,4.342,.887,1.456,2.621 Tail2_Sprout=0,.028,5.972,2.563,1.526,.872 WingR2_Membrane=3.008,.951,-.143,1.448,.17,.641 WingR2_Plates=2.916,.89,-.068,1.679,.424,.832 WingR2_Sprout=2.72,1.046,-.243,2.045,.367,.818 WingR2_Thorn=2.207,.945,-.339,.271,.287,.341 WingR_Membrane=1.762,.828,.233,2.017,.18,.851 WingR_Skin=1.536,.916,-.015,1.848,.568,.835 WingR_Sprout=1.824,.837,.277,1.811,.175,.733",
		h = "Head=0,.874,-2.11 Tail1=0,-.806,1.85 Tail2=0,-1.436,3.53 LegFR=1.38,-.266,-.85 LegBR=1.08,-.806,1.37 WingR=.855,.889,-.19 WingR2=2.285,.889,-.19",
		o = "arm=.674,.341,.564 hand=-.204,-.632,-.337" },
	{ name = "Voltwing", import = "Voltwing_S8",
		c = "Belly=255,236,162 Claw=249,243,223 Eye=13,196,237 Glow=111,239,255 Hem=255,191,13 Horn=255,226,89 Membrane=48,87,170 Mouth=48,22,48 Plates=41,47,103 Pupil=7,10,29 Rim=13,39,77 Shade=48,48,108 Shine=255,255,255 Skin=252,197,18 White=255,255,255",
		p = "Body_Belly=0,-.194,-.977,1.555,3.143,2.783 Body_Glow=0,.041,.348,.11,.495,1.559 Body_Horn=.001,.109,.474,.092,1.037,2.724 Body_Plates=0,.646,.004,1.053,1.981,3.275 Body_Skin=0,0,0,2.139,3.267,4.462 Head_Claw=0,1.249,-3.735,.72,.194,.38 Head_Eye=0,1.678,-3.008,1.393,.425,.256 Head_Glow=0,2.116,-2.784,.134,.134,.262 Head_Horn=0,2.129,-2.261,2.577,2.352,3.76 Head_Mouth=0,1.405,-3.444,.785,.372,1.352 Head_Plates=0,1.515,-2.528,2.412,1.468,2.32 Head_Pupil=0,1.682,-3.058,1.226,.316,.091 Head_Rim=0,1.677,-2.995,1.4,.463,.279 Head_Shade=0,1.653,-2.832,1.304,.73,.634 Head_Shine=0,1.701,-3.034,1.301,.278,.173 Head_Skin=0,1.488,-2.834,1.566,1.388,2.646 Head_White=0,1.65,-2.813,1.402,.668,.631 LegBR_Claw=1.038,-3.604,.597,.682,.257,.573 LegBR_Plates=1.034,-2.279,1.155,.773,2.962,1.33 LegBR_Skin=.734,-1.713,1.239,1.007,2.626,1.52 LegFR_Claw=.987,-3.592,-1.667,.707,.261,.605 LegFR_Plates=.99,-2.143,-1.027,.812,3.235,1.472 LegFR_Skin=.874,-1.314,-.769,.855,2.314,1.345 Tail1_Glow=0,-.601,2.245,.11,.573,1.034 Tail1_Horn=.001,-.759,2.694,.068,.801,1.363 Tail1_Plates=0,-.712,2.752,.6,1.069,2.339 Tail1_Skin=0,-.94,2.615,1.409,1.529,3.088 Tail2_Glow=0,.605,5.646,.243,.331,.241 Tail2_Horn=0,.672,5.713,1.17,1.592,.511 Tail2_Plates=-.003,.096,5.769,.349,.308,.398 Tail2_Skin=0,-.732,4.692,.493,1.947,2.328 WingR2_Claw=2.15,.215,-.398,.221,.29,.33 WingR2_Hem=3.321,.181,.19,1.364,.241,.828 WingR2_Membrane=3.085,.178,.191,1.799,.231,.886 WingR2_Skin=3.037,.158,.129,2.037,.334,1.087 WingR_Hem=1.555,.066,.59,1.886,.188,.639 WingR_Membrane=1.551,.075,.347,1.932,.218,1.196 WingR_Skin=1.408,.159,.019,1.841,.479,.943",
		h = "Head=0,1.159,-1.868 Tail1=0,-.851,1.672 Tail2=0,-1.451,3.832 LegFR=.87,-.941,-.758 LegBR=.75,-1.031,1.282 WingR=.69,.154,-.248 WingR2=2.188,.154,-.248",
		o = "arm=.577,.408,.613 hand=-.147,-.475,-.313" },
	{ name = "Frostbite", import = "Frostbite_S8",
		c = "Belly=197,223,243 Claw=206,231,255 Eye=25,132,243 Frost=226,240,253 Glow=179,246,255 Hem=246,252,255 Ice=66,191,246 Membrane=111,182,236 Mouth=39,47,80 Plates=41,69,118 Pupil=7,10,34 Rim=13,36,82 Shade=77,115,162 Shine=255,255,255 Skin=101,158,206 White=243,250,255",
		p = "Body_Belly=0,-.171,-.926,2.109,3.292,3.769 Body_Frost=0,.854,-.059,2.765,2.449,3.689 Body_Ice=0,1.852,.019,.351,1.023,2.473 Body_Skin=0,0,0,3.319,4.004,5.003 Head_Eye=0,1.67,-3.396,1.715,.476,.255 Head_Frost=0,2.05,-2.729,2.089,.664,1.859 Head_Glow=0,2.007,-3.44,.133,.227,.169 Head_Ice=0,1.755,-2.646,3.153,3.226,3.106 Head_Mouth=0,1.203,-3.656,1.797,.459,1.614 Head_Pupil=0,1.673,-3.455,1.518,.359,.1 Head_Rim=0,1.669,-3.381,1.727,.517,.278 Head_Shade=0,1.659,-3.195,1.644,.78,.681 Head_Shine=0,1.693,-3.43,1.6,.304,.167 Head_Skin=0,1.362,-3.005,2.249,1.818,2.89 Head_White=0,1.653,-3.179,1.743,.731,.678 LegBR_Claw=1.195,-3.03,.914,.877,.362,.671 LegBR_Frost=1.163,-1.628,1.623,.864,1.773,1.499 LegBR_Ice=1.424,-1.597,1.863,.366,1.271,1.323 LegBR_Plates=1.201,-2.828,1.562,1.019,.84,1.505 LegBR_Skin=.941,-1.537,1.572,1.174,1.742,1.559 LegFR_Claw=1.558,-3.002,-1.763,1.064,.419,.77 LegFR_Frost=1.597,-.896,-.766,1.004,2.822,1.324 LegFR_Ice=1.907,-1.011,-.313,.404,1.292,.889 LegFR_Plates=1.554,-2.738,-1.103,1.232,1.02,1.643 LegFR_Skin=1.446,-.886,-.734,1.161,2.684,1.73 Tail1_Frost=-.005,-.934,2.807,.486,.809,1.508 Tail1_Ice=0,-.933,3.19,.211,.849,1.206 Tail1_Skin=0,-1.283,2.648,1.667,1.951,3.053 Tail2_Glow=-.002,-1.041,5.76,.194,.195,.237 Tail2_Ice=0,-.908,6.09,1.474,1.508,1.424 Tail2_Plates=.001,-1.388,5.49,.543,.526,.711 Tail2_Skin=0,-1.667,4.547,.871,1.231,2.764 WingR2_Frost=3.217,1.245,.376,2.01,.417,1.164 WingR2_Hem=3.572,1.297,.424,1.274,.191,.796 WingR2_Ice=2.369,1.312,-.183,.235,.282,.395 WingR2_Membrane=3.298,1.291,.43,1.767,.206,.867 WingR_Hem=1.863,1.166,.87,1.995,.185,.701 WingR_Membrane=1.849,1.167,.606,2.103,.228,1.216 WingR_Skin=1.635,1.267,.237,1.923,.553,.923",
		h = "Head=0,.952,-1.979 Tail1=0,-1.148,1.981 Tail2=0,-1.838,3.661 LegFR=1.38,-.368,-.719 LegBR=.93,-1.358,1.591 WingR=.9,1.252,.001 WingR2=2.417,1.252,.001",
		o = "arm=.619,.392,.596 hand=-.131,-.442,-.299" },
}
local NEON = { Glow = true, Shine = true }
local TOLERANCE = 0.08
local SS, CH = game:GetService("ServerStorage"), game:GetService("ChangeHistoryService")
assert(not game:GetService("RunService"):IsRunning(), "À lancer en mode Edit")
local report = {}
local function log(...)
	table.insert(report, string.format(...))
end

local function read(text)
	local out, count = {}, 0
	for name, list in string.gmatch(text, "([%w_]+)=(%S+)") do
		local v = {}
		for _, n in ipairs(string.split(list, ",")) do
			table.insert(v, tonumber(n))
		end
		local left = string.gsub(name, "^(%a+)R(2?)_", "%1L%2_")
		left = string.gsub(left, "^(%a+)R(2?)$", "%1L%2")
		out[name] = v
		count += 1
		if left ~= name then
			out[left] = { -v[1], v[2], v[3], v[4], v[5], v[6] }
			count += 1
		end
	end
	return out, count
end

local ROTATIONS, AXES = {}, { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }
for _, x in ipairs(AXES) do
	for _, y in ipairs(AXES) do
		if math.abs(x:Dot(y)) < 0.5 then
			table.insert(ROTATIONS, CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y)))
		end
	end
end

local function setup(data, folder)
	local species = data.name
	assert(not folder:FindFirstChild(species), "déjà présent dans DH_Import : le déplacer ou le renommer d'abord")
	local colors, hinges = read(data.c), read(data.h)
	local pieces, count = read(data.p)
	-- le modèle importé (celui du dessus si l'importeur en emboîte deux du même nom)
	local source
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name == data.import and d:FindFirstChildWhichIsA("MeshPart", true) then
			if not (source and d:IsDescendantOf(source)) then
				assert(not source, "plusieurs modèles " .. data.import .. " dans Workspace : n'en garder qu'un")
				source = d
			end
		end
	end
	assert(source, "aucun modèle " .. data.import .. " dans Workspace")
	-- noms et nombre des pièces
	local parts, bad, n = {}, {}, 0
	for _, p in ipairs(source:GetDescendants()) do
		if p:IsA("MeshPart") then
			n += 1
			if not pieces[p.Name] or parts[p.Name] then
				table.insert(bad, (parts[p.Name] and "en double " or "inconnue ") .. p.Name)
			end
			parts[p.Name] = p
		end
	end
	for name in pairs(pieces) do
		if not parts[name] then
			table.insert(bad, "absente " .. name)
		end
	end
	assert(#bad == 0 and n == count, n .. " pièces pour " .. count .. " attendues ; " .. table.concat(bad, ", "))
	-- orientation et échelle de l'import, par moindres carrés
	local from, to = Vector3.zero, Vector3.zero
	for name, p in pairs(parts) do
		local d = pieces[name]
		from += p.Position / n
		to += Vector3.new(d[1], d[2], d[3]) / n
	end
	local best, rotation, scale = math.huge, nil, nil
	for _, r in ipairs(ROTATIONS) do
		local cross, square, total = 0, 0, 0
		for name, p in pairs(parts) do
			local d = pieces[name]
			local a, b = r * (p.Position - from), Vector3.new(d[1], d[2], d[3]) - to
			cross += a:Dot(b)
			square += a:Dot(a)
			total += b:Dot(b)
		end
		if square > 0 and cross > 0 and total - cross * cross / square < best then
			best, rotation, scale = total - cross * cross / square, r, cross / square
		end
	end
	assert(rotation, "orientation introuvable")
	-- copies propres dans un Model neuf ; le clone garde le maillage, donc les dégradés peints en couleurs de sommets
	local model, origin, worst, worstName = Instance.new("Model"), parts.Body_Skin.Position, 0, ""
	model.Name = species
	for name, p in pairs(parts) do
		local d, kind = pieces[name], string.match(name, "_(%w+)$")
		local copy, rgb = p:Clone(), colors[kind]
		copy:ClearAllChildren()
		copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery = true, false, false, false
		copy.TextureID, copy.Transparency, copy.Reflectance = "", 0, 0
		copy.PivotOffset = CFrame.identity
		copy.Size = p.Size * scale
		local at = rotation * (p.Position - origin) * scale
		copy.CFrame = CFrame.new(at) * rotation * p.CFrame.Rotation
		copy.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		copy.Material = if NEON[kind] then Enum.Material.Neon else Enum.Material.SmoothPlastic
		copy.Parent = model
		local x, y, z = copy.CFrame.XVector * copy.Size.X, copy.CFrame.YVector * copy.Size.Y, copy.CFrame.ZVector * copy.Size.Z
		local size = x:Abs() + y:Abs() + z:Abs()
		local gap = math.max((at - Vector3.new(d[1], d[2], d[3])).Magnitude, (size - Vector3.new(d[4], d[5], d[6])).Magnitude)
		if gap > worst then
			worst, worstName = gap, name
		end
	end
	if worst > TOLERANCE then
		model:Destroy()
		error(string.format("%s décalée ou déformée de %.3f stud (miroir, fusion ou autre version ?)", worstName, worst), 0)
	end
	-- l'import est contrôlé dans la pose à plat ; les ailes passent maintenant en pose ouverte (bras, puis main)
	if data.o then
		local o = read(data.o)
		for letter, side in pairs({ R = 1, L = -1 }) do
			local arm, hand = "Wing" .. letter, "Wing" .. letter .. "2"
			local s, w = hinges[arm], hinges[hand]
			local shoulder, wrist = Vector3.new(s[1], s[2], s[3]), Vector3.new(w[1], w[2], w[3])
			local function around(at, a)
				return CFrame.new(at) * CFrame.Angles(a[1], side * a[2], side * a[3]) * CFrame.new(-at)
			end
			local open = around(shoulder, o.arm)
			local openHand = open * around(wrist, o.hand)
			for _, p in ipairs(model:GetChildren()) do
				local group = string.match(p.Name, "^(%w+)_")
				if group == arm then
					p.CFrame = open * p.CFrame
				elseif group == hand then
					p.CFrame = openHand * p.CFrame
				end
			end
			local moved = open * wrist
			hinges[hand] = { moved.X, moved.Y, moved.Z }
		end
		log("%s : ailes mises en pose ouverte", species)
	end
	local body, h = model:FindFirstChild("Body_Skin"), 0
	body.PivotOffset = body.CFrame.Rotation:Inverse()
	model.PrimaryPart = body
	for group, v in pairs(hinges) do
		local a = Instance.new("Attachment")
		a.Name = "Hinge_" .. group
		a.CFrame = body.CFrame:Inverse() * CFrame.new(v[1], v[2], v[3])
		a.Parent = body
		h += 1
	end
	model.Parent = folder
	local _, s = model:GetBoundingBox()
	log("%s : prêt, %d pièces, %d articulations, échelle x%.5f, écart max %.4f stud (%s), GetScale %.3f, taille %.2f x %.2f x %.2f",
		species, n, h, scale, worst, worstName, model:GetScale(), s.X, s.Y, s.Z)
	-- le dragon actuel est seulement comparé
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("DragonHavenAssets")
	local current = assets and assets:FindFirstChild("Dragons") and assets.Dragons:FindFirstChild(species)
	for _, d in ipairs(current and current:GetDescendants() or {}) do
		local hinge = d:IsA("Attachment") and string.match(d.Name, "^Hinge_(.+)")
		local new = hinge and body:FindFirstChild(d.Name)
		if hinge and not new then
			log("  articulation de l'actuel absente ici : %s", d.Name)
		elseif not hinge and not d:IsA("BasePart") then
			log("  à recopier si utile : %s %s", d.ClassName, d.Name)
		end
	end
end

local recording = CH:TryBeginRecording("Dragon Haven : dragons S8")
local folder = SS:FindFirstChild("DH_Import") or Instance.new("Folder")
folder.Name, folder.Parent = "DH_Import", SS
for _, data in ipairs(DATA) do
	local ok, why = pcall(setup, data, folder)
	if not ok then
		log("%s : ARRÊT, rien n'a été créé. %s", data.name, tostring(why))
	end
end
if recording then
	CH:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local text = table.concat(report, "\n")
print(text)
return text
