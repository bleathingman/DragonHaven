# Dragon Haven : génère setup_dragons_<version>.luau, la mise en place de dragons dans Studio, en version compacte
# (le script est collé à la main).
# Pour raccourcir les données : la matière vient de la fin du nom (Body_Skin -> Skin), le Neon d'une liste de noms,
# et chaque pièce ou articulation de gauche est le miroir de celle de droite (contrôlé ici avant d'écrire).
# Les couleurs de sommets (dégradés) sont dans le maillage des FBX et multiplient Color : le script ne les touche pas,
# il laisse seulement TextureID vide. Sans elles, les couleurs posées ici suffisent.
# Ailes en deux segments : le FBX les a à plat (contrôle de l'import), le script les met ensuite en pose ouverte
# (bloc "open" du _rig.json). Un _rig.json sans "open", "close" et "flap" est refusé.
# DH_MODELS : dossier des _rig.json et _colors.json (assets/models sinon) ; DH_SETUP_OUT : dossier de sortie.
# Usage : blender --background --factory-startup --python make_setup_dragons.py -- S8 Emberwing Solarius Thornback Voltwing Frostbite
# (les S7 en jeu : -- S7 Stonehorn Solarius Emberwing Aquafin)
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.environ.get("DH_MODELS") or os.path.join(HERE, "..", "..", "assets", "models")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
assert len(ARGS) > 1 and re.fullmatch(r"S\d+", ARGS[0]), "usage : make_setup_dragons.py -- S8 Espece [Espece...]"
VERSION, NAMES = ARGS[0], ARGS[1:]
TEMPLATE = r"""-- Dragon Haven : prépare les dragons importés (File > Import 3D, sans fusion, dans Workspace, nom du FBX conservé).
-- À lancer en mode Edit. Range une copie prête dans ServerStorage.DH_Import, ne supprime et ne remplace rien.
-- Généré par tools/studio/make_setup_dragons.py. Lire le compte rendu à la fin.
-- c : couleurs ; p : pièces (centre puis taille, en studs, depuis Body_Skin) ; h : articulations. xxR_ vaut aussi pour xxL_ (et xxR2_ pour xxL2_).
-- p et h décrivent le FBX (ailes à plat) ; o : rotations qui mettent ensuite les ailes en pose ouverte (aile droite).
local DATA = {
@DATA@}
local NEON = { @NEON@ }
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

local recording = CH:TryBeginRecording("Dragon Haven : dragons @VERSION@")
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
"""


def num(v):
    s = f"{round(v, 3) + 0.0:.3f}".rstrip("0").rstrip(".")
    return s.replace("-0.", "-.") if s.startswith("-0.") else s[1:] if s.startswith("0.") else s


def table(d):
    return " ".join(f"{n}=" + ",".join(num(x) for x in v) for n, v in d.items())


def right_only(d, what):
    """Retire les entrées de gauche après avoir vérifié qu'elles sont le miroir exact de celles de droite."""
    out = {}
    for n, v in d.items():
        g, _, m = n.partition("_")
        if g.startswith(("Wing", "Leg")):
            limb, side, segment = re.fullmatch(r"(Wing|Leg[FB])([LR])(2?)", g).groups()
            other = d[limb + ("L" if side == "R" else "R") + segment + ("_" + m if m else "")]
            gap = max(abs(a - b) for a, b in zip(v, [-other[0], *other[1:]]))
            assert gap < .002, (what, n, gap)
            if side == "L":
                continue
        out[n] = v
    return out


out, neon = "", set()
plain = set()
for species in NAMES:
    stem = f"{species}_{VERSION}"
    rig = json.load(open(os.path.join(MODELS, stem + "_rig.json"), encoding="utf-8"))
    col = json.load(open(os.path.join(MODELS, stem + "_colors.json"), encoding="utf-8"))
    B, k = rig["bounds"], col["studsPerUnit"]
    two_segments = "WingR2" in rig["hinges"]
    if two_segments:
        missing = [key for key in ("open", "close", "flap") if key not in rig]
        if missing:
            print(f"[setup] REFUS : {stem}_rig.json n'a pas encore {', '.join(missing)} (ancien export). "
                  "Ré-exporter le modèle (pose à plat, ailes S8 version 3) puis relancer. Rien n'a été écrit.")
            sys.exit(2)
        for segment, group in (("arm", "WingR"), ("hand", "WingR2")):
            unknown = [m for m in rig["close"][segment]["parts"] if f"{group}_{m}" not in B]
            if unknown:
                print(f"[setup] attention : {stem} close.{segment} cite des pièces absentes : {unknown}")
    elif VERSION != "S7" and "WingR" in rig["hinges"]:
        print(f"[setup] REFUS : {stem} a des ailes d'un seul tenant (pas de WingR2). Rien n'a été écrit.")
        sys.exit(2)
    o = [(B["Body_Skin"]["min"][i] + B["Body_Skin"]["max"][i]) / 2 for i in range(3)]
    # Blender (x, y, z) -> Roblox (x, z, -y)
    game = lambda p: [k * (p[0] - o[0]), k * (p[2] - o[2]), -k * (p[1] - o[1])]
    pieces = {n: game([(b["min"][i] + b["max"][i]) / 2 for i in range(3)]) + [k * (b["max"][i] - b["min"][i]) for i in (0, 2, 1)]
              for n, b in sorted(B.items())}
    used = sorted({n.split("_", 1)[1] for n in B})
    for m in used:
        (neon if col["materials"][m]["material"] == "Neon" else plain).add(m)
    out += f'\t{{ name = "{species}", import = "{stem}",\n'
    out += f'\t\tc = "{table({m: col["materials"][m]["color"] for m in used})}",\n'
    out += f'\t\tp = "{table(right_only(pieces, stem))}",\n'
    out += f'\t\th = "{table(right_only({g: game(h) for g, h in rig["hinges"].items()}, stem))}"'
    if two_segments:
        out += f',\n\t\to = "{table({s: rig["open"][s] for s in ("arm", "hand")})}"'
    out += " },\n"
assert not neon & plain, neon & plain
path = os.path.join(os.environ.get("DH_SETUP_OUT", HERE), f"setup_dragons_{VERSION.lower()}.luau")
text = TEMPLATE.replace("@VERSION@", VERSION).replace("@DATA@", out).replace("@NEON@", ", ".join(f"{m} = true" for m in sorted(neon)))
open(path, "w", encoding="utf-8", newline="\n").write(text)
print("[setup] ok", len(text), "caracteres,", text.count("\n"), "lignes, neon", sorted(neon))
