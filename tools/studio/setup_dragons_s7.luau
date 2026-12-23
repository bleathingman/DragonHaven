-- Dragon Haven : prépare les dragons importés (File > Import 3D, sans fusion, dans Workspace, nom du FBX conservé).
-- À lancer en mode Edit. Range une copie prête dans ServerStorage.DH_Import, ne supprime et ne remplace rien.
-- Généré par tools/studio/make_setup_dragons_s7.py. Lire le compte rendu à la fin.
-- c : couleurs ; p : pièces (centre puis taille, en studs, depuis Body_Skin) ; h : articulations. xxR_ vaut aussi pour xxL_.
local DATA = {
	{ name = "Stonehorn", import = "Stonehorn_S7",
		c = "Belly=255,221,166 Crystal=255,188,33 Eye=255,197,39 Horn=253,234,197 Light=221,175,125 Mouth=75,29,25 Plates=108,77,62 Pupil=29,18,13 Rim=89,48,22 Shade=124,73,47 Shine=255,255,255 Skin=163,108,69 White=255,255,253",
		p = "Body_Belly=0,-.18,-1.07,2.063,3.562,3.628 Body_Crystal=-.001,.628,.959,.34,1.727,3.248 Body_Light=0,.286,.391,1.516,2.388,3.74 Body_Plates=0,.442,.438,2.001,2.204,3.759 Body_Skin=0,0,0,2.809,3.969,4.929 Head_Crystal=0,3.512,-.569,2.664,.552,.631 Head_Eye=0,2.145,-3.831,2.168,.624,.241 Head_Horn=0,2.165,-2.716,3.31,2.629,4.004 Head_Light=0,.791,-3.725,2.476,.744,1.845 Head_Mouth=0,1.388,-3.859,2.295,.778,1.743 Head_Plates=0,2.367,-3.323,2.276,.439,1.372 Head_Pupil=0,2.152,-3.89,1.959,.397,.131 Head_Rim=0,2.142,-3.807,2.197,.671,.248 Head_Shade=0,2.405,-3.524,2.128,.468,.824 Head_Shine=0,2.181,-3.856,2,.443,.2 Head_Skin=0,1.618,-3.019,2.6,2.354,3.393 Head_White=0,1.758,-3.785,2.316,1.68,1.343 LegBR_Horn=1.259,-2.866,.444,.924,.369,.651 LegBR_Skin=1.093,-1.848,1.168,1.351,2.508,1.706 LegFR_Crystal=2.028,.357,-.915,.41,.54,.308 LegFR_Horn=1.649,-2.823,-2.095,1.117,.463,.744 LegFR_Light=1.901,.058,-.921,.634,.905,1.006 LegFR_Plates=1.717,-.066,-.935,.981,1.169,1.308 LegFR_Skin=1.593,-1.295,-1.16,1.322,3.647,2.078 Tail1_Crystal=0,-.844,2.931,.201,.524,.98 Tail1_Light=0,-1.089,2.771,.732,.877,1.081 Tail1_Plates=0,-1.006,2.774,.937,.716,1.189 Tail1_Skin=0,-1.22,2.492,1.65,1.93,2.785 Tail2_Crystal=.001,-.219,5.84,1.754,1.042,1.113 Tail2_Light=0,-.241,5.397,.955,.328,.929 Tail2_Plates=0,-.699,5.353,1.503,1.14,1.199 Tail2_Skin=0,-1.376,4.134,.909,1.591,2.676",
		h = "Head=0,.381,-1.908 Tail1=0,-1.239,1.872 Tail2=0,-1.719,3.312 LegFR=1.38,-.279,-1.008 LegBR=.99,-1.359,1.212" },
	{ name = "Solarius", import = "Solarius_S7",
		c = "Amber=249,137,39 Eye=48,149,255 Feather=255,218,115 Gold=253,179,53 Mouth=139,29,44 Plume=255,223,158 Pupil=18,22,56 Rim=129,69,29 Scale=239,188,115 Shine=255,255,255 Skin=249,240,223 Tongue=250,134,129 White=255,255,255",
		p = "Body_Gold=-.001,.881,.511,.251,1.802,2.759 Body_Plume=0,-.274,-.981,1.892,2.983,2.958 Body_Skin=0,0,0,2.727,3.652,4.471 Head_Amber=0,2.713,-2.966,2.401,.177,.538 Head_Eye=0,2.323,-3.282,2.221,.693,.278 Head_Feather=0,4.665,.562,3.991,2.71,1.97 Head_Gold=0,3.407,-1.072,3.719,3.676,4.154 Head_Mouth=0,1.563,-3.407,1.326,1.035,1.275 Head_Plume=0,1.082,-2.922,1.702,.694,1.433 Head_Pupil=0,2.333,-3.346,2.011,.463,.159 Head_Rim=0,2.32,-3.255,2.252,.744,.289 Head_Shine=0,2.364,-3.314,2.027,.48,.226 Head_Skin=0,2.017,-2.466,2.669,2.458,3.127 Head_Tongue=0,1.142,-3.401,.669,.251,.533 Head_White=0,2.085,-3.152,2.362,1.444,1.301 LegBR_Gold=1.216,-3.085,.262,.932,.389,.7 LegBR_Scale=1.216,-2.851,.947,1.03,.964,1.499 LegBR_Skin=.989,-1.394,.975,1.192,2.331,1.819 LegFR_Gold=1.321,-3.085,-2.092,.932,.389,.701 LegFR_Scale=1.319,-2.78,-1.426,1.036,1.105,1.467 LegFR_Skin=1.169,-1.016,-1.018,1.011,2.805,1.535 Tail1_Gold=0,-.681,2.702,.167,.831,1.153 Tail1_Skin=0,-1.031,2.383,1.671,2.253,3.006 Tail2_Feather=0,.122,4.936,.286,1.79,.543 Tail2_Gold=0,-.212,4.934,.237,1.136,1.572 Tail2_Skin=0,-1.264,4.063,.79,1.751,2.1 WingR_Amber=1.971,1.479,-.139,3.106,2.936,.608 WingR_Feather=2.203,1.43,-.113,2.166,2.052,.403 WingR_Gold=2.837,1.617,-.062,1.64,2.968,.787 WingR_Skin=1.265,.956,.017,2.302,2.06,.899",
		h = "Head=0,1.118,-1.665 Tail1=0,-1.042,1.695 Tail2=0,-1.762,3.495 LegBR=.96,-.982,1.035 LegFR=1.08,-.382,-1.005 WingR=.66,.398,-.045" },
	{ name = "Emberwing", import = "Emberwing_S7",
		c = "Belly=255,191,89 Ember=206,41,44 Eye=255,206,39 Flame=255,206,63 Horn=253,239,209 Membrane=255,170,60 Mouth=89,18,29 Plates=77,56,61 Pupil=29,18,22 Rim=89,36,29 Shade=173,29,41 Shine=255,255,255 Skin=243,69,47 White=255,255,255",
		p = "Body_Belly=0,-.011,-.945,1.756,3.052,2.971 Body_Flame=0,.917,.292,.255,1.499,2.825 Body_Skin=0,0,0,2.37,2.846,4.2 Head_Belly=0,3.74,-.41,2.257,.547,.634 Head_Eye=0,1.974,-3.209,2.137,.637,.247 Head_Flame=0,2.857,-.996,1.435,2.579,3.344 Head_Mouth=.046,1.419,-3.224,1.983,.667,1.454 Head_Plates=0,2.965,-1.878,2.341,1.445,2.586 Head_Pupil=0,1.982,-3.265,1.939,.426,.144 Head_Rim=0,1.971,-3.185,2.169,.686,.258 Head_Shade=0,2.066,-2.056,4.596,.925,2.452 Head_Shine=0,2.013,-3.231,1.971,.464,.215 Head_Skin=0,1.732,-2.415,2.609,2.36,3.044 Head_White=0,1.671,-2.992,2.296,1.53,1.106 LegBR_Horn=1.077,-2.556,.43,.802,.35,.633 LegBR_Plates=1.082,-2.35,1.028,.896,.86,1.326 LegBR_Skin=.817,-1.002,.941,1.098,2.146,1.667 LegFR_Horn=1.152,-2.557,-1.88,.802,.348,.633 LegFR_Plates=1.156,-2.299,-1.276,.904,.993,1.345 LegFR_Skin=.974,-.887,-.966,.951,2.154,1.385 Tail1_Flame=0,-.103,2.544,.17,.684,1.784 Tail1_Skin=0,-.439,2,1.381,1.665,2.752 Tail2_Plates=0,1.529,3.446,.364,1.639,1.167 Tail2_Skin=0,.17,3.424,.629,2.314,1.488 WingR_Ember=2.266,1.692,-.151,2.656,2.329,.649 WingR_Horn=1.858,1.692,.066,.289,.642,.333 WingR_Membrane=2.415,1.576,-.131,1.863,1.662,.47 WingR_Skin=1.908,1.436,-.054,3.627,3.083,.873",
		h = "Head=0,.469,-1.565 Tail1=0,-.431,1.495 Tail2=0,-.671,3.055 LegFR=.9,-.611,-.965 LegBR=.81,-.791,.955 WingR=.51,.229,-.125" },
	{ name = "Aquafin", import = "Aquafin_S7",
		c = "Belly=229,249,253 Eye=255,200,48 Fin=39,226,218 Glow=149,255,246 Horn=254,249,240 Mouth=124,29,75 Pupil=18,22,53 Rim=29,48,111 Shade=39,85,173 Shine=255,255,255 Skin=48,158,243 Tongue=250,144,158 White=255,255,255",
		p = "Body_Belly=0,-.243,-.978,1.892,3.535,3.075 Body_Fin=0,.364,.666,.26,1.896,2.26 Body_Glow=0,-.663,-.046,2.411,.826,1.355 Body_Skin=0,0,0,2.7,4.126,4.412 Head_Belly=0,1.404,-2.988,1.881,.684,1.573 Head_Eye=0,2.678,-3.24,2.348,.67,.343 Head_Fin=0,2.679,-.861,5.667,.648,.968 Head_Glow=0,3.376,-2.424,.94,.195,.647 Head_Horn=0,3.742,-1.177,1.996,1.284,1.796 Head_Mouth=0,1.778,-3.322,1.567,.596,.763 Head_Pupil=0,2.576,-3.584,2.164,.705,.777 Head_Rim=0,2.67,-3.219,2.377,.72,.372 Head_Shade=0,2.995,-2.865,2.301,.298,.785 Head_Shine=0,2.733,-3.268,2.151,.46,.305 Head_Skin=0,2.301,-2.449,4.762,2.383,3.111 Head_Tongue=0,1.531,-3.573,.355,.058,.093 Head_White=0,2.563,-2.943,2.449,1.068,.923 LegFR_Fin=1.914,-1.833,-2.049,1.207,.686,1.836 LegFR_Skin=1.275,-.707,-1.341,1.286,1.856,1.349 Tail1_Fin=0,-.924,2.423,.133,.494,.936 Tail1_Skin=0,-1.287,2.214,1.6,1.584,3.005 Tail2_Fin=0,.752,5.505,3.384,.444,.592 Tail2_Shade=0,.305,5.156,2.301,1.198,.758 Tail2_Skin=0,-.863,3.978,.678,1.861,2.094 WingR_Fin=3.353,1.114,.311,.88,1.223,1.407 WingR_Glow=2.143,.302,-.076,.638,.6,.6 WingR_Shade=2.141,.288,-.071,1.009,.82,.887 WingR_Skin=1.681,.059,-.168,2.762,2.12,1.749",
		h = "Head=0,1.183,-1.596 Tail1=0,-1.367,1.524 Tail2=0,-1.427,3.324 LegFR=1.02,-.437,-1.356 WingR=.99,-.317,-.396" },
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
		local left = string.gsub(name, "^(%a+)R_", "%1L_")
		left = string.gsub(left, "^(%a+)R$", "%1L")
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
	-- le dragon actuel (V1 ou S5) est seulement comparé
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

local recording = CH:TryBeginRecording("Dragon Haven : dragons S7")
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
