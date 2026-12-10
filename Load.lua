-- Compatible loader (no Luau "if" expressions) for weak executors.
local _sha = "7a1e26e"
local env = _G
if type(getgenv) == "function" then
    env = getgenv()
end
env.SH3DOW_LOADER_SHA = _sha
env.SH3DOW_FORCE_RELOAD = true
local url = "https://raw.githubusercontent.com/NotYazan/5LLL/" .. _sha .. "/Main.lua?_=" .. tostring(os.time())
local okGet, body = pcall(game.HttpGet, game, url)
if not okGet or type(body) ~= "string" or body == "" then
    return warn("[SH3DOW] HttpGet failed: " .. url)
end
local chunk, err = loadstring(body, "@SH3DOW/Main.lua")
if type(chunk) ~= "function" then
    return warn("[SH3DOW] compile Main: " .. tostring(err))
end
local okRun, runErr = pcall(chunk)
if not okRun then
    warn("[SH3DOW] Main runtime: " .. tostring(runErr))
end