--[[
    SHOPTTT Lag Fixer v2.0  —  Blox Fruits (executor)
    ------------------------------------------------------------------
    Giao diện kiểu cửa sổ PC: nền đen + viền neon công nghệ
      - Nút  —  : thu nhỏ (chỉ còn thanh tiêu đề)
      - Nút  □  : phóng to / thu lại kích thước
      - Nút  ✕  : đóng menu (mở lại bằng RightShift hoặc nút Z nổi)
      - Kéo thanh tiêu đề để di chuyển menu

    Ba mục chính (đã làm đầy đủ):
      1) Xoá Texture  : Texture + Decal + SurfaceAppearance (có thể hoàn tác)
      2) Tắt hiệu ứng : ParticleEmitter, Beam, Trail, Smoke, Fire, Sparkles,
                        Highlight, Lightning, SelectionBox,
                        Blur/Bloom/SunRays/ColorCorrection/DepthOfField,
                        Atmosphere, Clouds, Terrain (cỏ), Sky (bầu trời)
      3) Ẩn người chơi khác : ẩn toàn bộ bộ phận nhân vật + Highlight +
                        bảng tên (BillboardGui), tự ẩn cả phần xuất hiện sau

    Các mục khác: Tắt đèn, Tắt bóng đổ, Hạ đồ hoạ tối đa, Tăng FPS,
                  Tắt âm thanh, Màn hình đen, Tự động tối ưu (Auto).
    Cấu hình tự lưu ra Shopttt_LagFixer_config.json và tự nạp lại lần sau.
    Phím RightShift: ẩn / hiện menu.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer

local CONFIG_FILE = "Shopttt_LagFixer_config.json"

local DEFAULTS = {
    Auto = true,
    BlackScreen = false,
    Texture = true,
    Effects = true,
    Lights = true,
    Shadows = true,
    HidePlayers = true,
    LowGraphics = true,
    FPS = true,
    Sound = false,
}

local cfg = {}
for k, v in pairs(DEFAULTS) do
    cfg[k] = v
end

-- =====================
-- Đọc / Ghi config
-- =====================

local function loadConfig()
    if type(readfile) ~= "function" then
        return false
    end
    local ok, data = pcall(readfile, CONFIG_FILE)
    if not ok or type(data) ~= "string" or #data == 0 then
        return false
    end
    for k, v in string.gmatch(data, '"([%w_]+)"%s*:%s*(%a+)') do
        if DEFAULTS[k] ~= nil then
            if v == "true" then
                cfg[k] = true
            elseif v == "false" then
                cfg[k] = false
            end
        end
    end
    return true
end

local function encodeConfig()
    local parts = {}
    for k, v in pairs(cfg) do
        table.insert(parts, string.format('"%s":%s', k, tostring(v)))
    end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
end

local function saveConfig()
    if type(writefile) ~= "function" then
        return false
    end
    local ok = pcall(writefile, CONFIG_FILE, encodeConfig())
    return ok
end

local function saveStatusText()
    if type(writefile) == "function" then
        return "Đã lưu cấu hình"
    end
    return "Executor không hỗ trợ lưu config"
end

loadConfig()

-- ============================================================
-- 1) XOÁ TEXTURE / DECAL / SURFACEAPPEARANCE
-- ============================================================

local texOriginals = setmetatable({}, {__mode = "k"})   -- inst -> Transparency gốc
local surfaceHidden = setmetatable({}, {__mode = "k"})  -- SurfaceAppearance -> parent gốc

local function stripTextureInstance(d)
    local cls = d.ClassName

    if cls == "Texture" or cls == "Decal" then
        if texOriginals[d] == nil then
            local ok, t = pcall(function()
                return d.Transparency
            end)
            if not ok or type(t) ~= "number" then
                return
            end
            texOriginals[d] = t
        end
        pcall(function()
            if d.Transparency ~= 1 then
                d.Transparency = 1
            end
        end)

    elseif cls == "SurfaceAppearance" then
        if surfaceHidden[d] == nil then
            local parent = d.Parent
            if parent then
                surfaceHidden[d] = parent
                pcall(function()
                    d.Parent = nil
                end)
            end
        end
    end
end

local function restoreTextures()
    for inst, t in pairs(texOriginals) do
        pcall(function()
            if inst.Parent ~= nil then
                inst.Transparency = t
            end
        end)
    end
    texOriginals = setmetatable({}, {__mode = "k"})

    for inst, parent in pairs(surfaceHidden) do
        pcall(function()
            if parent and parent.Parent ~= nil then
                inst.Parent = parent
            end
        end)
    end
    surfaceHidden = setmetatable({}, {__mode = "k"})
end

-- ============================================================
-- 2) TẮT HIỆU ỨNG (particle, beam, trail, hậu kỳ, mây, trời, cỏ...)
-- ============================================================

local FX_CLASSES = {
    ParticleEmitter = true,
    Beam = true,
    Trail = true,
    Smoke = true,
    Fire = true,
    Sparkles = true,
    Highlight = true,
    Lightning = true,
    SelectionBox = true,
    BoxHandleAdornment = true,
    BlurEffect = true,
    BloomEffect = true,
    SunRaysEffect = true,
    ColorCorrectionEffect = true,
    DepthOfFieldEffect = true,
}

local SKY_PROPS = {
    "StarCount",
    "SunAngularSize",
    "MoonAngularSize",
    "SkyboxBk",
    "SkyboxDn",
    "SkyboxFt",
    "SkyboxLf",
    "SkyboxRt",
    "SkyboxUp",
}

local fxOriginals = setmetatable({}, {__mode = "k"})  -- inst -> { {prop, value}, ... }

local function fxInstance(d)
    local cls = d.ClassName

    if FX_CLASSES[cls] then
        if fxOriginals[d] == nil then
            local ok, cur = pcall(function()
                return d.Enabled
            end)
            if ok and cur == true then
                fxOriginals[d] = { { "Enabled", true } }
                pcall(function()
                    d.Enabled = false
                end)
            end
        end

    elseif cls == "Atmosphere" then
        if fxOriginals[d] == nil then
            local ok, cur = pcall(function()
                return d.Density
            end)
            if ok and type(cur) == "number" and cur > 0 then
                fxOriginals[d] = { { "Density", cur } }
                pcall(function()
                    d.Density = 0
                end)
            end
        end

    elseif cls == "Clouds" then
        if fxOriginals[d] == nil then
            local ok, cur = pcall(function()
                return d.Cover
            end)
            if ok and type(cur) == "number" and cur > 0 then
                fxOriginals[d] = { { "Cover", cur } }
                pcall(function()
                    d.Cover = 0
                end)
            end
        end

    elseif cls == "Terrain" then
        if fxOriginals[d] == nil then
            local ok, cur = pcall(function()
                return d.Decoration
            end)
            if ok and cur == true then
                fxOriginals[d] = { { "Decoration", true } }
                pcall(function()
                    d.Decoration = false
                end)
            end
        end

    elseif cls == "Sky" then
        if fxOriginals[d] == nil then
            local saved = {}
            for _, prop in ipairs(SKY_PROPS) do
                local ok, v = pcall(function()
                    return d[prop]
                end)
                if ok then
                    table.insert(saved, { prop, v })
                end
            end
            if #saved > 0 then
                fxOriginals[d] = saved
                pcall(function()
                    d.StarCount = 0
                    d.SunAngularSize = 0
                    d.MoonAngularSize = 0
                    d.SkyboxBk = ""
                    d.SkyboxDn = ""
                    d.SkyboxFt = ""
                    d.SkyboxLf = ""
                    d.SkyboxRt = ""
                    d.SkyboxUp = ""
                end)
            end
        end
    end
end

local function restoreFx()
    for inst, saved in pairs(fxOriginals) do
        for _, kv in ipairs(saved) do
            pcall(function()
                if inst.Parent ~= nil then
                    inst[kv[1]] = kv[2]
                end
            end)
        end
    end
    fxOriginals = setmetatable({}, {__mode = "k"})
end

-- ============================================================
-- TẮT ĐÈN
-- ============================================================

local LIGHT_CLASSES = {
    PointLight = true,
    SpotLight = true,
    SurfaceLight = true,
}

local lightOriginals = setmetatable({}, {__mode = "k"})  -- inst -> true

local function lightInstance(d)
    if LIGHT_CLASSES[d.ClassName] and lightOriginals[d] == nil then
        local ok, cur = pcall(function()
            return d.Enabled
        end)
        if ok and cur == true then
            lightOriginals[d] = true
            pcall(function()
                d.Enabled = false
            end)
        end
    end
end

local function restoreLights()
    for inst in pairs(lightOriginals) do
        pcall(function()
            if inst.Parent ~= nil then
                inst.Enabled = true
            end
        end)
    end
    lightOriginals = setmetatable({}, {__mode = "k"})
end

-- ============================================================
-- TẮT BÓNG ĐỔ
-- ============================================================

local shadowOriginals = setmetatable({}, {__mode = "k"})  -- BasePart -> true
local savedGlobalShadows = nil

local function shadowInstance(d)
    if d:IsA("BasePart") and shadowOriginals[d] == nil then
        local ok, cur = pcall(function()
            return d.CastShadow
        end)
        if ok and cur == true then
            shadowOriginals[d] = true
            pcall(function()
                d.CastShadow = false
            end)
        end
    end
end

local function restoreShadows()
    if savedGlobalShadows ~= nil then
        pcall(function()
            Lighting.GlobalShadows = savedGlobalShadows
        end)
        savedGlobalShadows = nil
    end
    for inst in pairs(shadowOriginals) do
        pcall(function()
            if inst.Parent ~= nil then
                inst.CastShadow = true
            end
        end)
    end
    shadowOriginals = setmetatable({}, {__mode = "k"})
end

-- ============================================================
-- 3) ẨN NGƯỜI CHƠI KHÁC  (đầy đủ: bộ phận + Highlight + bảng tên)
-- ============================================================

local hideSaved = setmetatable({}, {__mode = "k"})  -- inst -> {prop, value}
local hideConns = setmetatable({}, {__mode = "k"})  -- char -> connection

local function hideOne(d)
    if d:IsA("BasePart") then
        if hideSaved[d] == nil then
            local ok, cur = pcall(function()
                return d.LocalTransparencyModifier
            end)
            if ok and type(cur) == "number" then
                hideSaved[d] = { "LocalTransparencyModifier", cur }
                pcall(function()
                    d.LocalTransparencyModifier = 1
                end)
            end
        else
            pcall(function()
                if d.LocalTransparencyModifier ~= 1 then
                    d.LocalTransparencyModifier = 1
                end
            end)
        end

    elseif d.ClassName == "Highlight" or d.ClassName == "BillboardGui" then
        if hideSaved[d] == nil then
            local ok, cur = pcall(function()
                return d.Enabled
            end)
            if ok and cur == true then
                hideSaved[d] = { "Enabled", true }
                pcall(function()
                    d.Enabled = false
                end)
            end
        end
    end
end

local function hideCharacter(char)
    if not char then
        return
    end
    for _, d in ipairs(char:GetDescendants()) do
        hideOne(d)
    end
    if hideConns[char] == nil then
        local ok, conn = pcall(function()
            return char.DescendantAdded:Connect(function(d)
                if cfg.HidePlayers then
                    task.defer(hideOne, d)
                end
            end)
        end)
        if ok and conn then
            hideConns[char] = conn
        end
    end
end

local function restoreHiddenPlayers()
    for inst, saved in pairs(hideSaved) do
        pcall(function()
            if inst.Parent ~= nil then
                inst[saved[1]] = saved[2]
            end
        end)
    end
    hideSaved = setmetatable({}, {__mode = "k"})

    for _, conn in pairs(hideConns) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    hideConns = setmetatable({}, {__mode = "k"})
end

-- ============================================================
-- ÂM THANH
-- ============================================================

local soundOriginals = setmetatable({}, {__mode = "k"})  -- Sound/SoundGroup -> Volume

local function soundInstance(d)
    local cls = d.ClassName
    if (cls == "Sound" or cls == "SoundGroup") and soundOriginals[d] == nil then
        local ok, cur = pcall(function()
            return d.Volume
        end)
        if ok and type(cur) == "number" and cur > 0 then
            soundOriginals[d] = cur
            pcall(function()
                d.Volume = 0
            end)
        end
    end
end

local function restoreSounds()
    for inst, vol in pairs(soundOriginals) do
        pcall(function()
            if inst.Parent ~= nil then
                inst.Volume = vol
            end
        end)
    end
    soundOriginals = setmetatable({}, {__mode = "k"})
end

-- ============================================================
-- settings(): hạ đồ hoạ + mở FPS cap
-- ============================================================

local function withSettings(callback)
    if type(settings) ~= "function" then
        return false
    end
    local ok = pcall(function()
        callback(settings())
    end)
    return ok
end

local savedQuality = nil
local lowGfxApplied = false

local function setLowGraphics(on)
    if on then
        lowGfxApplied = true
        withSettings(function(s)
            if savedQuality == nil then
                local ok, q = pcall(function()
                    return s.Rendering.QualityLevel
                end)
                if ok then
                    savedQuality = q
                end
            end
            s.Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
    elseif lowGfxApplied then
        lowGfxApplied = false
        local q = savedQuality
        savedQuality = nil
        withSettings(function(s)
            s.Rendering.QualityLevel = q or Enum.QualityLevel.Automatic
        end)
    end
end

local savedFpsCap = nil
local fpsApplied = false

local function setFps(on)
    if on then
        fpsApplied = true
        withSettings(function(s)
            if savedFpsCap == nil then
                local ok, cap = pcall(function()
                    return s.Rendering.FrameRateCap
                end)
                if ok and type(cap) == "number" then
                    savedFpsCap = cap
                end
            end
            s.Rendering.FrameRateCap = 240
        end)
    elseif fpsApplied then
        fpsApplied = false
        local cap = savedFpsCap
        savedFpsCap = nil
        withSettings(function(s)
            s.Rendering.FrameRateCap = cap or 60
        end)
    end
end

-- ============================================================
-- MÀN HÌNH ĐEN
-- ============================================================

local function parentGui(gui)
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then
            local ok2 = pcall(function()
                gui.Parent = hui
            end)
            if ok2 then
                return
            end
        end
    end
    local ok3 = pcall(function()
        gui.Parent = game:GetService("CoreGui")
    end)
    if ok3 then
        return
    end
    gui.Parent = player:WaitForChild("PlayerGui")
end

local blackGui = nil

local function setBlackScreen(on)
    if on then
        if not blackGui then
            local gui = Instance.new("ScreenGui")
            gui.Name = "ShoptttBlackScreen"
            gui.ResetOnSpawn = false
            gui.IgnoreGuiInset = true
            gui.DisplayOrder = 4
            gui.Enabled = false

            local frame = Instance.new("Frame")
            frame.Name = "Black"
            frame.Size = UDim2.new(1, 0, 1, 0)
            frame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
            frame.BorderSizePixel = 0
            frame.Active = false
            frame.Parent = gui

            parentGui(gui)
            blackGui = gui
        end
        blackGui.Enabled = true
    elseif blackGui then
        blackGui.Enabled = false
    end
end

-- ============================================================
-- Các hàm áp dụng theo từng mục
-- ============================================================

local applyFns = {}

applyFns.LowGraphics = function(on)
    setLowGraphics(on)
end

applyFns.FPS = function(on)
    setFps(on)
end

applyFns.BlackScreen = function(on)
    setBlackScreen(on)
end

applyFns.Texture = function(on)
    if on then
        for _, d in ipairs(Workspace:GetDescendants()) do
            stripTextureInstance(d)
        end
        for _, d in ipairs(Lighting:GetDescendants()) do
            stripTextureInstance(d)
        end
    else
        restoreTextures()
    end
end

applyFns.Effects = function(on)
    if on then
        for _, d in ipairs(Workspace:GetDescendants()) do
            fxInstance(d)
        end
        for _, d in ipairs(Lighting:GetDescendants()) do
            fxInstance(d)
        end
    else
        restoreFx()
    end
end

applyFns.Lights = function(on)
    if on then
        for _, d in ipairs(Workspace:GetDescendants()) do
            lightInstance(d)
        end
        for _, d in ipairs(Lighting:GetDescendants()) do
            lightInstance(d)
        end
    else
        restoreLights()
    end
end

applyFns.Shadows = function(on)
    if on then
        if savedGlobalShadows == nil then
            savedGlobalShadows = Lighting.GlobalShadows
        end
        Lighting.GlobalShadows = false
        for _, d in ipairs(Workspace:GetDescendants()) do
            shadowInstance(d)
        end
    else
        restoreShadows()
    end
end

applyFns.HidePlayers = function(on)
    if on then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                hideCharacter(plr.Character)
            end
        end
    else
        restoreHiddenPlayers()
    end
end

applyFns.Sound = function(on)
    if on then
        for _, d in ipairs(Workspace:GetDescendants()) do
            soundInstance(d)
        end
        for _, d in ipairs(SoundService:GetDescendants()) do
            soundInstance(d)
        end
    else
        restoreSounds()
    end
end

local OPTION_ORDER = {
    "LowGraphics",
    "FPS",
    "Texture",
    "Effects",
    "Lights",
    "Shadows",
    "HidePlayers",
    "Sound",
    "BlackScreen",
}

local function applyAllFromConfig()
    for _, key in ipairs(OPTION_ORDER) do
        local fn = applyFns[key]
        if fn then
            pcall(fn, cfg[key] == true)
        end
    end
end

-- ============================================================
-- Tự động áp dụng cho đồ mới xuất hiện
-- ============================================================

local function onNewInstance(d)
    if cfg.Texture then
        stripTextureInstance(d)
    end
    if cfg.Effects then
        fxInstance(d)
    end
    if cfg.Lights then
        lightInstance(d)
    end
    if cfg.Shadows then
        shadowInstance(d)
    end
    if cfg.Sound then
        soundInstance(d)
    end
end

Workspac
