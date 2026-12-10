-- Only supported entry. Do not HttpGet Main.lua directly.
local REPO = "NotYazan/5LLL"
local PIN = "2bf2d3b" -- git commit for Main + modules; tools/Set-Pin.ps1 after each release

--<RELEASE_MANIFEST> sync from Release.lua via tools/Set-Pin.ps1
local Release = {

    Repo = "NotYazan/5LLL",
    MainVersion = 65,
    MinFruitsVersion = 43,
}
--</RELEASE_MANIFEST>

local env = _G
if type(getgenv) == "function" then
    env = getgenv()
end

local store = env.SH3DOW or {}
env.SH3DOW = store

if type(Release) ~= "table" or type(Release.MainVersion) ~= "number" then
    return warn("[SH3DOW] Load.lua Release manifest broken — fix Release.lua and run Set-Pin.ps1")
end

if type(Release.Repo) == "string" and Release.Repo ~= "" then
    REPO = Release.Repo
end

local mainVer = Release.MainVersion
local buildId = tostring(mainVer) .. ":" .. PIN

local function canonUrl(commit, relativePath)
    return "https://raw.githubusercontent.com/" .. REPO .. "/" .. commit .. "/" .. relativePath
end

local function rawUrl(commit, relativePath)
    return canonUrl(commit, relativePath) .. "?_=" .. tostring(os.time())
end

local function isBadHttpBody(body)
    if type(body) ~= "string" or body == "" then
        return true
    end
    local head = body:sub(1, 80)
    if head:sub(1, 4) == "404:" or head:sub(1, 5) == "HTTP/" then
        return true
    end
    if head:sub(1, 1) == "<" then
        return true
    end
    return false
end

local function httpGet(url)
    local ok, body = pcall(game.HttpGet, game, url)
    if not ok or isBadHttpBody(body) then
        return nil, body
    end
    return body, nil
end

env.SH3DOW_LOADER_SHA = PIN
env.SH3DOW_BOOT_TOKEN = (env.SH3DOW_BOOT_TOKEN or 0) + 1
store.Release = Release
store.LoaderCommit = PIN
store.SessionMainVersion = math.max(tonumber(store.SessionMainVersion) or 0, mainVer)

local loaderCanon = canonUrl(PIN, "Load.lua")
local mainCanon = canonUrl(PIN, "Main.lua")
store.BootLoaderUrl = loaderCanon
store.BootMainUrl = mainCanon
store.BootRunLine = 'loadstring(game:HttpGet("' .. loaderCanon .. '?_=" .. os.time()))()'

print(string.rep("-", 48))
print("[SH3DOW] Boot | pin " .. PIN .. " | Main v" .. mainVer .. " | Fruits>=" .. tostring(Release.MinFruitsVersion or "?"))
print("[SH3DOW] Load URL:")
print(loaderCanon)
print("[SH3DOW] Main URL (pin):")
print(mainCanon)
print("[SH3DOW] Copy to re-run:")
print(store.BootRunLine)
print(string.rep("-", 48))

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
    warn("[SH3DOW] Reloading (v" .. mainVer .. ") - closing previous session...")
    pcall(store.ShutdownAll)
    task.wait(0.15)
elseif store._BootInProgress == true and not store.CommandsBooted then
    store._BootInProgress = false
end

if type(store.BuildId) == "string" and store.BuildId ~= "" and store.BuildId ~= buildId then
    env.SH3DOW_FORCE_RELOAD = true
end

store._BootInProgress = true

local mainUrl = rawUrl(PIN, "Main.lua")
local mainBody, mainErr = httpGet(mainUrl)
if not mainBody then
    store._BootInProgress = false
    return warn(
        "[SH3DOW] Main missing at pin "
            .. PIN
            .. " (got "
            .. tostring(mainErr)
            .. "). Use full Load.lua URL from README, not Main.lua shortcut."
    )
end

local chunk, err = loadstring(mainBody, "@SH3DOW/Main.lua")
if type(chunk) ~= "function" then
    store._BootInProgress = false
    return warn("[SH3DOW] compile Main: " .. tostring(err))
end

local okRun, runErr = pcall(chunk)
if not okRun then
    store._BootInProgress = false
    warn("[SH3DOW] Main runtime: " .. tostring(runErr))
end