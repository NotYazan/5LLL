# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load

Executors often cache `HttpGet` **without** the `?query` — `Main` may be new while `Commands/Fruits` stays old. **Pin the git commit** in the path (update `RELEASE_SHA` in `Main.lua` each release).

```lua
local _sha = "58f9fe0"
getgenv().SH3DOW_LOADER_SHA = _sha
loadstring(game:HttpGet("https://raw.githubusercontent.com/NotYazan/5LLL/" .. _sha .. "/Main.lua?_=" .. os.time()))()
```

After each push, replace `58f9fe0` with the release commit (`EMBEDDED_RELEASE_SHA` / `Load.lua`). Same as `Load.lua`.

**Menu key:** `Insert` · Console: `[SH3DOW] Main.lua v…` · `Fruits command v…`

Use **`Load.lua` from the repo** (not a shortened save): it sets `SH3DOW_LOADER_SHA`, `SH3DOW_FORCE_RELOAD`, and prints errors if `HttpGet` or `Main` fails. A ~177-char script without the commit pin often loads **cached** files and looks like “no load”. Roblox messages (`Invalid entry`, `Cloud instance`, `Infinite yield… PlayerGui Main`) are from the game, not 5LLL.

## Architecture

| File | Role |
|------|------|
| `Main.lua` | OasisUI shell only |
| `Commands/init.lua` | Loads commands from `Commands/defs.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

See `Commands/defs.lua` to enable command folders.