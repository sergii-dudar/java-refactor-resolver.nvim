# Architecture

How java-refactor-resolver works inside. For the install and the use, see the [README](../README.md).

## Module Structure

```
lua/java-refactor-resolver/
├── init.lua              — Entry point & orchestrator (public API)
├── constants.lua         — Package roots, shell utilities, sed patterns
├── canonical.lua         — Canonical transformation detection & correction
├── mirror-sync.lua       — Test↔src mirror: compute, dedup, move, cleanup
├── buffer-manager.lua    — Track, delete, reopen buffers around moves
├── cmd-builder.lua       — Build shell/Lua operations for file & package fixes
├── executor.lua          — Terminal execution, test-mode support
├── import-fixer.lua      — Import management for moved files
├── sibling-usage-fixer.lua — Cross-reference fixes for batch moves
└── integrations.lua      — File manager hooks: neo-tree, oil.nvim, fyler.nvim, Snacks.rename
```

## How It Works

### File Move (individual)

1. Fix type declaration (`class Foo` → `class Bar`)
2. Fix constructor names (for move+rename)
3. Update type symbols in files that import the old package
4. Fix sibling references (when multiple files moved together)
5. Update fully qualified names across all file types
6. Fix package declaration in the moved file
7. Remove same-package imports (now unnecessary)
8. Add imports to files in the old package that reference the moved type
9. Update file/resource paths
10. Mirror the type's test counterparts (`FooTest`, `FooIT`, `Foo…Test`, renamed along with the type) into the new
    test package; each is processed as its own file move (package, imports, references)

### Package/Directory Move

1. Replace package FQNs project-wide (`old.pkg` → `new.pkg` including subpackages)
2. Update path references in config files

### Root Package Rename (with test↔src sync)

When renaming a root package in either `src/main/java/` or `src/test/java/`:

1. **Canonical detection** — extracts the true old→new prefix from file-level moves
2. **Destination correction** — fixes intermediate directory events with wrong destinations
3. **Parent-of-canonical filter** — skips partial/intermediate filesystem events
4. **Mirror sync** — physically moves the counterpart tree (test↔main)
5. **Mirror dedup** — keeps shallowest correct mirror per branch
6. **Package fixes** — sed updates package declarations/imports in all moved files
7. **Empty dir cleanup** — removes orphaned directories from old structure

## Test mode

Set `test_mode` to `true` for headless execution (no terminal UI, no spinner). Designed for automated testing
(`tests/regression/driver.lua` uses it).

```lua
local refactor = require("java-refactor-resolver")
refactor.test_mode = true
local success = refactor.process_registerd_changes() -- returns boolean
```

## Logging

Logs are written to `java-refactor-resolver.log` in `stdpath("log")` (`~/.local/state/nvim/logs/` on Neovim 0.13).
Contains detailed information about every step of the refactoring pipeline. Useful for debugging unexpected behavior.

## Limitations

In addition to the limitations in the [README](../README.md):

- **Single module per batch** — when changes span several Maven/Gradle modules the searches fall back to the
  whole project (slower, but nothing is missed)
- **No preview/dry-run** — planned for future

## Best Practices

- Always commit before refactoring
- Review `git diff` after operations
- Run `mvn compile` / `gradle build` to verify
- Process related moves together for better sibling handling
- Check logs if results are unexpected
