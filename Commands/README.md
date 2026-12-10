# Commands

Each feature = **one folder** under `Commands/`. Commands do **not** import each other.

## Add a new feature

1. Create `Commands/YourFeature/init.lua`
2. Return a function that receives `ctx` (`Window`, `Library`, `Store`, `copy`, `toast`)
3. Add `"YourFeature"` to `Commands/manifest.lua`

Example layout for fruit farming later:

```
Commands/
  Fruits/
    init.lua      -- UI + logic for fruits only
    config.lua    -- optional, used only inside Fruits/
```

## Rules

- No `require` / `load` from sibling command folders
- If one command breaks, others still load (`pcall` per command in `Main.lua`)