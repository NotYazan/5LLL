-- SH3DOW loader: local file first (Solara workspace), then CDN by commit (no cache).
local SHA = "092323cc6190a62cbdc1a10081c0972dae334e9d"
local PATHS = {
    "SH3DOW/Main.lua",
    "workspace/SH3DOW/Main.lua",
}
local URL = "https://cdn.jsdelivr.net/gh/NotYazan/5LLL@" .. SHA .. "/Main.lua"

local src
if readfile and isfile then
    for _, path in ipairs(PATHS) do
        if isfile(path) then
            local ok, body = pcall(readfile, path)
            if ok and type(body) == "string" and body:find("MAIN_VERSION", 1, true) then
                src = body
                break
            end
        end
    end
end
if not src then
    src = game:HttpGet(URL)
end

loadstring(src, "@SH3DOW/Main.lua")()