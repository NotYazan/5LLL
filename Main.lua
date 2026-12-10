--[[
  OasisUI من GitHub (Solara v3 أو أي executor فيه HttpGet + loadstring).

  المكتبة من مستودعك على GitHub (فرع main).
]]

local OASIS_URL = "https://raw.githubusercontent.com/NotYazan/5LLL/main/OasisUI.lua"

local body = game:HttpGet(OASIS_URL)
if not body or body == "" then
    error("[Main] فشل تحميل OasisUI من GitHub. تحقق من الإنترنت أو الرابط.")
end

local OasisUI = loadstring(body, "@OasisUI-GitHub")()
if type(OasisUI) ~= "table" or type(OasisUI.CreateWindow) ~= "function" then
    error("[Main] OasisUI لم يُحمّل بشكل صحيح.")
end

local Window = OasisUI:CreateWindow({
    Title = "سكربتي",
    Subtitle = "5LLL · v" .. tostring(OasisUI.Version),
    Icon = "sparkles",
    Folder = "MyScript",
    Theme = "Sapphire",
    ToggleKey = Enum.KeyCode.RightShift,
})

local Tab = Window:Tab({ Title = "رئيسي", Icon = "house" })
local Section = Tab:Section({ Title = "خيارات", Side = "Left" })

Section:Toggle({
    Title = "مثال",
    Default = false,
    Callback = function(on)
        print("[OasisUI] Toggle:", on)
    end,
})

OasisUI:Notify({
    Title = "تم",
    Content = "OasisUI من NotYazan/5LLL",
    Type = "Success",
    Duration = 3,
})

return OasisUI