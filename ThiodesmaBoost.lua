--[[
    Thiodesma Boost  v2.0
    FPS-бустер · растяг/стяг экрана · адаптивный буст · анализ карты · быстрая панель.
    Чёрное меню с сайдбаром и карточками, полная адаптация под телефон.
    Всё, что меняет скрипт, обратимо ("Сбросить всё" или "Выгрузить").
]]

local BRAND, VERSION = "Thiodesma Boost", "2.0"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")

local LP = Players.LocalPlayer
local IS_MOBILE = UIS.TouchEnabled and not UIS.KeyboardEnabled
local WHITE = Color3.new(1, 1, 1)
local SUB = Color3.fromRGB(122, 122, 134)
local FONT, FONT_B = Enum.Font.GothamMedium, Enum.Font.GothamBold

-- повторный запуск = перезагрузка
local genv = (getgenv and getgenv()) or _G
if genv.ThiodesmaBoost and genv.ThiodesmaBoost.Unload then pcall(genv.ThiodesmaBoost.Unload) end

local ALIVE = true
local focused = true
local Flags, Items, Binds, Conns = {}, {}, {}, {}
local Notify = function() end

local function conn(signal, fn)
	local c = signal:Connect(fn)
	Conns[#Conns + 1] = c
	return c
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function tw(obj, t, props, style)
	TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function fpsColor(fps)
	if fps >= 50 then return Color3.fromRGB(120, 235, 150) end
	if fps >= 30 then return Color3.fromRGB(255, 210, 100) end
	return Color3.fromRGB(255, 110, 110)
end

---------------------------------------------------------------------
-- ТЕМА (чёрное меню в стиле visualsui: сайдбар, карточки, белый акцент)
---------------------------------------------------------------------
local TH = {
	bg = Color3.fromRGB(6, 6, 8), side = Color3.fromRGB(12, 12, 15), panel = Color3.fromRGB(11, 11, 14),
	head = Color3.fromRGB(15, 15, 18), line = Color3.fromRGB(52, 52, 64), glow = Color3.fromRGB(150, 152, 175),
	text = Color3.fromRGB(240, 240, 245), dim = Color3.fromRGB(122, 122, 134),
}
local RADIUS = 9
local ACCENTS = {
	["Белый"] = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(188, 190, 204) },
	["Фиолет"] = { Color3.fromRGB(150, 110, 255), Color3.fromRGB(80, 190, 255) },
	["Океан"] = { Color3.fromRGB(60, 150, 255), Color3.fromRGB(80, 235, 220) },
	["Роза"] = { Color3.fromRGB(255, 100, 170), Color3.fromRGB(255, 170, 100) },
	["Мята"] = { Color3.fromRGB(60, 220, 160), Color3.fromRGB(120, 200, 255) },
	["Янтарь"] = { Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 110, 90) },
}
local Theme = { a = ACCENTS["Белый"][1], b = ACCENTS["Белый"][2] }
local function accentSeq() return ColorSequence.new(Theme.a, Theme.b) end
-- цвет текста поверх акцента (тёмный на светлом, светлый на тёмном)
local function onAccent()
	local a = Theme.a
	return (0.299 * a.R + 0.587 * a.G + 0.114 * a.B) > 0.62 and TH.bg or WHITE
end

local function bind(fn) Binds[#Binds + 1] = fn; fn() end
local function repaint() for _, f in ipairs(Binds) do pcall(f) end end

Flags.glass = 0.03
Flags.ui_scale = IS_MOBILE and 0.72 or 0.78
local GlassFrames = {}
local function applyGlass(f, offset, radius, color, nostroke)
	offset = offset or 0
	GlassFrames[#GlassFrames + 1] = { f, offset }
	f.BackgroundColor3 = color or TH.bg
	f.BackgroundTransparency = math.clamp(Flags.glass + offset, 0, 1)
	f.BorderSizePixel = 0
	new("UICorner", { CornerRadius = UDim.new(0, radius or RADIUS) }, f)
	if not nostroke then
		new("UIStroke", { Color = TH.line, Transparency = 0.6, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	end
end
local function updateGlass()
	for i = #GlassFrames, 1, -1 do
		local e = GlassFrames[i]
		if e[1].Parent then
			e[1].BackgroundTransparency = math.clamp(Flags.glass + e[2], 0, 1)
		else
			table.remove(GlassFrames, i)
		end
	end
end

---------------------------------------------------------------------
-- БУСТ-ДВИЖОК
---------------------------------------------------------------------
local Boost = {}
local GROUPS = { "smooth", "shadow", "tex", "fx", "parts", "lights", "acc", "gui", "names", "fid" }
local function weak() return setmetatable({}, { __mode = "k" }) end
local Saved, Active, Pending, Hold = {}, {}, {}, {}
for _, g in ipairs(GROUPS) do Saved[g] = weak() end

local function put(group, inst, prop, val)
	local g = Saved[group]
	local rec = g[inst]
	if not rec then rec = {}; g[inst] = rec end
	if rec[prop] == nil then
		local ok, cur = pcall(function() return inst[prop] end)
		if not ok then return end
		rec[prop] = cur
	end
	pcall(function() inst[prop] = val end)
end

local PARTICLES = { ParticleEmitter = true, Trail = true, Beam = true, Fire = true, Smoke = true, Sparkles = true }
local LIGHTS = { PointLight = true, SpotLight = true, SurfaceLight = true }
local FX = { BloomEffect = true, BlurEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true }
local KEEP_MATERIAL = {
	[Enum.Material.Neon] = true, [Enum.Material.Glass] = true,
	[Enum.Material.ForceField] = true, [Enum.Material.SmoothPlastic] = true,
}

local Rules = {}
Rules.smooth = function(i)
	if i:IsA("BasePart") and not i:IsA("Terrain") then
		if not KEEP_MATERIAL[i.Material] then put("smooth", i, "Material", Enum.Material.SmoothPlastic) end
		if i.Reflectance ~= 0 then put("smooth", i, "Reflectance", 0) end
	end
end
Rules.shadow = function(i)
	if i:IsA("BasePart") and i.CastShadow then put("shadow", i, "CastShadow", false) end
end
Rules.tex = function(i)
	if i:IsA("Decal") or i:IsA("Texture") then
		put("tex", i, "Transparency", 1)
	elseif i:IsA("SurfaceAppearance") then
		Saved.tex[i] = { __parent = i.Parent }
		Hold[#Hold + 1] = i
		pcall(function() i.Parent = nil end)
	end
end
Rules.fx = function(i)
	if FX[i.ClassName] and i.Name ~= "ThiodesmaBlur" then put("fx", i, "Enabled", false) end
end
Rules.parts = function(i)
	if PARTICLES[i.ClassName] then put("parts", i, "Enabled", false) end
end
Rules.lights = function(i)
	if LIGHTS[i.ClassName] then put("lights", i, "Enabled", false) end
end
Rules.acc = function(i) -- аксессуары чужих персонажей
	if i.Name == "Handle" and i:IsA("BasePart") then
		local acc = i.Parent
		if acc and acc:IsA("Accessory") then
			local char = acc.Parent
			if char and char ~= LP.Character and char:FindFirstChildOfClass("Humanoid") then
				put("acc", i, "Transparency", 1)
			end
		end
	end
end

-- жёсткие группы
Rules.gui = function(i) -- Billboard над головами и Highlight
	if i:IsA("Highlight") or i:IsA("BillboardGui") then put("gui", i, "Enabled", false) end
end
Rules.names = function(i) -- ники и полоски здоровья чужих
	if i:IsA("Humanoid") then
		local char = i.Parent
		if char ~= LP.Character then put("names", i, "DisplayDistanceType", Enum.HumanoidDisplayDistanceType.None) end
	end
end
Rules.fid = function(i) -- простые меши
	if i:IsA("MeshPart") then put("fid", i, "RenderFidelity", Enum.RenderFidelity.Performance) end
end

local sweepToken, sweepQueued = 0, false
function Boost.sweep()
	if sweepQueued then return end
	sweepQueued = true
	task.defer(function()
		sweepQueued = false
		if not ALIVE then return end
		sweepToken += 1
		local token = sweepToken
		local groups = {}
		for g in pairs(Pending) do groups[#groups + 1] = g end
		if #groups == 0 then return end
		task.spawn(function()
			local count = 0
			for _, root in ipairs({ Workspace, Lighting }) do
				local ok, list = pcall(root.GetDescendants, root)
				if ok then
					for idx = 1, #list do
						if token ~= sweepToken or not ALIVE then return end
						local inst = list[idx]
						for _, g in ipairs(groups) do Rules[g](inst) end
						count += 1
						if count % 400 == 0 then RunService.Heartbeat:Wait() end
					end
				end
			end
			if token == sweepToken then
				for _, g in ipairs(groups) do Pending[g] = nil end
				Notify("Готово", "Обработано объектов: " .. count, 3)
			end
		end)
	end)
end

function Boost.restore(g)
	Active[g] = false
	Pending[g] = nil
	local rec = Saved[g]
	Saved[g] = weak()
	task.spawn(function()
		local n = 0
		for inst, props in pairs(rec) do
			for p, v in pairs(props) do
				if p == "__parent" then
					pcall(function() if v and v.Parent then inst.Parent = v end end)
				else
					pcall(function() inst[p] = v end)
				end
			end
			n += 1
			if n % 400 == 0 then RunService.Heartbeat:Wait() end
		end
		if g == "tex" then table.clear(Hold) end
	end)
end

-- новые объекты обрабатываются порциями
local queue, qHead = {}, 1
local function enqueue(inst) queue[#queue + 1] = inst end
conn(Workspace.DescendantAdded, enqueue)
conn(Lighting.DescendantAdded, enqueue)
conn(RunService.Heartbeat, function()
	if qHead > #queue then
		if #queue > 0 then table.clear(queue); qHead = 1 end
		return
	end
	local stop = math.min(qHead + 120, #queue)
	for i = qHead, stop do
		local inst = queue[i]
		if inst and inst.Parent then
			for g, on in pairs(Active) do
				if on then pcall(Rules[g], inst) end
			end
		end
	end
	qHead = stop + 1
end)

function Boost.group(group)
	return function(on)
		if on then
			Active[group] = true
			Pending[group] = true
			Boost.sweep()
		else
			Boost.restore(group)
		end
	end
end

-- глобальные настройки
local Orig = {}
local function once(key, value) if Orig[key] == nil then Orig[key] = value end end

function Boost.shadows(on)
	pcall(function()
		once("GlobalShadows", Lighting.GlobalShadows)
		Lighting.GlobalShadows = on and false or Orig.GlobalShadows
	end)
end

function Boost.water(on)
	pcall(function()
		local t = Workspace.Terrain
		once("WaveSize", t.WaterWaveSize); once("WaveSpeed", t.WaterWaveSpeed); once("WaterRefl", t.WaterReflectance)
		t.WaterWaveSize = on and 0 or Orig.WaveSize
		t.WaterWaveSpeed = on and 0 or Orig.WaveSpeed
		t.WaterReflectance = on and 0 or Orig.WaterRefl
		if sethiddenproperty and gethiddenproperty then
			once("Decoration", gethiddenproperty(t, "Decoration"))
			sethiddenproperty(t, "Decoration", on and false or Orig.Decoration)
		end
	end)
end

function Boost.mesh(on)
	pcall(function()
		local r = settings().Rendering
		once("MeshLOD", r.MeshPartDetailLevel)
		r.MeshPartDetailLevel = on and Enum.MeshPartDetailLevel.Level04 or Orig.MeshLOD
	end)
end

function Boost.compat(on)
	if not (sethiddenproperty and gethiddenproperty) then
		if on then Notify("Недоступно", "Экзекутор не поддерживает sethiddenproperty", 4) end
		return
	end
	pcall(function()
		once("Tech", gethiddenproperty(Lighting, "Technology"))
		sethiddenproperty(Lighting, "Technology", on and Enum.Technology.Compatibility or Orig.Tech)
	end)
end

function Boost.quality(level)
	pcall(function()
		local r = settings().Rendering
		once("Quality", r.QualityLevel)
		if level <= 0 then
			r.QualityLevel = Orig.Quality
		else
			r.QualityLevel = Enum.QualityLevel[string.format("Level%02d", level)]
		end
	end)
end

function Boost.physics(on)
	pcall(function()
		local p = settings().Physics
		once("PhysThrottle", p.PhysicsEnvironmentalThrottle)
		p.PhysicsEnvironmentalThrottle = on and Enum.EnviromentalPhysicsThrottle.Skip4 or Orig.PhysThrottle
	end)
end

function Boost.fog(on)
	pcall(function()
		once("FogEnd", Lighting.FogEnd); once("FogStart", Lighting.FogStart)
		if on then
			Lighting.FogEnd = Flags.fogdist
			Lighting.FogStart = Flags.fogdist * 0.6
		else
			Lighting.FogEnd = Orig.FogEnd
			Lighting.FogStart = Orig.FogStart
		end
	end)
end

local origCap
function Boost.fpsCap()
	if not setfpscap then return false end
	if origCap == nil then
		origCap = 60
		if getfpscap then
			local ok, v = pcall(getfpscap)
			if ok and type(v) == "number" and v > 0 then origCap = v end
		end
	end
	local want = origCap
	if Flags.afk or (not focused and Flags.bg_save) then
		want = 15
	elseif Flags.fpscap_on then
		want = Flags.fpscap
	end
	pcall(setfpscap, want)
	return true
end

function Boost.afk(on)
	pcall(function() RunService:Set3dRenderingEnabled(not on) end)
	Boost.fpsCap()
end

-- небо: убирает атмосферу и облака
local SkySaved = weak()
function Boost.sky(on)
	pcall(function()
		local list = Lighting:GetChildren()
		local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
		if clouds then list[#list + 1] = clouds end
		for _, o in ipairs(list) do
			local r = SkySaved[o]
			if o:IsA("Atmosphere") then
				if on then
					if not r then r = { Density = o.Density, Haze = o.Haze }; SkySaved[o] = r end
					o.Density = 0; o.Haze = 0
				elseif r then
					o.Density = r.Density; o.Haze = r.Haze
				end
			elseif o:IsA("Clouds") then
				if on then
					if not r then r = { Enabled = o.Enabled }; SkySaved[o] = r end
					o.Enabled = false
				elseif r then
					o.Enabled = r.Enabled
				end
			end
		end
	end)
end

-- громкость игры
function Boost.volume()
	pcall(function()
		local gs = UserSettings():GetService("UserGameSettings")
		once("Volume", gs.MasterVolume)
		gs.MasterVolume = Flags.vol_on and (Flags.vol / 100) or Orig.Volume
	end)
end

-- фиксированное время суток
function Boost.clock(on)
	pcall(function()
		once("ClockTime", Lighting.ClockTime)
		Lighting.ClockTime = on and Flags.clock or Orig.ClockTime
	end)
end

function Boost.fullbright(on)
	pcall(function()
		once("FB_Bright", Lighting.Brightness); once("FB_Amb", Lighting.Ambient); once("FB_Out", Lighting.OutdoorAmbient)
		if on then
			Lighting.Brightness = 2
			Lighting.Ambient = Color3.fromRGB(170, 170, 170)
			Lighting.OutdoorAmbient = Color3.fromRGB(170, 170, 170)
		else
			Lighting.Brightness = Orig.FB_Bright; Lighting.Ambient = Orig.FB_Amb; Lighting.OutdoorAmbient = Orig.FB_Out
		end
	end)
end

function Boost.zoom()
	pcall(function()
		once("ZoomMax", LP.CameraMaxZoomDistance)
		LP.CameraMaxZoomDistance = Flags.zoom_on and Flags.zoom or Orig.ZoomMax
	end)
end

-- АНТИ-АИМ: вращение или рывки персонажа
local aaHum, aaAcc = nil, 0
local function restoreAA()
	if aaHum then pcall(function() aaHum.AutoRotate = true end) end
	aaHum = nil
end
function Boost.aa(on) if not on then restoreAA() end end

-- ВИД ИГРОКА: радужный блеск и глитч (виден только на твоём экране)
local SkySkin = weak()
local CHAM = {
	Color3.fromRGB(255, 150, 220), Color3.fromRGB(190, 140, 255), Color3.fromRGB(120, 200, 255),
	Color3.fromRGB(140, 255, 215), Color3.fromRGB(255, 235, 140), Color3.fromRGB(255, 170, 130),
}
local function chameleon(t)
	local n = #CHAM
	local x = (t % 1) * n
	local i = math.floor(x)
	return CHAM[i % n + 1]:Lerp(CHAM[(i + 1) % n + 1], x - i)
end
local skinHue, glitchAcc = 0, 0
local function restoreSkin()
	for part, r in pairs(SkySkin) do
		pcall(function()
			part.Color = r.Color
			part.Material = r.Material
			part.LocalTransparencyModifier = 0
		end)
	end
	SkySkin = weak()
end
function Boost.skin(on) if not on then restoreSkin() end end

conn(RunService.Heartbeat, function(dt)
	local char = LP.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if Flags.aa_on and hrp and hum and hum.Health > 0 then
		aaHum = hum
		hum.AutoRotate = false
		if Flags.aa_mode == "Рывки" then
			aaAcc += dt
			if aaAcc >= 0.08 then
				aaAcc = 0
				hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, math.rad(math.random(0, 359)), 0)
			end
		else
			hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad((Flags.aa_speed or 900) * dt), 0)
		end
	elseif aaHum then
		restoreAA()
	end

	if Flags.skin_on and char then
		skinHue = (skinHue + dt * (Flags.skin_speed or 5) * 0.1) % 1
		local mode = Flags.skin_mode
		local useGlitch = mode == "Глитч" or mode == "Всё сразу"
		local useCham = mode ~= "Глитч"
		local glitchTick = false
		glitchAcc += dt
		if glitchAcc >= 0.12 then glitchAcc = 0; glitchTick = true end
		local i = 0
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
				i += 1
				local r = SkySkin[p]
				if not r then r = { Color = p.Color, Material = p.Material }; SkySkin[p] = r end
				if useCham then
					p.Color = chameleon(skinHue + p.Position.Y * 0.12 + i * 0.03)
					p.Material = Enum.Material.Metal
					if not useGlitch then p.LocalTransparencyModifier = 0 end
				end
				if useGlitch and glitchTick then
					local flick = math.random() < 0.3
					p.LocalTransparencyModifier = (flick and math.random() < 0.5) and 0.75 or 0
					if flick then
						p.Color = Color3.fromHSV(math.random(), 0.6, 1)
						p.Material = math.random() < 0.5 and Enum.Material.Neon or Enum.Material.Metal
					end
				end
			end
		end
	end
end)

-- статистика сессии
local Stat = { t0 = os.clock(), secs = 0, sum = 0, min = math.huge, max = 0 }
local statNote
local sAcc, sN = 0, 0
conn(RunService.Heartbeat, function(dt)
	sAcc += dt; sN += 1
	if sAcc >= 1 then
		local f = sN / sAcc
		sAcc, sN = 0, 0
		Stat.secs += 1; Stat.sum += f
		if f < Stat.min then Stat.min = f end
		if f > Stat.max then Stat.max = f end
		if statNote and statNote.Parent and statNote.Visible then
			local t = math.floor(os.clock() - Stat.t0)
			statNote.Text = string.format("Сессия %d:%02d  ·  FPS средний %d, мин %d, макс %d", math.floor(t / 60), t % 60, Stat.sum / Stat.secs, Stat.min, Stat.max)
		end
	end
end)

-- поиск сервера
local function hopServer(mode)
	Notify("Серверы", "Ищу сервер…", 3)
	task.spawn(function()
		local ok, res = pcall(function()
			return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true"))
		end)
		if not ok or type(res) ~= "table" or type(res.data) ~= "table" then Notify("Серверы", "Не удалось получить список", 4) return end
		local list = {}
		for _, sv in ipairs(res.data) do
			if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers then list[#list + 1] = sv end
		end
		if #list == 0 then Notify("Серверы", "Подходящих серверов нет", 4) return end
		local pick
		if mode == "small" then
			for _, sv in ipairs(list) do
				if sv.playing > 0 and (not pick or sv.playing < pick.playing) then pick = sv end
			end
			pick = pick or list[1]
		else
			pick = list[math.random(1, #list)]
		end
		Notify("Серверы", "Перехожу: игроков " .. tostring(pick.playing), 3)
		pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pick.id, LP) end)
	end)
end

local clockAcc, cleanAcc, lowTime, lastAlert = 0, 0, 0, 0
conn(RunService.Heartbeat, function(dt)
	if Flags.clock_on then
		clockAcc += dt
		if clockAcc >= 0.5 then
			clockAcc = 0
			pcall(function() Lighting.ClockTime = Flags.clock end)
		end
	end
	if Flags.autoclean then
		cleanAcc += dt
		if cleanAcc >= (Flags.clean_every or 60) then
			cleanAcc = 0
			pcall(collectgarbage, "collect")
		end
	end
	if Flags.fps_alert and dt > 0 then
		if 1 / dt < (Flags.alert_fps or 30) then lowTime += dt else lowTime = 0 end
		if lowTime > 3 and os.clock() - lastAlert > 20 then
			lowTime = 0
			lastAlert = os.clock()
			Notify("Просадка FPS", "Ниже " .. tostring(Flags.alert_fps) .. " fps. Включи буст в меню", 4)
		end
	end
end)

-- скрытие далёких игроков
local hidden = weak()
local function setHidden(char, hide)
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") then pcall(function() p.LocalTransparencyModifier = hide and 1 or 0 end) end
	end
	hidden[char] = hide or nil
end
local function clearHidden()
	for char in pairs(hidden) do
		if char.Parent then setHidden(char, false) end
	end
end
task.spawn(function()
	while ALIVE do
		task.wait(0.5)
		if Flags.hide_far then
			local mine = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
			if mine then
				for _, plr in ipairs(Players:GetPlayers()) do
					local char = plr ~= LP and plr.Character
					local hrp = char and char:FindFirstChild("HumanoidRootPart")
					if hrp then
						local far = (hrp.Position - mine.Position).Magnitude > Flags.hide_dist
						if far and not hidden[char] then setHidden(char, true)
						elseif not far and hidden[char] then setHidden(char, false) end
					end
				end
			end
		end
	end
end)

-- анализ карты: считает "тяжёлые" объекты и советует пресет
function Boost.analyze(callback)
	if Boost.analyzing then return end
	Boost.analyzing = true
	task.spawn(function()
		local c = { total = 0, parts = 0, particles = 0, lights = 0, decals = 0, pbr = 0 }
		local ok, list = pcall(Workspace.GetDescendants, Workspace)
		if ok then
			for idx = 1, #list do
				if not ALIVE then return end
				local i = list[idx]
				local cn = i.ClassName
				c.total += 1
				if PARTICLES[cn] then c.particles += 1
				elseif LIGHTS[cn] then c.lights += 1
				elseif cn == "Decal" or cn == "Texture" then c.decals += 1
				elseif cn == "SurfaceAppearance" then c.pbr += 1
				elseif i:IsA("BasePart") then c.parts += 1 end
				if idx % 600 == 0 then RunService.Heartbeat:Wait() end
			end
		end
		Boost.analyzing = false
		local rec = "Лёгкий"
		if c.parts > 30000 or c.particles > 300 or c.lights > 150 or c.pbr > 400 then rec = "Картошка"
		elseif c.parts > 15000 or c.particles > 100 or c.lights > 60 or c.pbr > 150 then rec = "Жёсткий"
		elseif c.parts > 6000 or c.particles > 30 or c.lights > 20 or c.decals > 800 then rec = "Средний" end
		callback(c, rec)
	end)
end

---------------------------------------------------------------------
-- ЭКРАН: растяг / стяг / FOV (с плавным переходом)
---------------------------------------------------------------------
local STRETCH_BIND = "ThiodesmaStretch"
local lastBase, lastOut
local curX, curY = 1, 1
RunService:BindToRenderStep(STRETCH_BIND, Enum.RenderPriority.Camera.Value + 1, function(dt)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	if Flags.fov_on then cam.FieldOfView = Flags.fov end
	local mode = Flags.stretch_mode
	local tx, ty = 1, 1
	if mode == "Растяг" then tx = Flags.stretch_amt
	elseif mode == "Стяг" then ty = Flags.stretch_amt
	elseif mode == "Своё" then tx, ty = Flags.sx, Flags.sy end
	local a = math.min(dt * 10, 1)
	curX += (tx - curX) * a
	curY += (ty - curY) * a
	if tx == 1 and ty == 1 and math.abs(curX - 1) < 0.002 and math.abs(curY - 1) < 0.002 then
		curX, curY = 1, 1
		lastBase, lastOut = nil, nil
		return
	end
	local base = cam.CFrame
	if lastOut and base == lastOut then base = lastBase end -- камеру никто не обновил: не копим искажение
	lastBase = base
	lastOut = base * CFrame.new(0, 0, 0, curX, 0, 0, 0, curY, 0, 0, 0, 1)
	cam.CFrame = lastOut
end)

---------------------------------------------------------------------
-- GUI: основа
---------------------------------------------------------------------
local function guiParent()
	if gethui then
		local ok, r = pcall(gethui)
		if ok and r then return r end
	end
	if pcall(function() return CoreGui.Name end) then return CoreGui end
	return LP:WaitForChild("PlayerGui")
end

local gui = new("ScreenGui", {
	Name = "ThiodesmaBoost", ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 999999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
pcall(function() gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end)
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
gui.Parent = guiParent()

local NAME = "Thiodesma"
local ROW_H = IS_MOBILE and 38 or 34
local TS = 13
local GAP = IS_MOBILE and 8 or 10
local SIDE_W = IS_MOBILE and 122 or 153
local HEADER_H = IS_MOBILE and 40 or 46
local CTRL = Color3.fromRGB(26, 26, 32)      -- фон кнопок и полей
local TRACK = Color3.fromRGB(34, 34, 42)     -- дорожка слайдера
local HOVER = Color3.fromRGB(24, 24, 30)

local function setp(obj, props, animate)
	if animate then
		tw(obj, 0.15, props)
	else
		for k, v in pairs(props) do obj[k] = v end
	end
end

local Spinners = {}
-- ЛОГО Thiodesma: кольцо-градиент + буква T + искра
local function Logo(parent, size, pos, static, spin)
	local ring = new("Frame", {
		Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), BackgroundColor3 = WHITE, BorderSizePixel = 0,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
	local g1 = new("UIGradient", { Rotation = 45, Color = accentSeq() }, ring)
	local inner = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.82, 0.82),
		BackgroundColor3 = Color3.fromRGB(8, 8, 11), BorderSizePixel = 0,
	}, ring)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, inner)
	local t = new("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "T", Font = Enum.Font.GothamBlack,
		TextSize = math.floor(size * 0.52), TextColor3 = WHITE,
	}, inner)
	local g2 = new("UIGradient", { Rotation = 90, Color = accentSeq() }, t)
	local spark = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.86, 0.16), Size = UDim2.fromOffset(size * 0.16, size * 0.16),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, Rotation = 45,
	}, ring)
	local g3 = new("UIGradient", { Color = accentSeq() }, spark)
	if not static then
		bind(function() local s = accentSeq(); g1.Color, g2.Color, g3.Color = s, s, s end)
	end
	if spin then Spinners[#Spinners + 1] = g1 end
	return ring
end

local function winSize()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local s = Flags.ui_scale or 1
	if IS_MOBILE then
		local w = math.min(math.clamp((vp.X - 32) / s, 320, 580), (vp.X - 12) / s)
		local h = math.min(math.clamp((vp.Y - 28) / s, 240, 380), (vp.Y - 12) / s)
		return Vector2.new(w, h)
	end
	return Vector2.new(math.min(610, (vp.X - 40) / s), math.min(480, (vp.Y - 40) / s))
end

-- линия с плавным затуханием по краям
local function fadeLine(parent, props, vertical)
	local f = new("Frame", props, parent)
	f.BackgroundColor3 = TH.line
	f.BorderSizePixel = 0
	new("UIGradient", {
		Rotation = vertical and 90 or 0,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.3),
			NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1),
		}),
	}, f)
	return f
end

-- ОКНО
local Window = new("CanvasGroup", {
	Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, RADIUS) }, Window)
local winScale = new("UIScale", { Scale = Flags.ui_scale }, Window)
Window.Size = UDim2.fromOffset(winSize().X, winSize().Y)

local glassBg = new("Frame", { Name = "Glass", Size = UDim2.fromScale(1, 1) }, Window)
applyGlass(glassBg, 0, RADIUS, TH.bg, true)

-- сайдбар слева: лого Thiodesma, вкладки, профиль
local side = new("Frame", { Name = "Side", Size = UDim2.new(0, SIDE_W, 1, 0), BorderSizePixel = 0 }, Window)
side.BackgroundColor3 = TH.side
side.BackgroundTransparency = math.clamp(Flags.glass, 0, 1)
GlassFrames[#GlassFrames + 1] = { side, 0 }

fadeLine(Window, { Position = UDim2.fromOffset(SIDE_W, 0), Size = UDim2.new(0, 1, 1, 0) }, true)

local sideDrag = new("Frame", { Name = "SideDrag", Size = UDim2.new(1, 0, 0, IS_MOBILE and 48 or 142), BackgroundTransparency = 1 }, side)
local tabsTop
if IS_MOBILE then
	Logo(side, 30, UDim2.fromOffset(10, 9), false, true)
	new("TextLabel", {
		Position = UDim2.fromOffset(46, 8), Size = UDim2.new(1, -52, 0, 18), BackgroundTransparency = 1, Text = NAME,
		Font = FONT_B, TextSize = 14, TextColor3 = TH.text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, side)
	new("TextLabel", {
		Position = UDim2.fromOffset(46, 25), Size = UDim2.new(1, -52, 0, 12), BackgroundTransparency = 1, Text = "Boost v" .. VERSION,
		Font = FONT, TextSize = 10, TextColor3 = TH.dim, TextXAlignment = Enum.TextXAlignment.Left,
	}, side)
	fadeLine(side, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 48), Size = UDim2.new(1, -20, 0, 1) })
	tabsTop = 56
else
	Logo(side, 80, UDim2.new(0.5, -40, 0, 16), false, true)
	new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 102), Size = UDim2.new(1, -16, 0, 20), BackgroundTransparency = 1,
		Text = NAME, Font = FONT_B, TextSize = 17, TextColor3 = TH.text,
	}, side)
	new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 122), Size = UDim2.new(1, -16, 0, 12), BackgroundTransparency = 1,
		Text = "Boost  ·  v" .. VERSION, Font = FONT_B, TextSize = 11, TextColor3 = TH.dim,
	}, side)
	fadeLine(side, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 142), Size = UDim2.new(1, -28, 0, 1) })
	tabsTop = 152
end

local tabBar = new("ScrollingFrame", {
	Name = "Tabs", Position = UDim2.fromOffset(6, tabsTop), Size = UDim2.new(1, -12, 1, -(tabsTop + (IS_MOBILE and 6 or 66))),
	BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y,
}, side)
new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)

if not IS_MOBILE then
	fadeLine(side, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -60), Size = UDim2.new(1, -28, 0, 1) })
	local badge = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -12, 0, 44),
		BackgroundColor3 = TH.head, BackgroundTransparency = 0.25, BorderSizePixel = 0,
	}, side)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, badge)
	new("UIStroke", { Color = TH.line, Transparency = 0.72 }, badge)
	local face = new("ImageLabel", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = TH.panel, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop,
		Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", LP.UserId),
	}, badge)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, face)
	new("UIStroke", { Color = TH.line, Transparency = 0.45 }, face)
	local nick = new("TextLabel", {
		Position = UDim2.fromOffset(45, 6), Size = UDim2.new(1, -51, 0, 15), BackgroundTransparency = 1, Text = LP.DisplayName,
		Font = FONT_B, TextSize = 13, TextColor3 = TH.text, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
	}, badge)
	new("TextLabel", {
		Position = UDim2.fromOffset(45, 22), Size = UDim2.new(1, -51, 0, 13), BackgroundTransparency = 1, Text = "@" .. LP.Name,
		Font = FONT_B, TextSize = 11, TextColor3 = TH.dim, TextTransparency = 0.3, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
	}, badge)
	conn(LP:GetPropertyChangedSignal("DisplayName"), function() nick.Text = LP.DisplayName end)
end

-- основная область
local body = new("Frame", {
	Name = "Body", Position = UDim2.fromOffset(SIDE_W + 1, 0), Size = UDim2.new(1, -(SIDE_W + 1), 1, 0), BackgroundTransparency = 1, ClipsDescendants = true,
}, Window)

local header = new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, HEADER_H), BackgroundTransparency = 1 }, body)
local titleLbl = new("TextLabel", {
	Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -64, 1, 0), BackgroundTransparency = 1, Text = "",
	Font = FONT_B, TextSize = IS_MOBILE and 14 or 15, TextColor3 = TH.text, TextXAlignment = Enum.TextXAlignment.Left,
}, header)
local closeBtn = new("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = CTRL, Text = "×", Font = FONT_B, TextSize = 20, TextColor3 = TH.dim, AutoButtonColor = false,
}, header)
new("UICorner", { CornerRadius = UDim.new(0, 7) }, closeBtn)
new("UIStroke", { Color = TH.line, Transparency = 0.65 }, closeBtn)
conn(closeBtn.MouseEnter, function() tw(closeBtn, 0.12, { TextColor3 = TH.text }) end)
conn(closeBtn.MouseLeave, function() tw(closeBtn, 0.12, { TextColor3 = TH.dim }) end)
fadeLine(body, { Position = UDim2.fromOffset(0, HEADER_H), Size = UDim2.new(1, 0, 0, 1) })

local pagesHolder = new("Frame", {
	Position = UDim2.fromOffset(0, HEADER_H + 1), Size = UDim2.new(1, 0, 1, -(HEADER_H + 1)), BackgroundTransparency = 1, ClipsDescendants = true,
}, body)

-- тонкая обводка окна поверх всего
local rim = new("Frame", {
	Name = "Rim", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20,
}, Window)
new("UICorner", { CornerRadius = UDim.new(0, RADIUS - 1) }, rim)
new("UIStroke", { Color = TH.line, Transparency = 0.55, Thickness = 1 }, rim)

---------------------------------------------------------------------
-- Страницы и виджеты
---------------------------------------------------------------------
local Page = {}
Page.__index = Page
local Pages, TabButtons = {}, {}

local function selectTab(name)
	for n, t in pairs(TabButtons) do
		local on = n == name
		tw(t.head, 0.15, { BackgroundTransparency = on and 0 or 1 })
		tw(t.edge, 0.15, { Transparency = on and 0.7 or 1 })
		tw(t.bar, 0.15, { Size = UDim2.fromOffset(3, on and 16 or 0), BackgroundTransparency = on and 0.05 or 1 })
		tw(t.lbl, 0.15, { TextColor3 = on and TH.text or TH.dim })
		tw(t.icon, 0.15, { ImageColor3 = on and TH.text or TH.dim })
		local list = Pages[n].list
		if on and not list.Visible then
			list.Position = UDim2.fromOffset(0, 10)
			list.Visible = true
			tw(list, 0.18, { Position = UDim2.fromOffset(0, 0) })
		elseif not on then
			list.Visible = false
		end
	end
	titleLbl.Text = name
end

local TAB_ICONS = { ["Буст"] = 109537053598807, ["Экран"] = 70520152532392, ["Инструменты"] = 85345725497834, ["Меню"] = 109485777305919, ["Мир"] = 125685532120024, ["Игрок"] = 105634041692696 }
local tabOrder = 0
local function addTab(name)
	tabOrder += 1
	local head = new("Frame", {
		Size = UDim2.new(1, 0, 0, IS_MOBILE and 34 or 30), BackgroundColor3 = HOVER, BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = tabOrder,
	}, tabBar)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, head)
	local edge = new("UIStroke", { Color = TH.line, Transparency = 1 }, head)
	local bar = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 1, 0.5, 0), Size = UDim2.fromOffset(3, 0),
		BackgroundColor3 = Theme.a, BackgroundTransparency = 1, BorderSizePixel = 0,
	}, head)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
	bind(function() bar.BackgroundColor3 = Theme.a end)
	local lbl = new("TextLabel", {
		Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -42, 1, 0), BackgroundTransparency = 1, Text = name,
		Font = FONT_B, TextSize = TS, TextColor3 = TH.dim, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, head)
	local icon = new("ImageLabel", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1,
		Image = TAB_ICONS[name] and ("rbxassetid://" .. TAB_ICONS[name]) or "", ImageColor3 = TH.dim,
	}, head)
	local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, head)
	if not IS_MOBILE then
		conn(hit.MouseEnter, function() if lbl.TextColor3 == TH.dim then tw(lbl, 0.12, { TextColor3 = Color3.fromRGB(190, 190, 202) }) end end)
		conn(hit.MouseLeave, function() if lbl.TextColor3 ~= TH.text then tw(lbl, 0.12, { TextColor3 = TH.dim }) end end)
	end

	local list = new("ScrollingFrame", {
		Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = IS_MOBILE and 2 or 3, ScrollBarImageColor3 = TH.line, ScrollBarImageTransparency = 0.3,
		ElasticBehavior = Enum.ElasticBehavior.Never, ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false,
	}, pagesHolder)
	new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 16) }, list)

	local page = setmetatable({ list = list, order = 0, cur = nil }, Page)
	Pages[name] = page
	TabButtons[name] = { head = head, edge = edge, bar = bar, lbl = lbl, icon = icon }
	conn(hit.Activated, function() selectTab(name) end)
	return page
end

-- строка: внутри карточки прозрачная, вне карточки сама как карточка
local function row(page, height, nohover)
	page.order += 1
	local inCard = page.cur ~= nil
	local f = new("Frame", {
		Size = UDim2.new(1, 0, 0, height or ROW_H), BorderSizePixel = 0, LayoutOrder = page.order,
		BackgroundColor3 = inCard and HOVER or TH.panel, BackgroundTransparency = inCard and 1 or 0,
	}, inCard and page.cur.holder or page.list)
	if not inCard then
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, f)
		new("UIStroke", { Color = TH.line, Transparency = 0.7 }, f)
	elseif not IS_MOBILE and not nohover then
		conn(f.MouseEnter, function() tw(f, 0.12, { BackgroundTransparency = 0.55 }) end)
		conn(f.MouseLeave, function() tw(f, 0.12, { BackgroundTransparency = 1 }) end)
	end
	return f
end

local function label(parent, text, pos, size, props)
	local l = new("TextLabel", {
		Position = pos, Size = size, BackgroundTransparency = 1, Text = text, Font = FONT, TextSize = TS, TextColor3 = TH.text,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return l
end

-- карточка-секция со сворачиванием
function Page:Section(title, collapsed)
	self.order += 1
	local card = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = TH.panel, BorderSizePixel = 0,
		ClipsDescendants = true, LayoutOrder = self.order,
	}, self.list)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, card)
	new("UIStroke", { Color = TH.line, Transparency = 0.7 }, card)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, card)

	local top = new("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = TH.head, BorderSizePixel = 0, LayoutOrder = 1 }, card)
	label(top, title, UDim2.fromOffset(12, 0), UDim2.new(1, -40, 1, 0), { Font = FONT_B })
	local arrow = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(16, 16),
		BackgroundTransparency = 1, Text = ">", Font = FONT_B, TextSize = 13, TextColor3 = TH.dim, Rotation = collapsed and 0 or 90,
	}, top)
	local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, top)

	local rule = new("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Theme.a, BackgroundTransparency = 0.45, BorderSizePixel = 0, LayoutOrder = 2 }, card)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.25), NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.88, 0.25), NumberSequenceKeypoint.new(1, 1),
		}),
	}, rule)
	bind(function() rule.BackgroundColor3 = Theme.a end)

	local holder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0,
		LayoutOrder = 3, Visible = not collapsed,
	}, card)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, holder)
	new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }, holder)

	local sec = { holder = holder, open = not collapsed }
	self.cur = sec
	conn(hit.Activated, function()
		sec.open = not sec.open
		tw(arrow, 0.15, { Rotation = sec.open and 90 or 0 })
		holder.Visible = sec.open
	end)
end

function Page:Note(text)
	self.order += 1
	local l = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = text,
		Font = FONT, TextSize = 12, TextColor3 = TH.dim, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, LayoutOrder = self.order,
	}, self.cur and self.cur.holder or self.list)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, l)
	return l
end

-- переключатель: чекбокс как в visualsui
function Page:Toggle(o)
	local h = o.desc and (ROW_H + 8) or ROW_H
	local f = row(self, h)
	local box = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Theme.a, BackgroundTransparency = 1, BorderSizePixel = 0,
	}, f)
	new("UICorner", { CornerRadius = UDim.new(0, 4) }, box)
	local edge = new("UIStroke", { Color = TH.line, Transparency = 0.2 }, box)
	local dot = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = TH.bg, BorderSizePixel = 0,
	}, box)
	new("UICorner", { CornerRadius = UDim.new(0, 2) }, dot)
	local nameL
	if o.desc then
		nameL = label(f, o.name, UDim2.fromOffset(36, 5), UDim2.new(1, -46, 0, 17), { Font = FONT_B, TextColor3 = TH.dim })
		label(f, o.desc, UDim2.fromOffset(36, 22), UDim2.new(1, -46, 0, 13), { TextSize = 11, TextColor3 = TH.dim, TextTransparency = 0.25 })
	else
		nameL = label(f, o.name, UDim2.fromOffset(36, 0), UDim2.new(1, -46, 1, 0), { Font = FONT_B, TextColor3 = TH.dim })
	end
	local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, f)

	Flags[o.flag] = o.default or false
	local item = { persist = o.persist ~= false }
	local function paint(animate)
		local on = Flags[o.flag]
		box.BackgroundColor3 = Theme.a
		dot.BackgroundColor3 = onAccent()
		setp(box, { BackgroundTransparency = on and 0.02 or 1 }, animate)
		setp(edge, { Transparency = on and 1 or 0.2 }, animate)
		setp(dot, { Size = on and UDim2.fromOffset(8, 8) or UDim2.fromOffset(0, 0) }, animate)
		setp(nameL, { TextColor3 = on and TH.text or TH.dim }, animate)
	end
	function item.set(v, silent)
		Flags[o.flag] = v and true or false
		paint(true)
		if not silent and o.callback then task.spawn(o.callback, Flags[o.flag]) end
	end
	conn(hit.Activated, function() item.set(not Flags[o.flag]) end)
	Items[o.flag] = item
	bind(function() paint(false) end)
end

-- слайдер: тонкая дорожка без ползунка
function Page:Slider(o)
	local h = IS_MOBILE and 50 or 44
	local f = row(self, h)
	local nameL = label(f, o.name, UDim2.fromOffset(10, 4), UDim2.new(1, -90, 0, 18), { Font = FONT_B, TextColor3 = TH.dim })
	local val = label(f, "", UDim2.new(1, -82, 0, 4), UDim2.fromOffset(72, 18), { Font = FONT_B, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right })
	local bar = new("Frame", {
		Position = UDim2.new(0, 10, 0, h - 16), Size = UDim2.new(1, -20, 0, 6), BackgroundColor3 = TRACK, BorderSizePixel = 0,
	}, f)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bar)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	local fg = new("UIGradient", { Color = accentSeq() }, fill)
	local hit = new("TextButton", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
	}, f)

	local step = o.step or 1
	Flags[o.flag] = o.default
	local item = { persist = o.persist ~= false }
	local function fmt(v)
		local s = (step < 1) and string.format("%.2f", v) or tostring(math.floor(v + 0.5))
		return s .. (o.suffix or "")
	end
	local function paint()
		local t = (Flags[o.flag] - o.min) / (o.max - o.min)
		fill.Size = UDim2.fromScale(t, 1)
		val.Text = fmt(Flags[o.flag])
		fg.Color = accentSeq()
	end
	function item.set(v, silent)
		v = math.clamp(math.floor(v / step + 0.5) * step, o.min, o.max)
		Flags[o.flag] = v
		paint()
		if not silent and o.callback then task.spawn(o.callback, v) end
	end
	local dragging = false
	local function glow(on)
		tw(nameL, 0.12, { TextColor3 = on and TH.text or TH.dim })
	end
	local function fromX(x)
		local t = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		item.set(o.min + (o.max - o.min) * t, o.commit)
	end
	local function isPointer(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
	conn(hit.InputBegan, function(i)
		if isPointer(i) then
			dragging = true
			glow(true)
			self.list.ScrollingEnabled = false
			fromX(i.Position.X)
		end
	end)
	conn(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then fromX(i.Position.X) end
	end)
	conn(UIS.InputEnded, function(i)
		if dragging and isPointer(i) then
			dragging = false
			glow(false)
			self.list.ScrollingEnabled = true
			if o.commit and o.callback then task.spawn(o.callback, Flags[o.flag]) end
		end
	end)
	Items[o.flag] = item
	bind(paint)
end

-- выбор из нескольких вариантов
function Page:Segment(o)
	local f = row(self, 66, true)
	label(f, o.name, UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 18), { Font = FONT_B, TextColor3 = TH.dim })
	local holder = new("Frame", { Position = UDim2.fromOffset(10, 28), Size = UDim2.new(1, -20, 0, 30), BackgroundTransparency = 1 }, f)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
	local n = #o.options
	local buttons = {}
	Flags[o.flag] = o.default
	local item = { persist = o.persist ~= false }
	local function paint()
		for opt, b in pairs(buttons) do
			local on = Flags[o.flag] == opt
			b.btn.BackgroundColor3 = on and Theme.a or CTRL
			b.btn.TextColor3 = on and onAccent() or TH.dim
			b.edge.Transparency = on and 1 or 0.65
		end
	end
	function item.set(v, silent)
		Flags[o.flag] = v
		paint()
		if not silent and o.callback then task.spawn(o.callback, v) end
	end
	for idx, opt in ipairs(o.options) do
		local btn = new("TextButton", {
			Size = UDim2.new(1 / n, -4 * (n - 1) / n, 1, 0), BackgroundColor3 = CTRL, Text = opt, Font = FONT_B,
			TextSize = IS_MOBILE and 11 or 12, TextColor3 = TH.dim, AutoButtonColor = false, LayoutOrder = idx, TextTruncate = Enum.TextTruncate.AtEnd,
		}, holder)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
		local edge = new("UIStroke", { Color = TH.line, Transparency = 0.65 }, btn)
		buttons[opt] = { btn = btn, edge = edge }
		conn(btn.Activated, function() item.set(opt) end)
	end
	Items[o.flag] = item
	bind(paint)
end

function Page:Buttons(list)
	local f = row(self, ROW_H + 4, true)
	f.BackgroundTransparency = 1
	local stroke = f:FindFirstChildOfClass("UIStroke")
	if stroke then stroke:Destroy() end
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3) }, f)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, f)
	local n = #list
	for idx, b in ipairs(list) do
		local base = UDim2.new(1 / n, -6 * (n - 1) / n, 1, 0)
		local btn = new("TextButton", {
			Size = base, BackgroundColor3 = b.accent and Theme.a or CTRL, BackgroundTransparency = 0,
			Text = b.text, Font = FONT_B, TextSize = TS, TextColor3 = b.accent and onAccent() or TH.text, AutoButtonColor = false, LayoutOrder = idx,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, f)
		new("UICorner", { CornerRadius = UDim.new(0, 7) }, btn)
		if not b.accent then new("UIStroke", { Color = TH.line, Transparency = 0.65 }, btn) end
		if b.accent then
			bind(function() btn.BackgroundColor3 = Theme.a; btn.TextColor3 = onAccent() end)
		end
		conn(btn.Activated, function()
			tw(btn, 0.07, { BackgroundTransparency = 0.3 })
			task.delay(0.08, function() if btn.Parent then tw(btn, 0.12, { BackgroundTransparency = 0 }) end end)
			task.spawn(b.callback, btn)
		end)
		if b.ref then b.ref(btn) end
	end
end

-- горячая клавиша (только ПК)
local Keybinds, capturing = {}, false
function Page:Keybind(o)
	local f = row(self, ROW_H)
	label(f, o.name, UDim2.fromOffset(10, 0), UDim2.new(1, -130, 1, 0), { Font = FONT_B, TextColor3 = TH.dim })
	local btn = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(104, 24),
		BackgroundColor3 = CTRL, Text = "", Font = FONT_B, TextSize = 12, TextColor3 = TH.text, AutoButtonColor = false,
	}, f)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
	new("UIStroke", { Color = TH.line, Transparency = 0.65 }, btn)
	Flags[o.flag] = o.default or "None"
	local item = { persist = true }
	function item.set(v)
		Flags[o.flag] = v
		btn.Text = (v == "None") and "—" or v
	end
	item.set(Flags[o.flag])
	conn(btn.Activated, function()
		capturing = true
		btn.Text = "нажми клавишу…"
		local c
		c = UIS.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Keyboard then
				c:Disconnect()
				capturing = false
				if i.KeyCode == Enum.KeyCode.Escape then
					item.set(o.required and (o.default or "None") or "None")
				else
					item.set(i.KeyCode.Name)
				end
			end
		end)
	end)
	Items[o.flag] = item
	Keybinds[#Keybinds + 1] = { flag = o.flag, callback = o.callback }
end

-- поле ввода
function Page:Input(o)
	local f = row(self, 66, true)
	label(f, o.name, UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 18), { Font = FONT_B, TextColor3 = TH.dim })
	local box = new("TextBox", {
		Position = UDim2.fromOffset(10, 28), Size = UDim2.new(1, -20, 0, 30), BackgroundColor3 = CTRL,
		Text = "", PlaceholderText = o.placeholder or "", PlaceholderColor3 = TH.dim, Font = FONT, TextSize = 12, TextColor3 = TH.text,
		ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, f)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, box)
	new("UIStroke", { Color = TH.line, Transparency = 0.65 }, box)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, box)
	conn(box.FocusLost, function()
		local text = box.Text
		if text ~= "" then
			box.Text = ""
			task.spawn(o.callback, text)
		end
	end)
end

-- панель мониторинга: FPS, 1% low, пинг, память и график
local Dash
function Page:Dashboard()
	local h = IS_MOBILE and 120 or 128
	local f = row(self, h, true)
	local big = label(f, "--", UDim2.fromOffset(14, 6), UDim2.fromOffset(104, 38), { Font = Enum.Font.GothamBlack, TextSize = 32 })
	label(f, "FPS", UDim2.fromOffset(16, 42), UDim2.fromOffset(100, 14), { TextSize = 11, TextColor3 = TH.dim, Font = FONT_B })
	local none = Enum.TextTruncate.None
	label(f, "1% low\nПинг\nПамять", UDim2.fromOffset(122, 8), UDim2.fromOffset(66, 52),
		{ TextSize = 12, TextColor3 = TH.dim, Font = FONT_B, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = none })
	local vals = label(f, "--\n--\n--", UDim2.fromOffset(190, 8), UDim2.new(1, -200, 0, 52),
		{ TextSize = 12, Font = FONT_B, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = none })
	local holder = new("Frame", { Position = UDim2.new(0, 12, 0, 64), Size = UDim2.new(1, -24, 0, h - 74), BackgroundTransparency = 1 }, f)
	local N, bars = 40, {}
	for i = 1, N do
		local b = new("Frame", {
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new((i - 1) / N, 0, 1, 0), Size = UDim2.new(1 / N, -2, 0.04, 0),
			BackgroundColor3 = Theme.a, BackgroundTransparency = 0.25, BorderSizePixel = 0,
		}, holder)
		new("UICorner", { CornerRadius = UDim.new(0, 2) }, b)
		bars[i] = b
	end
	Dash = {}
	function Dash.visible() return f.Visible and f.Parent ~= nil and Pages["Буст"].list.Visible end
	function Dash.update(fps, low, ping, mem, hist)
		big.Text = tostring(math.floor(fps + 0.5))
		big.TextColor3 = fpsColor(fps)
		vals.Text = string.format("%d\n%d ms\n%d MB", low, ping, mem)
		local mx = 60
		for _, v in ipairs(hist) do if v > mx then mx = v end end
		mx *= 1.1
		for i = 1, N do
			local v = hist[#hist - N + i]
			if v then
				bars[i].Size = UDim2.new(1 / N, -2, math.clamp(v / mx, 0.04, 1), 0)
				bars[i].BackgroundColor3 = fpsColor(v)
			else
				bars[i].Size = UDim2.new(1 / N, -2, 0.04, 0)
			end
		end
	end
end

---------------------------------------------------------------------
-- Уведомления, blur, перетаскивание, открытие меню
---------------------------------------------------------------------
local TOAST_W, TOAST_H = IS_MOBILE and 206 or 232, IS_MOBILE and 40 or 44
local toastHolder = new("Frame", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12),
	Size = UDim2.fromOffset(TOAST_W, 400), BackgroundTransparency = 1,
}, gui)
new("UIListLayout", {
	Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right,
}, toastHolder)
local toastN = 0
Notify = function(title, text, dur)
	if not ALIVE or Flags.notify == false then return end
	dur = (dur or 3) * (Flags.notify_time or 1)
	toastN += 1
	local wrap = new("Frame", { Size = UDim2.fromOffset(TOAST_W, TOAST_H), BackgroundTransparency = 1, LayoutOrder = -toastN }, toastHolder)
	local off = TOAST_W + 30
	local t = new("CanvasGroup", {
		Position = UDim2.fromOffset(off, 0), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1,
	}, wrap)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, t)
	local g = new("Frame", { Size = UDim2.fromScale(1, 1) }, t)
	applyGlass(g, -0.02, 8, TH.panel)
	local bar = new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = Theme.a, BorderSizePixel = 0 }, t)
	Logo(t, 22, UDim2.fromOffset(12, (TOAST_H - 22) / 2), true)
	label(t, tostring(title), UDim2.fromOffset(42, 5), UDim2.new(1, -50, 0, 16), { Font = FONT_B, TextSize = 12 })
	label(t, tostring(text or ""), UDim2.fromOffset(42, 21), UDim2.new(1, -50, 0, 14), { TextSize = 11, TextColor3 = TH.dim })
	local life = new("Frame", {
		Position = UDim2.new(0, 12, 1, -3), Size = UDim2.new(1, -24, 0, 2), BackgroundColor3 = Theme.a, BackgroundTransparency = 0.3, BorderSizePixel = 0,
	}, t)
	tw(t, 0.4, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Back)
	tw(t, 0.25, { GroupTransparency = 0 })
	TweenService:Create(life, TweenInfo.new(dur, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) }):Play()
	task.delay(dur, function()
		if not wrap.Parent then return end
		tw(t, 0.3, { Position = UDim2.fromOffset(off, 0), GroupTransparency = 1 }, Enum.EasingStyle.Quint)
		task.wait(0.32)
		if wrap.Parent then
			tw(wrap, 0.15, { Size = UDim2.fromOffset(TOAST_W, 0) })
			task.wait(0.16)
			wrap:Destroy()
		end
	end)
end

-- blur мира под меню даёт эффект матового стекла
local blur = new("BlurEffect", { Name = "ThiodesmaBlur", Size = 0, Enabled = false }, Lighting)
local function blurTo(size)
	if size > 0 then
		blur.Enabled = true
		tw(blur, 0.25, { Size = size })
	else
		tw(blur, 0.2, { Size = 0 })
		task.delay(0.22, function() if blur.Parent and blur.Size < 0.1 then blur.Enabled = false end end)
	end
end

local function clampToScreen(t)
	local vp, ap, sz, pos = gui.AbsoluteSize, t.AnchorPoint, t.AbsoluteSize, t.AbsolutePosition
	local x = math.clamp(pos.X, 0, math.max(vp.X - sz.X, 0))
	local y = math.clamp(pos.Y, 0, math.max(vp.Y - sz.Y, 0))
	t.Position = UDim2.fromOffset(x + ap.X * sz.X, y + ap.Y * sz.Y)
end
local function draggable(handle, target, onTap)
	local dragging, moved, dragStart, startPos = false, false, nil, nil
	local function isPointer(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
	conn(handle.InputBegan, function(i)
		if isPointer(i) then dragging, moved, dragStart, startPos = true, false, i.Position, target.Position end
	end)
	conn(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - dragStart
			if d.Magnitude > 6 then moved = true end
			if moved then
				target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	conn(UIS.InputEnded, function(i)
		if dragging and isPointer(i) then
			dragging = false
			if moved then clampToScreen(target) elseif onTap then onTap() end
		end
	end)
end

local isOpen = false
local function setOpen(v)
	if v == isOpen then return end
	isOpen = v
	local base = Flags.ui_scale or 1
	local anim = Flags.menu_anim ~= false
	if v then
		Window.Visible = true
		if anim then
			winScale.Scale = base * 0.94
			Window.GroupTransparency = 1
			tw(winScale, 0.22, { Scale = base }, Enum.EasingStyle.Back)
			tw(Window, 0.2, { GroupTransparency = 0 })
		else
			winScale.Scale = base
			Window.GroupTransparency = 0
		end
		blurTo(Flags.menu_blur and Flags.blur_size or 0)
	else
		if anim then
			tw(winScale, 0.15, { Scale = base * 0.95 })
			tw(Window, 0.15, { GroupTransparency = 1 })
		else
			Window.GroupTransparency = 1
		end
		blurTo(0)
		task.delay(anim and 0.17 or 0, function() if not isOpen then Window.Visible = false end end)
	end
end
draggable(header, Window)
draggable(sideDrag, Window)
conn(closeBtn.Activated, function() setOpen(false) end)

-- плавающая кнопка с логотипом
local floatSize = IS_MOBILE and 50 or 44
local floatBtn = new("Frame", {
	Position = UDim2.new(1, -66, 0.35, 0), Size = UDim2.fromOffset(floatSize, floatSize), BackgroundTransparency = 1, Visible = false,
}, gui)
Logo(floatBtn, floatSize, nil, false, true)
local floatHit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, floatBtn)
draggable(floatHit, floatBtn, function() setOpen(not isOpen) end)

-- FPS-монитор
local hud = new("Frame", { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Visible = false }, gui)
applyGlass(hud, 0.05, 8)
table.remove(GlassFrames)
local hudScale = new("UIScale", { Scale = 1 }, hud)
new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 12) }, hud)
Logo(hud, 20, UDim2.fromOffset(0, 5), false)
local hudText = new("TextLabel", {
	Position = UDim2.fromOffset(28, 0), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1,
	Text = "-- FPS", Font = FONT_B, TextSize = 12, TextColor3 = WHITE,
}, hud)
local hudHit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5 }, hud)
draggable(hudHit, hud)

-- быстрая панель (особенно удобна на телефоне)
local dock = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(0, 40),
	AutomaticSize = Enum.AutomaticSize.X, Visible = false,
}, gui)
applyGlass(dock, 0.02, 9)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, dock)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
}, dock)
local gripHolder = new("Frame", { Size = UDim2.fromOffset(12, 32), BackgroundTransparency = 1, LayoutOrder = 0 }, dock)
local grip = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 18),
	BackgroundColor3 = TH.line, BackgroundTransparency = 0, BorderSizePixel = 0,
}, gripHolder)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, grip)
local gripHit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, gripHolder)
draggable(gripHit, dock)

local dockBtns = {}
local function dockButton(order, key, title, cb)
	local btn = new("TextButton", {
		Size = UDim2.fromOffset(IS_MOBILE and 76 or 86, 32), BackgroundColor3 = CTRL, BackgroundTransparency = 0,
		Text = "", AutoButtonColor = false, LayoutOrder = order,
	}, dock)
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, btn)
	new("UIStroke", { Color = TH.line, Transparency = 0.65 }, btn)
	label(btn, title, UDim2.fromOffset(0, 2), UDim2.new(1, 0, 0, 12), { TextSize = 9, Font = FONT_B, TextColor3 = TH.dim, TextXAlignment = Enum.TextXAlignment.Center })
	local val = label(btn, "", UDim2.fromOffset(2, 14), UDim2.new(1, -4, 0, 16), { TextSize = 11, Font = FONT_B, TextXAlignment = Enum.TextXAlignment.Center })
	conn(btn.Activated, function() task.spawn(cb) end)
	dockBtns[key] = val
end
local function dockSet(key, text, on)
	local v = dockBtns[key]
	if v then
		v.Text = text
		v.TextColor3 = on and Theme.a or TH.dim
	end
end
local function dockRefresh()
	if not dock.Visible then return end
	dockSet("boost", Flags.preset or "Выкл", (Flags.preset or "Выкл") ~= "Выкл")
	dockSet("screen", Flags.stretch_mode or "Выкл", (Flags.stretch_mode or "Выкл") ~= "Выкл")
	dockSet("afk", Flags.afk and "Вкл" or "Выкл", Flags.afk)
	dockSet("fps", Flags.hud_on and "Вкл" or "Выкл", Flags.hud_on)
	dockSet("menu", isOpen and "Скрыть" or "Открыть", isOpen)
end
local function cycle(list, cur)
	for i, v in ipairs(list) do if v == cur then return list[i % #list + 1] end end
	return list[1]
end

---------------------------------------------------------------------
-- МОНИТОРИНГ, ЗАМЕР FPS
---------------------------------------------------------------------
local fpsFrames, fpsAccum = 0, 0
local fpsHist, fpsRecent = {}, {}
local dts, dtIdx, dtCount = {}, 1, 0
local lowVal, lowTick = 60, 0
local bench

local function computeLow(list, n)
	if n < 10 then return 0 end
	local tmp = table.create(n)
	for i = 1, n do tmp[i] = list[i] end
	table.sort(tmp, function(a, b) return a > b end)
	local k = math.max(1, math.floor(n * 0.01 + 0.5))
	local s = 0
	for i = 1, k do s += tmp[i] end
	return 1 / (s / k)
end

conn(RunService.RenderStepped, function(dt)
	fpsAccum += dt
	fpsFrames += 1
	dts[dtIdx] = dt
	dtIdx = dtIdx % 300 + 1
	if dtCount < 300 then dtCount += 1 end
	if bench then bench.sum += dt; bench.n += 1; bench.list[#bench.list + 1] = dt end

	if isOpen or floatBtn.Visible then
		local r = (os.clock() * 60) % 360
		for i = #Spinners, 1, -1 do
			local g = Spinners[i]
			if g.Parent then g.Rotation = r else table.remove(Spinners, i) end
		end
	end

	if fpsAccum >= 0.25 then
		local fps = fpsFrames / fpsAccum
		fpsFrames, fpsAccum = 0, 0
		fpsHist[#fpsHist + 1] = fps
		if #fpsHist > 60 then table.remove(fpsHist, 1) end
		fpsRecent[#fpsRecent + 1] = fps
		if #fpsRecent > 16 then table.remove(fpsRecent, 1) end

		local needHud = hud.Visible
		local needDash = Dash and Dash.visible() and isOpen
		lowTick += 1
		if (needHud or needDash) and lowTick % 4 == 0 then lowVal = computeLow(dts, dtCount) end

		if needHud or needDash then
			local ping, mem = 0, 0
			pcall(function() ping = Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
			pcall(function() mem = Stats:GetTotalMemoryUsageMb() end)
			if needHud then
				if Flags.hud_mode == "Компакт" then
					hudText.Text = string.format("%d FPS", fps)
				else
					hudText.Text = string.format("%d FPS  ·  low %d  ·  %d ms  ·  %d MB", fps, lowVal, ping, mem)
				end
				hudText.TextColor3 = fpsColor(fps)
			end
			if needDash then Dash.update(fps, lowVal, ping, mem, fpsHist) end
		end
		dockRefresh()
	end
end)

local benchPrev, benchLast
local benchInfo
local function benchText()
	local function fmt(b) return string.format("%d FPS (low %d)", b.avg, b.low) end
	if benchPrev and benchLast then
		local pct = (benchLast.avg / benchPrev.avg - 1) * 100
		return string.format("До: %s\nПосле: %s\nИзменение: %+.0f%%", fmt(benchPrev), fmt(benchLast), pct)
	elseif benchLast then
		return "Замер: " .. fmt(benchLast) .. "\nВключи буст и сделай второй замер для сравнения."
	end
	return "Замеров пока нет."
end
local function runBench()
	if bench then return end
	bench = { sum = 0, n = 0, list = {} }
	Notify("Замер FPS", "5 секунд, не закрывай игру…", 4)
	task.delay(5, function()
		local b = bench
		bench = nil
		if not ALIVE or not b or b.sum <= 0 then return end
		local res = { avg = b.n / b.sum, low = computeLow(b.list, #b.list) }
		benchPrev, benchLast = benchLast, res
		if benchInfo then benchInfo.Text = benchText() end
		if benchPrev then
			Notify("Замер FPS", string.format("%d → %d  (%+.0f%%)", benchPrev.avg, res.avg, (res.avg / benchPrev.avg - 1) * 100), 6)
		else
			Notify("Замер FPS", string.format("Средний: %d · low: %d", res.avg, res.low), 5)
		end
	end)
end

---------------------------------------------------------------------
-- ПРЕСЕТЫ И АДАПТИВНЫЙ БУСТ
---------------------------------------------------------------------
local LEVELS = { "Выкл", "Лёгкий", "Средний", "Жёсткий", "Картошка" }
local BOOST_DEFAULTS = {
	shadow = false, fx = false, parts = false, lights = false, smooth = false, tex = false, acc = false,
	water = false, mesh = false, compat = false, fog = false, fogdist = 500, quality = 0,
}
local PRESETS = {
	["Выкл"] = {},
	["Лёгкий"] = { shadow = true, fx = true },
	["Средний"] = { shadow = true, fx = true, parts = true, lights = true, smooth = true, water = true, quality = 5 },
	["Жёсткий"] = { shadow = true, fx = true, parts = true, lights = true, smooth = true, water = true, tex = true, mesh = true, compat = true, acc = true, quality = 2 },
	["Картошка"] = { shadow = true, fx = true, parts = true, lights = true, smooth = true, water = true, tex = true, mesh = true, compat = true, acc = true, quality = 1, fog = true, fogdist = 350 },
}
local function applyPreset(name)
	local p = PRESETS[name] or {}
	for flag, def in pairs(BOOST_DEFAULTS) do
		local want = p[flag]
		if want == nil then want = def end
		if Flags[flag] ~= want and Items[flag] then Items[flag].set(want) end
	end
end
local function levelIndex()
	for i, n in ipairs(LEVELS) do if n == Flags.preset then return i end end
	return 1
end

local adaptLow, adaptHigh, adaptCool = 0, 0, 0
task.spawn(function()
	while ALIVE do
		task.wait(2)
		if Flags.adaptive and not Flags.afk and not bench and focused and #fpsRecent >= 12 and os.clock() >= adaptCool and Items.preset then
			local sum = 0
			for _, v in ipairs(fpsRecent) do sum += v end
			local avg = sum / #fpsRecent
			local lvl = levelIndex()
			local function go(n)
				Items.preset.set(LEVELS[n])
				Notify("Адаптивный буст", string.format("Уровень: %s (было %d FPS)", LEVELS[n], avg), 4)
				table.clear(fpsRecent)
				adaptLow, adaptHigh = 0, 0
			end
			if avg < Flags.target_fps * 0.9 then
				adaptLow += 1; adaptHigh = 0
				if adaptLow >= 2 and lvl < #LEVELS then go(lvl + 1); adaptCool = os.clock() + 12 end
			elseif avg > Flags.target_fps * 1.7 and lvl > 1 then
				adaptHigh += 1; adaptLow = 0
				if adaptHigh >= 5 then go(lvl - 1); adaptCool = os.clock() + 20 end
			else
				adaptLow, adaptHigh = 0, 0
			end
		end
	end
end)

---------------------------------------------------------------------
-- КОНФИГ (общий, для каждой игры, буфер обмена)
---------------------------------------------------------------------
local CFG_DIR = "ThiodesmaBoost"
local CFG_FILE = CFG_DIR .. "/config.json"
local GAME_FILE = CFG_DIR .. "/game_" .. tostring(game.PlaceId) .. ".json"

local function collectConfig()
	local d = {}
	for flag, item in pairs(Items) do
		if item.persist then d[flag] = Flags[flag] end
	end
	return d
end
local function applyConfigTable(data)
	if type(data) ~= "table" then return false end
	if type(data.preset) == "string" and Items.preset then Items.preset.set(data.preset, true) end
	for flag, v in pairs(data) do
		local item = Items[flag]
		if flag ~= "preset" and item and item.persist and type(v) == type(Flags[flag]) then item.set(v) end
	end
	repaint(); updateGlass()
	return true
end
local function saveConfig(path, text)
	if not (writefile and makefolder) then Notify("Конфиг", "Файлы недоступны в этом экзекуторе", 4); return end
	pcall(function() if isfolder and not isfolder(CFG_DIR) then makefolder(CFG_DIR) end end)
	local ok = pcall(writefile, path, HttpService:JSONEncode(collectConfig()))
	Notify("Конфиг", ok and ("Сохранено: " .. text) or "Не удалось сохранить", 3)
end
local function loadFile(path, needAutoload)
	if not (readfile and isfile and isfile(path)) then return false end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
	if not ok or type(data) ~= "table" then return false end
	if needAutoload and not data.autoload then return false end
	return applyConfigTable(data)
end

---------------------------------------------------------------------
-- СТРАНИЦЫ
---------------------------------------------------------------------
local pBoost = addTab("Буст")
local pWorld = addTab("Мир")
local pScreen = addTab("Экран")
local pPlayer = addTab("Игрок")
local pTools = addTab("Инструменты")
local pMenu = addTab("Меню")

-- ===== БУСТ =====
pBoost:Dashboard()

pBoost:Section("Пресет и автоматика")
pBoost:Segment({
	name = "Профиль производительности", flag = "preset", default = "Выкл",
	options = LEVELS, callback = applyPreset,
})
local sceneInfo
local lastRec
pBoost:Buttons({
	{ text = "Анализ карты", accent = true, callback = function()
		if Boost.analyzing then return end
		sceneInfo.Text = "Анализирую карту…"
		Boost.analyze(function(c, rec)
			lastRec = rec
			sceneInfo.Text = string.format(
				"Объектов: %d · деталей: %d\nЧастиц: %d · света: %d · декалей: %d · PBR: %d\nРекомендую: %s",
				c.total, c.parts, c.particles, c.lights, c.decals, c.pbr, rec)
		end)
	end },
	{ text = "Применить совет", callback = function()
		if lastRec and Items.preset then Items.preset.set(lastRec) else Notify("Совет", "Сначала сделай анализ карты", 3) end
	end },
})
sceneInfo = pBoost:Note("Анализ карты считает частицы, свет и детали и подсказывает подходящий пресет.")
pBoost:Toggle({ name = "Адаптивный буст", flag = "adaptive", desc = "Сам повышает или понижает пресет по FPS" })
pBoost:Slider({ name = "Целевой FPS", flag = "target_fps", min = 30, max = 144, default = 60, step = 5, suffix = " fps" })
pBoost:Toggle({ name = "Режим 120 FPS", flag = "mode120", desc = "Снимает лимит, цель 120, буст подстраивается сам", callback = function(on)
	if on then
		if not setfpscap then Notify("120 FPS", "Экзекутор без setfpscap: лимит кадров не снять", 5) end
		Items.fpscap_on.set(true); Items.fpscap.set(120)
		Items.target_fps.set(120); Items.adaptive.set(true)
		Items.bg_save.set(true)
		if levelIndex() < 3 then Items.preset.set("Средний") end
		Items.sky.set(true)
		Notify("120 FPS", "Включено. Если не хватает, буст усилится сам", 4)
	else
		Items.adaptive.set(false); Items.fpscap_on.set(false); Items.sky.set(false)
		Items.target_fps.set(60); Items.preset.set("Выкл")
	end
end })

pBoost:Section("Графика")
pBoost:Toggle({ name = "Убрать тени", flag = "shadow", desc = "Глобальные тени и тени деталей",
	callback = function(on) Boost.group("shadow")(on); Boost.shadows(on) end })
pBoost:Toggle({ name = "Убрать пост-эффекты", flag = "fx", desc = "Bloom, Blur, SunRays, DepthOfField", callback = Boost.group("fx") })
pBoost:Toggle({ name = "Гладкие материалы", flag = "smooth", desc = "Всё становится SmoothPlastic", callback = Boost.group("smooth") })
pBoost:Toggle({ name = "Убрать текстуры и декали", flag = "tex", desc = "Самый большой прирост, картинка проще", callback = Boost.group("tex") })
pBoost:Toggle({ name = "Убрать частицы и следы", flag = "parts", desc = "Огонь, дым, трейлы, лучи", callback = Boost.group("parts") })
pBoost:Toggle({ name = "Выключить динамический свет", flag = "lights", desc = "Point, Spot и Surface light", callback = Boost.group("lights") })
pBoost:Toggle({ name = "Упростить чужих персонажей", flag = "acc", desc = "Скрывает аксессуары других игроков", callback = Boost.group("acc") })
pBoost:Toggle({ name = "Упростить воду и траву", flag = "water", desc = "Без волн, отражений и декора", callback = Boost.water })
pBoost:Toggle({ name = "Низкая детализация мешей", flag = "mesh", callback = Boost.mesh })
pBoost:Toggle({ name = "Упрощённое освещение", flag = "compat", desc = "Compatibility, нужен sethiddenproperty", callback = Boost.compat })
pBoost:Slider({ name = "Уровень графики (0 = не менять)", flag = "quality", min = 0, max = 10, default = 0, step = 1, commit = true, callback = Boost.quality })

pWorld:Section("Мир и звук")
pWorld:Toggle({ name = "Убрать небо и облака", flag = "sky", desc = "Атмосфера и облака, меньше нагрузка", callback = Boost.sky })
pWorld:Toggle({ name = "Фиксированное время суток", flag = "clock_on", callback = Boost.clock })
pWorld:Slider({ name = "Время суток", flag = "clock", min = 0, max = 24, default = 14, step = 0.5, suffix = " ч", callback = function() if Flags.clock_on then Boost.clock(true) end end })
pWorld:Toggle({ name = "Яркий свет (Fullbright)", flag = "fullbright", desc = "Светлее в тёмных местах", callback = Boost.fullbright })
pWorld:Toggle({ name = "Свой уровень громкости", flag = "vol_on", desc = "Общая громкость игры", callback = function() Boost.volume() end })
pWorld:Slider({ name = "Громкость", flag = "vol", min = 0, max = 100, default = 50, step = 5, suffix = "%", callback = function() if Flags.vol_on then Boost.volume() end end })

pWorld:Section("Жёсткий режим", true)
pWorld:Toggle({ name = "Убрать плашки и подсветки", flag = "hard_gui", desc = "BillboardGui и Highlight в мире", callback = Boost.group("gui") })
pWorld:Toggle({ name = "Убрать ники и здоровье чужих", flag = "hard_names", desc = "Над головами игроков пусто", callback = Boost.group("names") })
pWorld:Toggle({ name = "Простые меши (Performance)", flag = "hard_fid", desc = "Меньше полигонов у всех мешей", callback = Boost.group("fid") })
pWorld:Toggle({ name = "Реже считать физику мира", flag = "hard_phys", desc = "Физика окружения через кадр, меньше нагрузка", callback = Boost.physics })
pWorld:Buttons({
	{ text = "ТУРБО: всё на максимум", accent = true, callback = function()
		for _, f in ipairs({ "shadow", "fx", "smooth", "tex", "parts", "lights", "acc", "water", "mesh", "fog", "hard_gui", "hard_names", "hard_fid", "hard_phys", "sky", "hide_far" }) do
			if Items[f] then Items[f].set(true) end
		end
		if sethiddenproperty and Items.compat then Items.compat.set(true) end
		Items.quality.set(1)
		if setfpscap then Items.fpscap_on.set(true); Items.fpscap.set(Flags.mode120 and 120 or 240) end
		Notify("ТУРБО", "Максимальный буст включён. Картинка станет очень простой", 5)
	end },
	{ text = "Выключить ТУРБО", callback = function()
		for _, f in ipairs({ "shadow", "fx", "smooth", "tex", "parts", "lights", "acc", "water", "mesh", "fog", "hard_gui", "hard_names", "hard_fid", "hard_phys", "sky", "hide_far", "compat" }) do
			if Items[f] then Items[f].set(false) end
		end
		Items.quality.set(0)
		Notify("ТУРБО", "Выключено, всё возвращено", 3)
	end },
})

pWorld:Section("Дальность и игроки")
pWorld:Toggle({ name = "Ограничить дальность (туман)", flag = "fog", callback = Boost.fog })
pWorld:Slider({ name = "Дальность тумана", flag = "fogdist", min = 100, max = 2000, default = 500, step = 50, suffix = " st", commit = true,
	callback = function() if Flags.fog then Boost.fog(true) end end })
pWorld:Toggle({ name = "Скрывать далёких игроков", flag = "hide_far", desc = "Только у тебя на экране",
	callback = function(on) if not on then clearHidden() end end })
pWorld:Slider({ name = "Дистанция скрытия", flag = "hide_dist", min = 50, max = 600, default = 150, step = 10, suffix = " st" })

pBoost:Section("Частота кадров")
pBoost:Toggle({ name = "Снять лимит FPS", flag = "fpscap_on", desc = "Нужен setfpscap", callback = function(on)
	if not Boost.fpsCap() and on then Notify("Недоступно", "Экзекутор не поддерживает setfpscap", 4) end
end })
pBoost:Slider({ name = "Лимит FPS", flag = "fpscap", min = 30, max = 360, default = 144, step = 10, commit = true, callback = function() Boost.fpsCap() end })
pBoost:Toggle({ name = "Экономия в фоне", flag = "bg_save", desc = "15 FPS, пока окно игры не активно", callback = function() Boost.fpsCap() end })
pBoost:Toggle({ name = "Режим AFK (выкл. 3D-рендер)", flag = "afk", persist = false, desc = "Минимальная нагрузка, экран пустой", callback = Boost.afk })

-- ===== ЭКРАН =====
local RATIOS = { ["16:9"] = 16 / 9, ["16:10"] = 1.6, ["3:2"] = 1.5, ["4:3"] = 4 / 3, ["5:4"] = 1.25, ["1:1"] = 1 }
pScreen:Section("Растяг / стяг")
pScreen:Segment({ name = "Режим", flag = "stretch_mode", default = "Выкл", options = { "Выкл", "Растяг", "Стяг", "Своё" } })
pScreen:Segment({ name = "Целевое соотношение (для Растяг)", flag = "stretch_ratio", persist = false, default = "", options = { "16:9", "16:10", "3:2", "4:3", "5:4", "1:1" },
	callback = function(name)
		local cam = Workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(16, 9)
		local cur = vp.X / vp.Y
		local target = RATIOS[name]
		if not target then return end
		Items.stretch_amt.set(math.clamp(target / cur, 0.4, 0.95))
		if Flags.stretch_mode == "Выкл" then Items.stretch_mode.set("Растяг") end
		if target >= cur then Notify("Соотношение", "Твой экран уже уже этого формата, эффект слабый", 4) end
	end })
pScreen:Slider({ name = "Сила (для Растяг / Стяг)", flag = "stretch_amt", min = 0.4, max = 0.95, default = 0.75, step = 0.01 })
pScreen:Slider({ name = "Своё: по горизонтали", flag = "sx", min = 0.4, max = 1.6, default = 1, step = 0.01 })
pScreen:Slider({ name = "Своё: по вертикали", flag = "sy", min = 0.4, max = 1.6, default = 1, step = 0.01 })
pScreen:Note("Растяг делает картинку шире, Стяг уже. Меньше значение = сильнее эффект. Если в твоей игре эффект зеркальный, поменяй режимы местами или используй «Своё». Растяг и стяг меняют только картинку и на FPS не влияют.")
pScreen:Section("Камера")
pScreen:Toggle({ name = "Свой FOV", flag = "fov_on" })
pScreen:Slider({ name = "Поле зрения", flag = "fov", min = 40, max = 120, default = 70, step = 1, suffix = "°" })
pScreen:Toggle({ name = "Своя дальность зума камеры", flag = "zoom_on", callback = Boost.zoom })
pScreen:Slider({ name = "Макс. зум камеры", flag = "zoom", min = 20, max = 1000, default = 128, step = 10, callback = function() if Flags.zoom_on then Boost.zoom() end end })

-- ===== ИНСТРУМЕНТЫ =====
pTools:Section("Отображение")
pTools:Toggle({ name = "FPS-монитор", flag = "hud_on", default = true, desc = "Можно двигать пальцем или мышью", callback = function(on) hud.Visible = on; dockRefresh() end })
pTools:Segment({ name = "Вид монитора", flag = "hud_mode", default = "Полный", options = { "Компакт", "Полный" } })
pTools:Toggle({ name = "Плавающая кнопка меню", flag = "float_btn", default = IS_MOBILE, callback = function(on) floatBtn.Visible = on end })
pTools:Toggle({ name = "Быстрая панель", flag = "dock_on", default = IS_MOBILE, desc = "Буст, экран, AFK, FPS и меню в одно касание",
	callback = function(on) dock.Visible = on; dockRefresh() end })

pTools:Section("Диагностика")
benchInfo = nil
pTools:Buttons({
	{ text = "Замер FPS (5с)", accent = true, callback = runBench },
	{ text = "Сбросить замеры", callback = function()
		benchPrev, benchLast = nil, nil
		if benchInfo then benchInfo.Text = benchText() end
	end },
})
benchInfo = pTools:Note("Замеров пока нет.")
pTools:Buttons({
	{ text = "Очистить память", callback = function()
		local before = collectgarbage("count")
		pcall(collectgarbage, "collect")
		Notify("Память", string.format("Освобождено ~%.1f MB", math.max(before - collectgarbage("count"), 0) / 1024), 3)
	end },
})

pTools:Section("Автоматика")
pTools:Toggle({ name = "Автоочистка памяти", flag = "autoclean", desc = "Периодически чистит память скрипта" })
pTools:Slider({ name = "Интервал очистки", flag = "clean_every", min = 15, max = 300, default = 60, step = 5, suffix = " с" })
pTools:Toggle({ name = "Предупреждать о просадке FPS", flag = "fps_alert", desc = "Уведомление, если FPS долго низкий" })
pTools:Slider({ name = "Порог просадки", flag = "alert_fps", min = 15, max = 60, default = 30, step = 5, suffix = " fps" })

pPlayer:Section("Анти-аим и вид игрока")
pPlayer:Toggle({ name = "Анти-аим", flag = "aa_on", desc = "Персонаж крутится, по нему сложнее целиться", callback = Boost.aa })
pPlayer:Segment({ name = "Режим анти-аима", flag = "aa_mode", options = { "Кручение", "Рывки" }, default = "Кручение" })
pPlayer:Slider({ name = "Скорость кручения", flag = "aa_speed", min = 100, max = 3000, default = 900, step = 50, suffix = "°/с" })
pPlayer:Toggle({ name = "Хамелеон и глитч", flag = "skin_on", desc = "Переливающийся металл, не прозрачный", callback = Boost.skin })
pPlayer:Segment({ name = "Стиль вида", flag = "skin_mode", options = { "Хамелеон", "Глитч", "Всё сразу" }, default = "Хамелеон" })
pPlayer:Slider({ name = "Скорость переливания", flag = "skin_speed", min = 1, max = 20, default = 5, step = 1 })
pPlayer:Note("Вид хамелеона виден только тебе. Вращение анти-аима видят все игроки.")

pPlayer:Section("Защита")
pPlayer:Toggle({ name = "Анти-AFK", flag = "anti_afk", desc = "Не даёт кикнуть за бездействие" })

pTools:Section("Статистика и серверы")
statNote = pTools:Note("Сессия 0:00  ·  собираю данные…")
pTools:Buttons({
	{ text = "Пустой сервер", callback = function() hopServer("small") end },
	{ text = "Случайный сервер", callback = function() hopServer("random") end },
})
pTools:Buttons({
	{ text = "Сбросить статистику", callback = function() Stat.t0 = os.clock(); Stat.secs = 0; Stat.sum = 0; Stat.min = math.huge; Stat.max = 0 end },
})

pTools:Section("Сессия")
pTools:Buttons({
	{ text = "Перезайти", callback = function()
		pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end)
	end },
	{ text = "Копировать JobId", callback = function()
		if setclipboard then pcall(setclipboard, tostring(game.JobId)); Notify("Скопировано", "JobId сервера", 2)
		else Notify("Недоступно", "Нет setclipboard", 3) end
	end },
	{ text = "Сбросить всё", callback = function()
		if Items.adaptive then Items.adaptive.set(false) end
		applyPreset("Выкл")
		Items.preset.set("Выкл", true)
		Items.hide_far.set(false); Items.afk.set(false); Items.fpscap_on.set(false); Items.bg_save.set(false)
		Items.stretch_mode.set("Выкл"); Items.fov_on.set(false)
		Items.sky.set(false); Items.clock_on.set(false); Items.vol_on.set(false); Items.fullbright.set(false); Items.zoom_on.set(false); Items.aa_on.set(false); Items.skin_on.set(false)
		Items.hard_gui.set(false); Items.hard_names.set(false); Items.hard_fid.set(false); Items.hard_phys.set(false)
		Notify("Сброс", "Все настройки возвращены", 3)
	end },
})

pTools:Section("Конфиг", true)
pTools:Buttons({
	{ text = "Сохранить для игры", accent = true, callback = function() saveConfig(GAME_FILE, "эта игра") end },
	{ text = "Сохранить везде", callback = function() saveConfig(CFG_FILE, "общий") end },
})
pTools:Buttons({
	{ text = "Загрузить", callback = function()
		if loadFile(GAME_FILE, false) then Notify("Конфиг", "Загружен конфиг игры", 3)
		elseif loadFile(CFG_FILE, false) then Notify("Конфиг", "Загружен общий конфиг", 3)
		else Notify("Конфиг", "Сохранённого конфига нет", 3) end
	end },
	{ text = "Копировать", callback = function()
		if setclipboard then
			pcall(setclipboard, HttpService:JSONEncode(collectConfig()))
			Notify("Конфиг", "Скопирован в буфер обмена", 3)
		else
			Notify("Конфиг", "Нет доступа к буферу обмена", 3)
		end
	end },
})
pTools:Input({ name = "Вставить конфиг", placeholder = "Вставь JSON и нажми Enter", callback = function(text)
	local ok, data = pcall(function() return HttpService:JSONDecode(text) end)
	if ok and applyConfigTable(data) then Notify("Конфиг", "Импортирован", 3) else Notify("Конфиг", "Не удалось прочитать", 3) end
end })
pTools:Toggle({ name = "Автозагрузка конфига", flag = "autoload", desc = "Применять при запуске (для игры, иначе общий)" })

-- ===== МЕНЮ =====
pMenu:Section("Внешний вид")
local accentNames = {}
for name in pairs(ACCENTS) do accentNames[#accentNames + 1] = name end
table.sort(accentNames)
pMenu:Segment({ name = "Акцентный цвет", flag = "accent", default = "Белый", options = accentNames, callback = function(v)
	local c = ACCENTS[v]
	if c then Theme.a, Theme.b = c[1], c[2]; repaint(); dockRefresh() end
end })
pMenu:Slider({ name = "Прозрачность окна", flag = "glass", min = 0, max = 0.5, default = 0.03, step = 0.01, callback = updateGlass })
pMenu:Slider({ name = "Размер меню", flag = "ui_scale", min = 0.6, max = 1.3, default = Flags.ui_scale, step = 0.05, commit = true, callback = function(v)
	if isOpen then winScale.Scale = v end
	local s = winSize()
	Window.Size = UDim2.fromOffset(s.X, s.Y)
	task.defer(function() if Window.Parent then clampToScreen(Window) end end)
end })
pMenu:Toggle({ name = "Размытие мира под меню", flag = "menu_blur", default = false, desc = "Размывает игру за окном", callback = function(on)
	if isOpen then blurTo(on and Flags.blur_size or 0) end
end })
pMenu:Slider({ name = "Сила размытия", flag = "blur_size", min = 4, max = 30, default = 14, step = 1, callback = function(v)
	if isOpen and Flags.menu_blur then blur.Size = v end
end })

pMenu:Section("Поведение")
pMenu:Toggle({ name = "Анимация меню", flag = "menu_anim", default = true, desc = "Плавное открытие и закрытие" })
pMenu:Toggle({ name = "Заставка при запуске", flag = "splash_on", default = true })
pMenu:Toggle({ name = "Открывать меню при запуске", flag = "open_start", default = true })
pMenu:Toggle({ name = "Уведомления", flag = "notify", default = true })
pMenu:Slider({ name = "Время уведомлений", flag = "notify_time", min = 0.5, max = 2, default = 1, step = 0.1, suffix = "x" })
pMenu:Slider({ name = "Прозрачность монитора", flag = "hud_alpha", min = 0, max = 0.8, default = 0.08, step = 0.02, callback = function(v) hud.BackgroundTransparency = v end })
pMenu:Slider({ name = "Размер монитора", flag = "hud_scale", min = 0.7, max = 1.6, default = 1, step = 0.05, callback = function(v) hudScale.Scale = v end })
pMenu:Buttons({
	{ text = "Сбросить позиции", callback = function()
		hud.Position = UDim2.fromOffset(14, 14)
		dock.Position = UDim2.new(0.5, 0, 1, -14)
		floatBtn.Position = UDim2.new(1, -66, 0.35, 0)
		Window.Position = UDim2.fromScale(0.5, 0.5)
		Notify("Позиции", "Окна возвращены на место", 2)
	end },
	{ text = "Сбросить вид меню", callback = function()
		Items.accent.set("Белый"); Items.glass.set(0.03); Items.ui_scale.set(IS_MOBILE and 0.72 or 0.78)
		Items.menu_blur.set(false); Items.hud_alpha.set(0.08); Items.hud_scale.set(1)
	end },
})

if not IS_MOBILE then
	pMenu:Section("Горячие клавиши", true)
	local lastPreset, lastStretch = "Средний", "Растяг"
	pMenu:Keybind({ name = "Открыть меню", flag = "menu_key", default = "RightShift", required = true, callback = function() setOpen(not isOpen) end })
	pMenu:Keybind({ name = "Буст вкл/выкл", flag = "boost_key", callback = function()
		if Flags.preset ~= "Выкл" then lastPreset = Flags.preset; Items.preset.set("Выкл") else Items.preset.set(lastPreset) end
	end })
	pMenu:Keybind({ name = "Растяг вкл/выкл", flag = "stretch_key", callback = function()
		if Flags.stretch_mode == "Выкл" then Items.stretch_mode.set(lastStretch) else lastStretch = Flags.stretch_mode; Items.stretch_mode.set("Выкл") end
	end })
	pMenu:Keybind({ name = "FPS-монитор", flag = "hud_key", callback = function() Items.hud_on.set(not Flags.hud_on) end })
	pMenu:Keybind({ name = "Режим AFK", flag = "afk_key", callback = function() Items.afk.set(not Flags.afk); dockRefresh() end })
	pMenu:Keybind({ name = "Анти-аим", flag = "aa_key", callback = function() Items.aa_on.set(not Flags.aa_on) end })
	pMenu:Keybind({ name = "Очистить память", flag = "clean_key", callback = function() pcall(collectgarbage, "collect"); Notify("Память", "Очищено", 2) end })
end

pMenu:Section("О скрипте")
pMenu:Note(BRAND .. " v" .. VERSION .. ". Прирост FPS зависит от игры и устройства: на тяжёлых картах с эффектами он заметный, на лёгких играх почти нет. Используй «Замер FPS» и «Анализ карты», чтобы увидеть реальный результат.")
pMenu:Buttons({ { text = "Выгрузить " .. BRAND, accent = true, callback = function() if genv.ThiodesmaBoost then genv.ThiodesmaBoost.Unload() end end } })

-- быстрая панель: кнопки
dockButton(1, "boost", "БУСТ", function() Items.preset.set(cycle(LEVELS, Flags.preset)); dockRefresh() end)
dockButton(2, "screen", "ЭКРАН", function() Items.stretch_mode.set(cycle({ "Выкл", "Растяг", "Стяг" }, Flags.stretch_mode)); dockRefresh() end)
dockButton(3, "afk", "AFK", function() Items.afk.set(not Flags.afk); dockRefresh() end)
dockButton(4, "fps", "FPS", function() Items.hud_on.set(not Flags.hud_on); dockRefresh() end)
dockButton(5, "menu", "МЕНЮ", function() setOpen(not isOpen); task.defer(dockRefresh) end)

---------------------------------------------------------------------
-- СОБЫТИЯ, ЗАПУСК, ВЫГРУЗКА
---------------------------------------------------------------------
conn(UIS.InputBegan, function(i, gp)
	if gp or capturing or i.UserInputType ~= Enum.UserInputType.Keyboard then return end
	local name = i.KeyCode.Name
	for _, kb in ipairs(Keybinds) do
		if Flags[kb.flag] == name then task.spawn(kb.callback) end
	end
end)

conn(LP.Idled, function()
	if Flags.anti_afk then
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end
end)

conn(UIS.WindowFocusReleased, function() focused = false; if Flags.bg_save then Boost.fpsCap() end end)
conn(UIS.WindowFocused, function() focused = true; if Flags.bg_save then Boost.fpsCap() end end)

local function onViewport()
	local s = winSize()
	Window.Size = UDim2.fromOffset(s.X, s.Y)
	task.defer(function() if Window.Parent then clampToScreen(Window) end end)
end
local function hookCamera()
	local cam = Workspace.CurrentCamera
	if cam then conn(cam:GetPropertyChangedSignal("ViewportSize"), onViewport) end
end
hookCamera()
conn(Workspace:GetPropertyChangedSignal("CurrentCamera"), function() hookCamera(); onViewport() end)

local function Unload()
	if not ALIVE then return end
	ALIVE = false
	pcall(function() RunService:UnbindFromRenderStep(STRETCH_BIND) end)
	for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
	for _, g in ipairs(GROUPS) do
		local rec = Saved[g]
		if rec then
			for inst, props in pairs(rec) do
				for p, v in pairs(props) do
					if p == "__parent" then pcall(function() if v and v.Parent then inst.Parent = v end end)
					else pcall(function() inst[p] = v end) end
				end
			end
		end
	end
	clearHidden()
	Boost.shadows(false); Boost.water(false); Boost.mesh(false); Boost.compat(false); Boost.quality(0)
	Boost.physics(false); Flags.aa_on = false; restoreAA(); Flags.skin_on = false; restoreSkin(); Boost.fullbright(false); Flags.zoom_on = false; Boost.zoom(); Boost.sky(false); Flags.vol_on = false; Boost.volume(); Flags.clock_on = false; Boost.clock(false)
	if Orig.FogEnd then Boost.fog(false) end
	pcall(function() RunService:Set3dRenderingEnabled(true) end)
	Flags.afk, Flags.fpscap_on, Flags.bg_save = false, false, false
	if origCap then Boost.fpsCap() end
	pcall(function() blur:Destroy() end)
	pcall(function() gui:Destroy() end)
	genv.ThiodesmaBoost = nil
end
genv.ThiodesmaBoost = { Unload = Unload, Flags = Flags, Version = VERSION }

-- заставка
local function splash()
	local c = new("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(240, 160),
		BackgroundTransparency = 1, GroupTransparency = 1,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, c)
	local g = new("Frame", { Size = UDim2.fromScale(1, 1) }, c)
	applyGlass(g, 0, 12)
	Logo(c, 64, UDim2.new(0.5, -32, 0, 20), false, true)
	label(c, BRAND, UDim2.fromOffset(0, 94), UDim2.new(1, 0, 0, 22), { Font = FONT_B, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center })
	local bar = new("Frame", {
		Position = UDim2.new(0.5, -60, 0, 130), Size = UDim2.fromOffset(120, 4), BackgroundColor3 = TRACK, BackgroundTransparency = 0, BorderSizePixel = 0,
	}, c)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bar)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	new("UIGradient", { Color = accentSeq() }, fill)
	tw(c, 0.25, { GroupTransparency = 0 })
	tw(fill, 1.1, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Sine)
	task.wait(1.3)
	tw(c, 0.25, { GroupTransparency = 1 })
	task.wait(0.27)
	c:Destroy()
end

selectTab("Буст")
hud.Visible = Flags.hud_on
floatBtn.Visible = Flags.float_btn
dock.Visible = Flags.dock_on
benchInfo.Text = benchText()
if not (loadFile(GAME_FILE, true) or loadFile(CFG_FILE, true)) then repaint() end
hud.Visible, floatBtn.Visible, dock.Visible = Flags.hud_on, Flags.float_btn, Flags.dock_on
dockRefresh()

task.spawn(function()
	if Flags.splash_on ~= false then splash() end
	if not ALIVE then return end
	if Flags.open_start ~= false then setOpen(true) end
	dockRefresh()
	Notify(BRAND, "Привет, " .. LP.DisplayName .. "! " .. (IS_MOBILE and "Кнопка с логотипом открывает меню" or ("Меню: " .. tostring(Flags.menu_key or "RightShift") .. " открывает меню")), 4)
end)
