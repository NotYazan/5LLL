# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load (one pattern — always latest)

Executors often cache `HttpGet` by URL. Use **`os.time()`** on the loader so you always get fresh `main` (you do not change the URL by hand).

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/NotYazan/5LLL/refs/heads/main/Main.lua?_=" .. os.time()))()
```

Same as `Load.lua`. Use **`refs/heads/main`**, not `/main/`.

**Menu key:** `Insert` · Console: `[SH3DOW] Main.lua v…` · Fruits prints `Fruits command v…`

## Architecture

| File | Role |
|------|------|
| `Main.lua` | OasisUI shell only |
| `Commands/init.lua` | Loads commands from `Commands/defs.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

See `Commands/defs.lua` to enable command folders.