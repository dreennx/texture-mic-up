--==============================================================
-- 🌳 REALISTIC PARK CONVERTER v7.2 — CLASSIFICACIÓN SEMÁNTICA MEJORADA
-- Corregido para evitar colores locos y mantener look profesional
--==============================================================

local Workspace = game:GetService("Workspace")
local Lighting  = game:GetService("Lighting")
local Players   = game:GetService("Players")

--========================== CONFIG ============================
local CONFIG = {
    colorJitter      = 2,    -- REDUCIDO: era 6, demasiado colorido

    flatMaxHeight    = 4,
    grassMinFootprint= 200,
    pathMaxWidth     = 24,
    pathMinRatio     = 2.5,
    wallMinHeight    = 8,
    wallRatio        = 1.4,
    panelMaxThick    = 4,
    poleMaxWidth     = 3,
    benchMax         = 10,
    furnitureMax     = 42,

    baseplateMinFootprint = 8000,
    baseplateRelFraction  = 0.35,
    baseplateBand         = 30,

    satThreshold     = 0.30,
    valThreshold     = 0.18,

    groundBand       = 6,
    skipTransparent  = 0.95,
    pausePerParts    = 600,

    waterGrid        = 16,
    foliageMaxSize   = 18,

    doLighting       = true,
    doTerrain        = true,
    terrainTile      = 256,
    terrainMaxTiles  = 600,
}

local PALETTE = {
    grassA    = Color3.fromRGB(96, 150, 76),
    grassB    = Color3.fromRGB(108, 160, 84),
    grassC    = Color3.fromRGB(86, 138, 70),
    grassD    = Color3.fromRGB(100, 154, 80),
    hedge     = Color3.fromRGB(74, 120, 62),
    foliage   = Color3.fromRGB(68, 116, 58),
    trunk     = Color3.fromRGB(96, 66, 42),
    dirt      = Color3.fromRGB(112, 88, 62),
    path      = Color3.fromRGB(178, 176, 170),
    sidewalk  = Color3.fromRGB(158, 156, 150),
    concrete  = Color3.fromRGB(198, 196, 190),
    concrete2 = Color3.fromRGB(176, 176, 172),
    brick     = Color3.fromRGB(150, 78, 60),
    woodLight = Color3.fromRGB(165, 124, 82),
    stone     = Color3.fromRGB(126, 124, 120),
    stoneLt   = Color3.fromRGB(150, 148, 144),
    glass     = Color3.fromRGB(204, 224, 233),
    water     = Color3.fromRGB(46, 116, 172),
    coping    = Color3.fromRGB(150, 148, 144),
    sand      = Color3.fromRGB(196, 178, 132),
    metal     = Color3.fromRGB(150, 152, 156),
    fabric    = Color3.fromRGB(120, 124, 132),
    spawn     = Color3.fromRGB(150, 150, 146),
    neutral   = Color3.fromRGB(190, 188, 182),
}

--========================== HELPERS ===========================
local rng = Random.new()
local function clamp255(n) return math.clamp(n, 0, 255) end
local function jitter(c)
    local j = CONFIG.colorJitter
    if j <= 0 then return c end
    return Color3.fromRGB(
        clamp255(c.R*255 + rng:NextInteger(-j, j)),
        clamp255(c.G*255 + rng:NextInteger(-j, j)),
        clamp255(c.B*255 + rng:NextInteger(-j, j)))
end
local function sortedDims(size)
    local d = {size.X, size.Y, size.Z}; table.sort(d); return d[1], d[2], d[3]
end
local function hueName(h, s, v)
    if s < 0.12 then return (v < 0.28 and "darkgray") or "gray" end
    h = h * 360
    if h < 18 or h >= 345 then return "red"
    elseif h < 45  then return "orange"
    elseif h < 70  then return "yellow"
    elseif h < 160 then return "green"
    elseif h < 200 then return "cyan"
    elseif h < 255 then return "blue"
    else return "purple" end
end
local function pickGrass()
    local o = {PALETTE.grassA, PALETTE.grassB, PALETTE.grassC, PALETTE.grassD}
    return o[rng:NextInteger(1, #o)]
end

-- Decisiones reutilizables
local DEC = {
    grass   = function() return {mat=Enum.Material.Grass,      color=pickGrass()} end,
    hedge   = function() return {mat=Enum.Material.LeafyGrass,  color=PALETTE.hedge} end,
    foliage = function() return {mat=Enum.Material.LeafyGrass,  color=PALETTE.foliage} end,
    trunk   = function() return {mat=Enum.Material.Wood,        color=PALETTE.trunk} end,
    concrete= function() return {mat=Enum.Material.Concrete,    color=PALETTE.concrete} end,
    sidewalk= function() return {mat=Enum.Material.Concrete,    color=PALETTE.sidewalk} end,
    path    = function() return {mat=Enum.Material.Concrete,    color=PALETTE.path} end,
    stone   = function() return {mat=Enum.Material.Slate,       color=PALETTE.stone} end,
    rock    = function() return {mat=Enum.Material.Rock,        color=PALETTE.stone} end,
    brick   = function() return {mat=Enum.Material.Brick,       color=PALETTE.brick} end,
    wood    = function() return {mat=Enum.Material.WoodPlanks,  color=PALETTE.woodLight} end,
    metal   = function() return {mat=Enum.Material.Metal,       color=PALETTE.metal} end,
    glass   = function() return {mat=Enum.Material.Glass,       color=PALETTE.glass, transp=0.5, refl=0.4} end,
    water   = function() return {mat=Enum.Material.Glass,       color=PALETTE.water, transp=0.4, refl=0.25} end,
    coping  = function() return {mat=Enum.Material.Slate,       color=PALETTE.coping} end,
    fabric  = function() return {mat=Enum.Material.Fabric,      color=PALETTE.fabric} end,
    sand    = function() return {mat=Enum.Material.Sand,        color=PALETTE.sand} end,
    spawn   = function() return {mat=Enum.Material.Concrete,    color=PALETTE.spawn} end,
    neutral = function() return {mat=Enum.Material.Concrete,    color=PALETTE.neutral} end,
}

--=================== CAPA SEMÁNTICA (ruta de modelos) =========
local function identityText(obj)
    local parts = { obj.Name }
    local a = obj.Parent
    local depth = 0
    while a and a ~= Workspace and depth < 8 do
        if a:IsA("Model") or a:IsA("Folder") then
            parts[#parts+1] = a.Name
        end
        a = a.Parent
        depth += 1
    end
    return string.lower(table.concat(parts, " "))
end

local function semanticDecision(text)
    local function has(...) for _, w in ipairs({...}) do if text:find(w, 1, true) then return true end end end

    if has("fountain","fuente","basin","pileta","birdbath") then return DEC.stone() end
    if has("water","agua","pool","piscina","lago","lake","pond","estanque","canal","channel","trench","river","rio","stream","arroyo") then return DEC.water() end
    if has("glass","vidrio","window","ventana","cristal","facade","fachada","skylight","vitral","vitro") then return DEC.glass() end
    if has("trunk","tronco","log","branch","rama") then return DEC.trunk() end
    if has("leaf","leaves","hoja","foliage","follaje","canopy","copa","flower","flor","plant","planta","bush","arbusto","hedge","seto","shrub","arbusto") then return DEC.foliage() end
    if has("tree","arbol","árbol","pine","pino","palm","palmera","cypress","cedar") then return DEC.foliage() end
    if has("rock","roca","stone","piedra","boulder","peñasco","cliff","risco","pebble","guijarro") then return DEC.rock() end
    if has("grass","cesped","césped","lawn","pasto","field","meadow","ground","suelo","baseplate","terrain","terreno") then return DEC.grass() end
    if has("road","carretera","asphalt","asfalto") then return DEC.path() end
    if has("path","camino","sendero","sidewalk","acera","pavement","walkway","plaza","stairs","escalera","escaleras","stair","step","peldaño") then return DEC.sidewalk() end
    if has("chair","silla","stool","taburete","asiento","seat","bench","banca","banco") then return DEC.neutral() end  -- NEUTRAL en lugar de madera
    if has("table","mesa","desk","counter","mostrador") then return DEC.concrete() end
    if has("sofa","sofá","couch","cushion","cojin","upholster","sofa","sillon") then return DEC.neutral() end  -- NEUTRAL
    if has("picnic","gazebo","pergola","pérgola","deck","planter","jardinera","maceta") then return DEC.neutral() end  -- NEUTRAL
    if has("swing","columpio","slide","tobogan","tobogán","seesaw","monkey","jungle","playground","play_","resbaladilla") then return DEC.metal() end
    if has("pillar","pilar","column","columna","support","soporte","beam","viga","statue","estatua","sculpture","escultura") then return DEC.stone() end
    if has("brick","ladrillo") then return DEC.brick() end
    if has("wall","pared","muro","fence","barrier","boundary","perimeter","perimetro","panel","facade","rejas","rejas","barandilla") then return DEC.concrete() end
    if has("build","edificio","structure","tower","torre","cafe","café","pavilion","pabellon","center","centro","museum","museo","house","casa","kiosk","kiosko","stand","booth","shop","tienda","store","market") then return DEC.concrete() end
    if has("roof","techo","tejado","cubierta") then return DEC.concrete() end
    if has("metal","steel","acero","rail","baranda","pole","poste","fence","sign","letrero","cartel","senal","lamp","lampara","farol","light","luz","trash","basura","bin","papelera","bollard","bolardo","molinete") then return DEC.metal() end
    if has("sand","arena") then return DEC.sand() end
    if has("spawn") then return DEC.spawn() end
    return nil
end

--=================== CLASIFICACIÓN POR FORMA/COLOR ============
local function classify(obj, ctx)
    local size, pos = obj.Size, obj.Position
    local h, s, v = obj.Color:ToHSV()
    local origMat, origTrans = obj.Material, obj.Transparency

    local footprint = size.X * size.Z
    local maxHoriz  = math.max(size.X, size.Z)
    local minHoriz  = math.min(size.X, size.Z)
    local minD, midD, maxD = sortedDims(size)
    local bottom    = pos.Y - size.Y/2
    local nearGround= bottom <= ctx.lowestY + CONFIG.groundBand
    local elevated  = not nearGround

    local isFlat = size.Y <= CONFIG.flatMaxHeight
    local isTall = size.Y >= CONFIG.wallMinHeight and size.Y >= maxHoriz * CONFIG.wallRatio
    local isMesh = obj:IsA("MeshPart")
    local isRound = obj:IsA("Part") and (obj.Shape == Enum.PartType.Cylinder or obj.Shape == Enum.PartType.Ball)

    local col = hueName(h, s, v)
    local sat = s >= CONFIG.satThreshold and v >= CONFIG.valThreshold
    local blue  = (col == "blue" or col == "cyan")
    local green = (col == "green")
    local brown = (col == "orange") or (h*360 >= 18 and h*360 <= 45)
    local red   = (col == "red")
    local white = (s < 0.18 and v > 0.7)

    -- 0) BASEPLATE / SUELO PRINCIPAL -> césped
    local relThreshold = ctx.maxFootprint * CONFIG.baseplateRelFraction
    if (bottom <= ctx.lowestY + CONFIG.baseplateBand)
       and (footprint >= CONFIG.baseplateMinFootprint or footprint >= relThreshold)
       and (minHoriz > CONFIG.pathMaxWidth) then
        return DEC.grass()
    end

    -- 1) VIDRIO (solo si es REALMENTE vidrio original)
    if origMat == Enum.Material.Glass or origMat == Enum.Material.ForceField then
        return DEC.glass()
    end

    -- 2) AGUA (losa plana azul grande)
    if isFlat and blue and footprint >= 160 then
        return DEC.water()
    end

    -- 3) FOLLAJE / SETO: compacto, verde
    local compact = (maxD <= CONFIG.foliageMaxSize) and (minD / maxD >= 0.35)
    if compact and not isTall and green and footprint <= 400 then
        return DEC.hedge()
    end

    -- 4) TRONCO: fino, alto, marrón
    if elevated and maxHoriz <= 4 and size.Y >= 6 and brown then return DEC.trunk() end

    -- 5) ESFERA / CILINDRO
    if isRound and not green then
        if maxD <= 4 and blue then return DEC.glass() end
        if maxD >= 8 then return DEC.stone() end
        return DEC.neutral()  -- NEUTRAL en lugar de piedra para objetos pequeños
    end

    -- 6) PANEL / PARED: fino + vertical
    local thin = minD <= CONFIG.panelMaxThick
    local standing = (size.Y >= 6) and (size.Y >= minD * 1.5) and (maxHoriz >= 6)
    if thin and standing then
        return DEC.concrete()  -- TODO a concreto, incluso rojo
    end

    -- 7) PILAR: estrecho y alto -> piedra solo si REALMENTE grande
    if isTall and maxHoriz <= 6 and maxHoriz > CONFIG.poleMaxWidth then
        if maxD >= 5 then return DEC.stone() else return DEC.neutral() end
    end

    -- 8) POSTE muy fino -> metal solo si es REALMENTE metal
    if isTall and maxHoriz <= CONFIG.poleMaxWidth then
        if origMat == Enum.Material.Metal then return DEC.metal() else return DEC.neutral() end
    end

    -- 9) SUELO normal: losa plana
    if isFlat then
        local isPath = (minHoriz <= CONFIG.pathMaxWidth) and (maxHoriz >= minHoriz * CONFIG.pathMinRatio)
        if footprint >= CONFIG.grassMinFootprint and not isPath then return DEC.grass() end
        if isPath then return DEC.sidewalk() end
        return DEC.neutral()  -- Fallback a neutral en lugar de path
    end

    -- 10) MURO / EDIFICIO vertical macizo -> concreto
    if isTall then
        return DEC.concrete()
    end

    -- 11) Fallback: TODO neutral/concreto
    return DEC.neutral()
end

local function applyTo(obj, c)
    pcall(function()
        if obj:IsA("UnionOperation") then obj.UsePartColor = true end
        obj.Material = c.mat
        obj.Color = jitter(c.color)
        obj.Transparency = c.transp or 0
        obj.Reflectance  = c.refl or 0
    end)
end

--====================== ILUMINACIÓN ===========================
local function setupLighting()
    pcall(function() Lighting.Technology = Enum.Technology.Future end)
    Lighting.Brightness = 3.2
    Lighting.ExposureCompensation = 0.2
    Lighting.ClockTime = 14.5
    Lighting.GeographicLatitude = 15
    Lighting.Ambient = Color3.fromRGB(90,92,98)
    Lighting.OutdoorAmbient = Color3.fromRGB(170,175,182)
    Lighting.EnvironmentDiffuseScale = 1
    Lighting.EnvironmentSpecularScale = 1
    Lighting.GlobalShadows = true
    Lighting.FogEnd = 1e7

    local function ensure(cls, name, props)
        local inst = Lighting:FindFirstChild(name) or Lighting:FindFirstChildOfClass(cls)
        if not inst then inst = Instance.new(cls); inst.Name = name; inst.Parent = Lighting end
        for k, val in pairs(props) do pcall(function() inst[k] = val end) end
    end

    if not Lighting:FindFirstChildOfClass("Sky") then
        local sky = Instance.new("Sky")
        sky.Name = "ClearSky"
        sky.CelestialBodiesShown = true
        sky.StarCount = 0
        sky.Parent = Lighting
    end

    ensure("Atmosphere", "Atmosphere", {
        Density = 0.08, Offset = 0, Haze = 0, Glare = 0,
        Color = Color3.fromRGB(220,230,240),
        Decay = Color3.fromRGB(160,180,205)
    })
    ensure("BloomEffect", "Bloom", {Intensity = 0.5, Size = 24, Threshold = 1.3})
    ensure("SunRaysEffect", "SunRays", {Intensity = 0.1, Spread = 0.8})
    ensure("ColorCorrectionEffect", "ColorCorrection", {
        Brightness = 0.02, Contrast = 0.1,
        Saturation = 0.08, TintColor = Color3.fromRGB(255,252,248)
    })
end

--===================== TERRAIN -> VERDE (respaldo) ============
local function repaintTerrain(bounds)
    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if not terrain then return end
    local allSolid = {
        Enum.Material.Grass,Enum.Material.LeafyGrass,Enum.Material.Ground,Enum.Material.Mud,
        Enum.Material.Rock,Enum.Material.Slate,Enum.Material.Concrete,Enum.Material.Asphalt,
        Enum.Material.Pavement,Enum.Material.Cobblestone,Enum.Material.Basalt,Enum.Material.Salt,
        Enum.Material.Limestone,Enum.Material.Sandstone,Enum.Material.Snow,Enum.Material.Glacier,
        Enum.Material.Ice,Enum.Material.CrackedLava,Enum.Material.WoodPlanks,Enum.Material.Sand,
    }
    for _, m in ipairs(allSolid) do pcall(function() terrain:SetMaterialColor(m, PALETTE.grassA) end) end
    pcall(function()
        terrain.WaterColor = PALETTE.water
        terrain.WaterTransparency = 0.55
        terrain.WaterReflectance = 0.5
    end)

    local minX,maxX,minZ,maxZ,minY,maxY
    local ok, ext = pcall(function() return terrain.MaxExtents end)
    if ok and ext then
        minX,minY,minZ = ext.Min.X*4, ext.Min.Y*4, ext.Min.Z*4
        maxX,maxY,maxZ = ext.Max.X*4, ext.Max.Y*4, ext.Max.Z*4
    else
        minX,maxX = bounds.minX-64, bounds.maxX+64
        minZ,maxZ = bounds.minZ-64, bounds.maxZ+64
        minY,maxY = bounds.minY-64, bounds.maxY+64
    end

    local tile = CONFIG.terrainTile
    minX = math.floor(minX/tile)*tile; maxX = math.ceil(maxX/tile)*tile
    minZ = math.floor(minZ/tile)*tile; maxZ = math.ceil(maxZ/tile)*tile
    local sources = {
        Enum.Material.Asphalt,Enum.Material.Pavement,Enum.Material.Concrete,Enum.Material.Cobblestone,
        Enum.Material.Rock,Enum.Material.Slate,Enum.Material.Basalt,Enum.Material.Ground,Enum.Material.Mud,
        Enum.Material.Salt,Enum.Material.Limestone,Enum.Material.Sandstone,Enum.Material.Snow,
        Enum.Material.Glacier,Enum.Material.Ice,Enum.Material.CrackedLava,
    }
    local count = 0
    for x = minX, maxX-1, tile do
        for z = minZ, maxZ-1, tile do
            count += 1
            if count > CONFIG.terrainMaxTiles then return end
            local region = Region3.new(Vector3.new(x,minY,z), Vector3.new(x+tile,maxY,z+tile)):ExpandToGrid(4)
            for _, src in ipairs(sources) do
                pcall(function() terrain:ReplaceMaterial(region,4,src,Enum.Material.Grass) end)
            end
            if count % 6 == 0 then task.wait() end
        end
    end
end

--====================== EJECUCIÓN =============================
local descendants = Workspace:GetDescendants()

-- Pasada 1: métricas + set de celdas de agua
local lowestY = math.huge
local maxFootprint = 0
local bounds = {minX=math.huge,maxX=-math.huge,minZ=math.huge,maxZ=-math.huge,minY=math.huge,maxY=-math.huge}
local skip = {}
local waterCells = {}
local function cellKey(x, z)
    return math.floor(x / CONFIG.waterGrid) .. "_" .. math.floor(z / CONFIG.waterGrid)
end

for _, plr in ipairs(Players:GetPlayers()) do
    if plr.Character then
        for _, p in ipairs(plr.Character:GetDescendants()) do
            if p:IsA("BasePart") then skip[p] = true end
        end
    end
end

for _, d in ipairs(descendants) do
    if d:IsA("Humanoid") and d.Parent then
        for _, p in ipairs(d.Parent:GetDescendants()) do
            if p:IsA("BasePart") then skip[p] = true end
        end
    elseif d:IsA("BasePart") then
        local pos = d.Position
        local bottom = pos.Y - d.Size.Y/2
        if bottom < lowestY then lowestY = bottom end
        local fp = d.Size.X * d.Size.Z
        if fp > maxFootprint then maxFootprint = fp end
        bounds.minX=math.min(bounds.minX,pos.X); bounds.maxX=math.max(bounds.maxX,pos.X)
        bounds.minZ=math.min(bounds.minZ,pos.Z); bounds.maxZ=math.max(bounds.maxZ,pos.Z)
        bounds.minY=math.min(bounds.minY,pos.Y); bounds.maxY=math.max(bounds.maxY,pos.Y)
        local h, s, v = d.Color:ToHSV()
        local cn = hueName(h, s, v)
        if (cn=="blue" or cn=="cyan") and d.Size.Y <= CONFIG.flatMaxHeight and (d.Size.X*d.Size.Z) >= 160 then
            waterCells[cellKey(pos.X, pos.Z)] = true
        end
    end
end
if lowestY == math.huge then lowestY = 0 end
if bounds.minX == math.huge then bounds = {minX=-512,maxX=512,minZ=-512,maxZ=512,minY=-64,maxY=64} end

local function nearWater(pos)
    local g = CONFIG.waterGrid
    for dx = -1, 1 do
        for dz = -1, 1 do
            if waterCells[cellKey(pos.X + dx*g, pos.Z + dz*g)] then return true end
        end
    end
    return false
end

local ctx = {lowestY = lowestY, maxFootprint = maxFootprint, nearWater = nearWater}

-- Pasada 2: identidad semántica primero, luego forma/color
local procesadas, omitidas, suelos, semCount = 0, 0, 0, 0
for i, obj in ipairs(descendants) do
    if obj:IsA("BasePart") then
        if skip[obj] or obj.Transparency >= CONFIG.skipTransparent then
            omitidas += 1
        else
            local decision
            if obj:IsA("SpawnLocation") then
                decision = DEC.spawn()
            else
                decision = semanticDecision(identityText(obj))
                if decision then semCount += 1 else decision = classify(obj, ctx) end
            end
            if decision.mat == Enum.Material.Grass then suelos += 1 end
            applyTo(obj, decision)
            procesadas += 1
        end
    end
    if i % CONFIG.pausePerParts == 0 then task.wait() end
end

if CONFIG.doLighting then setupLighting() end
if CONFIG.doTerrain  then repaintTerrain(bounds) end

print(("🌳 Park Converter v7.2 - MEJORADO. Partes: %d | Por identidad: %d | Césped: %d | Omitidas: %d")
    :format(procesadas, semCount, suelos, omitidas))
