-- One loader per session. Do not also run short saved scripts (they stack Main).
local _sha = "4955756"
local _mainVer = 58
local _buildId = _mainVer .. ":" .. _sha
local env = _G
if type(getgenv) == "function" then
    env = getgenv()
end
local store = env.SH3DOW or {}
env.SH3DOW = store
env.SH3DOW_LOADER_SHA = _sha

if store._BootInProgress == true then
    return warn("[SH3DOW] Main is already loading - wait")
end
if store.BuildId == _buildId and store.CommandsBooted == true and type(store.Library) == "table" then
    return warn("[SH3DOW] Already loaded v" .. _mainVer .. " - press Insert (rejoin to reload)")
end
if type(store.BuildId) == "string" and store.BuildId ~= "" and store.BuildId ~= _buildId then
    env.SH3DOW_FORCE_RELOAD = true
end

store._BootInProgress = true

local url = "https://raw.githubusercontent.com/NotYazan/5LLL/" .. _sha .. "/Main.lua?_=" .. tostring(os.time())
local okGet, body = pcall(game.HttpGet, game, url)
if not okGet or type(body) ~= "string" or body == "" then
    store._BootInProgress = false
    return warn("[SH3DOW] HttpGet failed: " .. url)
end
local chunk, err = loadstring(body, "@SH3DOW/Main.lua")
if type(chunk) ~= "function" then
    store._BootInProgress = false
    return warn("[SH3DOW] compile Main: " .. tostring(err))
end
local okRun, runErr = pcall(chunk)
if not okRun then
    store._BootInProgress = false
    warn("[SH3DOW] Main runtime: " .. tostring(runErr))
end