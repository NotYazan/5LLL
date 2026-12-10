# SH3DOW

- **Discord:** [discord.gg/005](https://discord.gg/005)
- **Website:** [sh3dow.store](https://sh3dow.store/)

## Load (customers)

**One entry only:** `Load.lua` at a pinned git commit. Never save or share a shortened `Main.lua` script.

```lua
local u = "https://raw.githubusercontent.com/NotYazan/5LLL/26673ce/Load.lua?_=" .. os.time()
if type(getgenv) == "function" then getgenv().SH3DOW_BOOT_URL = u else _G.SH3DOW_BOOT_URL = u end
print("[SH3DOW] You requested:", u)
loadstring(game:HttpGet(u))()
```

Replace `PIN` with the value in `Load.lua` (`local PIN`). **URL commit and `PIN` must be the same** (use the latest pin commit from this repo, not an older feature commit).

Use **`Load.lua`** (capital **L**). `load.lua` can hit cache/wrong file on GitHub. Replace `PIN` with `local PIN` inside that commit’s `Load.lua`.

Console must show: `Load <PIN> | Main v…` then `Main.lua v… | release <PIN>` — same pin before and after server hop.

Roblox console noise (`Invalid entry`, `Cloud instance`, NPC `Humanoid` errors) is from **Blox Fruits**, not SH3DOW.

**Menu key:** `Insert`

## Release workflow (you)

| Step | Action |
|------|--------|
| 1 | Bump `Release.lua` (`MainVersion`, `MinFruitsVersion` if needed) and module versions (e.g. `FRUITS_VERSION`). |
| 2 | Commit feature changes on `main`. |
| 3 | `powershell -File tools/Set-Pin.ps1` → sets `Load.lua` `PIN` to current `git` HEAD. |
| 4 | Update README loader URL `PIN`, commit **Pin release**, `git push`. |
| 5 | Give customers **only** the new `Load.lua` URL. |

**Single source of truth:** edit `Release.lua`, run `tools/Set-Pin.ps1` (syncs manifest into `Load.lua` + sets `PIN`). `Load.lua` is the only HTTP entry for customers. `Release.lua` is not fetched at runtime (avoids 404 when an old shortcut points at the wrong commit).

## Architecture

| File | Role |
|------|------|
| `Release.lua` | Product versions manifest |
| `Load.lua` | Only executor entry; fetches `Release` + `Main` |
| `Main.lua` | OasisUI shell; `readFile` pulls modules from same `PIN` |
| `Commands/init.lua` | Loads commands from `Commands/defs.lua` |
| `Commands/<Name>/init.lua` | One isolated feature |

See `Commands/defs.lua` to enable command folders.