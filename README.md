# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load (fixed URL — always latest `main`)

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/NotYazan/5LLL/refs/heads/main/Main.lua"))()
```

Same line is in `Load.lua`. Use **`refs/heads/main`** (not `/main/`) or GitHub raw may return an old copy. Do not change this URL when we update the repo.

**Menu key:** `Insert` · Console: `[SH3DOW] Main.lua v…`

## Architecture

| File | Role |
|------|------|
| `Main.lua` | OasisUI shell only |
| `Commands/init.lua` | Loads commands from `Commands/defs.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

No feature imports another. Failed features warn in console only.

See `Commands/defs.lua` to enable command folders.