# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load

Executors often cache `HttpGet` **without** the `?query` — `Main` may be new while `Commands/Fruits` stays old. **Pin the git commit** in the path (update `RELEASE_SHA` in `Main.lua` each release).

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/NotYazan/5LLL/68ac950/Load.lua?_=" .. os.time()))()
```

Or copy the full `Load.lua` from the repo (do **not** use `local x = if ...` — some executors error with `Expected identifier, got '{'`).

Replace `PIN_SHA` with the commit in `Load.lua` `local _sha` (must match the URL path). Never use `Main.lua` in the executor — hop reloads **the same** `Load.lua` commit only.

**Menu key:** `Insert` · Console: `[SH3DOW] Main.lua v…` · `Fruits command v…`

Use **only one** loader (`Load.lua` from the repo). **Delete every ~110-char saved script** in your executor; running them with Load causes `Main bootstrap already running` and broken hops.

Use **`Load.lua` from the repo** (not a shortened save): it sets `SH3DOW_LOADER_SHA`, `SH3DOW_FORCE_RELOAD`, and prints errors if `HttpGet` or `Main` fails. A ~177-char script without the commit pin often loads **cached** files and looks like “no load”. Roblox messages (`Invalid entry`, `Cloud instance`, `Infinite yield… PlayerGui Main`) are from the game, not 5LLL.

## Architecture

| File | Role |
|------|------|
| `Main.lua` | OasisUI shell only |
| `Commands/init.lua` | Loads commands from `Commands/defs.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

See `Commands/defs.lua` to enable command folders.