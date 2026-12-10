# Commands

`Main.lua` loads **only** `Commands/init.lua`. That file loads every feature folder.

## Add a feature

1. Create `Commands/YourFeature/init.lua` → `return function(ctx) ... end`
2. **Local (Solara):** auto-detected via `listfiles` — nothing else.
3. **CDN (`@stable`):** add `"YourFeature"` to `Commands/registry.lua`.

Optional sort: `Commands/order.lua`

## Rules

- No imports between command folders (`Fruits` must not load `Home`).
- Each command is wrapped in `pcall` — one failure does not kill the hub.
- Heavy commands load on `task.defer` (Home loads first for less lag).

## Example

```
Commands/
  init.lua
  registry.lua
  order.lua
  Home/init.lua
  Fruits/init.lua    ← future
```