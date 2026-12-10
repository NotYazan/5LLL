local _sha = "a566ea2"
local env = if type(getgenv) == "function" then getgenv() else _G
env.SH3DOW_LOADER_SHA = _sha
env.SH3DOW_FORCE_RELOAD = true
local url = "https://raw.githubusercontent.com/NotYazan/5LLL/" .. _sha .. "/Main.lua?_=" .. os.time()
local body = game:HttpGet(url)
if type(body) ~= "string" or body == "" then
    return warn("[SH3DOW] HttpGet failed or empty for " .. url)
end
local chunk, err = loadstring(body, "@SH3DOW/Main.lua")
if not chunk then
    return warn("[SH3DOW] compile Main: " .. tostring(err))
end
local ok, runErr = pcall(chunk)
if not ok then
    warn("[SH3DOW] Main runtime: " .. tostring(runErr))
end