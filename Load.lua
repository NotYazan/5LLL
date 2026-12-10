-- One loader per session. Re-run = full shutdown + fresh load (see Store.ShutdownAll in Main).
-- _sha MUST be the git commit that contains this file + Main.lua (same pin for hop queue).
local _sha = "68ac950"
local _mainVer = 63
local _buildId = _mainVer .. ":" .. _sha
local env = _G
if type(getgenv) == "function" then
    env = getgenv()
end
local store = env.SH3DOW or {}
env.SH3DOW = store
env.SH3DOW_LOADER_SHA = _sha
env.SH3DOW_BOOT_TOKEN = (env.SH3DOW_BOOT_TOKEN or 0) + 1
store.LoaderCommit = _sha
local prevFloor = tonumber(store.SessionMainVersion) or 0
if _mainVer > prevFloor then
    store.SessionMainVersion = _mainVer
end

warn("[SH3DOW] Load pin " .. _sha .. " (Main v" .. _mainVer .. ") — only this URL, no Main.lua shortcut")

local function waitForBoot(maxSec)
    local deadline = os.clock() + maxSec
    while store._BootInProgress == true and os.clock() < deadline do
        task.wait(0.05)
    end
end

if store._BootInProgress == true then
    waitForBoot(10)
end

if
    type(store.ShutdownAll) == "function"
    and (store.CommandsBooted == true or type(store.Library) == "table")
then
    warn("[SH3DOW] Reloading (v" .. _mainVer .. ") - closing previous session...")
    pcall(store.ShutdownAll)
    task.wait(0.15)
elseif store._BootInProgress == true and not store.CommandsBooted then
    store._BootInProgress = false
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