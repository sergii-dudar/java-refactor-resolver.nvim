# java-refactor-resolver.nvim

Fixes a Java project after you move or rename Java files and packages in a Neovim file manager.

![A class and a package, moved and renamed in neo-tree: imports, type names and tests follow](demo/demo.gif)

## Features

- **Package lines, imports and type names** of the moved classes, also after a rename, in all files that use them.
- **Fully qualified names** in Java, YAML and properties files.
- **Tests follow the code**: `FooTest`, `FooTests`, `FooIT` and `Foo…Test` move with `Foo`. A test package moves
  when its main package moves.
- **Batch moves**: many files and folders at a time, also a rename of the root package.
- **Open buffers** go to the new files. Empty package folders are removed.
- **Hooks** for [neo-tree](https://github.com/nvim-neo-tree/neo-tree.nvim), [oil.nvim](https://github.com/stevearc/oil.nvim),
  [fyler.nvim](https://github.com/A7Lavinraj/fyler.nvim) and `Snacks.rename` of
  [snacks.nvim](https://github.com/folke/snacks.nvim).

## How it works

ripgrep finds the files that use a moved type, and GNU sed changes them. The search stays in the Maven or Gradle
module of the move. The commands run in a terminal split.

## Requirements

- Neovim 0.13 (the version I use and test with).
- [ripgrep](https://github.com/BurntSushi/ripgrep), [fd](https://github.com/sharkdp/fd) and GNU sed. On macOS,
  install `gnu-sed` (the plugin calls `gsed`). On Debian and Ubuntu, the `fd-find` package installs `fdfind`:
  link it as `fd`.
- [reef.nvim](https://github.com/sergii-dudar/reef.nvim).
- Optional: one of the file managers above.

## Install

1. Add the plugin ([lazy.nvim](https://github.com/folke/lazy.nvim)). The plugin does not check the project type,
   so set up the hooks only in a Java project:

   ```lua
   {
       "sergii-dudar/java-refactor-resolver.nvim",
       dependencies = { "sergii-dudar/reef.nvim" },
       event = "VeryLazy",
       config = function()
           if vim.fs.root(0, { "pom.xml", "build.gradle", "build.gradle.kts" }) then
               -- neo-tree and oil.nvim moves, and the fyler.nvim moves when fyler closes
               require("java-refactor-resolver.integrations").setup()
           end
       end,
   },
   ```

2. fyler.nvim only: send each rename to the plugin in the fyler options:

   ```lua
   hooks = {
       on_rename = function(src, dst)
           require("java-refactor-resolver.integrations").fyler_on_rename(src, dst)
       end,
   },
   ```

3. Optional: rename the current file with `Snacks.rename`:

   ```lua
   vim.keymap.set("n", "<leader>cR", function()
       require("java-refactor-resolver.integrations").snacks_rename_current()
   end, { desc = "Rename File (Java)" })
   ```

## API

For other file managers, call `require("java-refactor-resolver")` after the files are moved:

- `register_change(src, dst)`: add one moved file or folder.
- `process_registered_changes()`: fix the project for all added moves.
- `process_single_file_change(src, dst)`: add one move and fix the project.

The log is `java-refactor-resolver.log` in `stdpath("log")`.

## Tests

- Run `busted` in the repo root. The specs use the shared test helper of reef.nvim. If reef.nvim is not in
  `~/tools/nvim.projects/reef.nvim` or in the lazy.nvim folder, set `REEF_PATH` to its folder.
- Run `tests/regression/runall.sh` for the regression suite. It moves files in a small Java project, then compiles
  the project with `javac`. See [tests/regression/README.md](tests/regression/README.md).

## Demo

`demo/render.sh` renders the GIF again with [VHS](https://github.com/charmbracelet/vhs). The tape
`demo/demo.tape` drives a real Neovim with neo-tree and jdtls, with the keys of my config. The demo project
uses JUnit and AssertJ: they must be in the local Maven repository.

## Limitations

- The standard layout only: `src/main/java` and `src/test/java`.
- No undo: the plugin changes the files directly, so commit first and check `git diff` after.
- Class names in strings, for example `Class.forName("com.example.Foo")`, do not change.

## More

[Architecture](docs/ARCHITECTURE.md) and an [older analysis](docs/ANALYSIS.md) of the code.

**Status: stable beta.** I use the plugin every day, and it has automated tests. The API can still change.
