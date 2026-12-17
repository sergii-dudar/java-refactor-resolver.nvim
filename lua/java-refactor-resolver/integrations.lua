-- File manager integrations for java-refactor-resolver.
-- Provides hooks for: neo-tree.nvim, oil.nvim, fyler.nvim, Snacks.rename
-- Replaces sergii-dudar/java.nvim (simaxme-java) with our more powerful implementation.
--
-- There is no project check here: the caller decides when they are active (call them only in Java projects).
--
-- Call sites (user config):
--   setup()                 → neo-tree, oil.nvim, fyler.nvim (after plugins are loaded)
--   setup_fyler_autocmd()   → fyler.nvim only (BufUnload processing)
--   fyler_on_rename()       → fyler.nvim opts.hooks.on_rename
--   snacks_rename_current() → keymap (needs snacks.nvim)

local M = {}

local neotree_setup_done = false
local oil_setup_done = false
local fyler_autocmd_setup_done = false

--- Neo-tree.nvim: subscribe to file_renamed/file_moved events.
--- These fire for both files AND directories.
local function setup_neotree()
    if neotree_setup_done then
        return
    end

    local java_refactor = require("java-refactor-resolver")

    local handle_rename = function(data)
        vim.schedule(function()
            java_refactor.process_single_file_change(data.source, data.destination)
        end)
    end

    -- neo-tree.nvim is not installed: nothing to subscribe to
    local ok, events = pcall(require, "neo-tree.events")
    if not ok then
        return
    end
    events.subscribe({
        event = events.FILE_RENAMED,
        handler = handle_rename,
    })

    events.subscribe({
        event = events.FILE_MOVED,
        handler = handle_rename,
    })

    neotree_setup_done = true
end

--- Oil.nvim: subscribe to OilActionsPost autocmd for move actions.
local function setup_oil()
    if oil_setup_done then
        return
    end

    local java_refactor = require("java-refactor-resolver")

    vim.api.nvim_create_autocmd("User", {
        group = vim.api.nvim_create_augroup("JavaRefactorOilIntegration", { clear = true }),
        pattern = "OilActionsPost",
        callback = function(event)
            -- Register every move of the batch and process them together, so that sibling moves (several
            -- files leaving one package) are fixed against each other instead of in isolated runs.
            local actions = event.data and event.data.actions or {}
            local registered = false
            for _, action in ipairs(actions) do
                if action.type == "move" then
                    local old_name = (action.src_url or ""):gsub("^oil://", "")
                    local new_name = (action.dest_url or ""):gsub("^oil://", "")
                    if old_name ~= "" and new_name ~= "" then
                        java_refactor.register_change(old_name, new_name)
                        registered = true
                    end
                end
            end
            if registered then
                vim.schedule(function()
                    java_refactor.process_registerd_changes()
                end)
            end
        end,
    })

    oil_setup_done = true
end

-- ============================================================================
-- Public API
-- ============================================================================

--- Fyler.nvim on_rename hook — registers the change for batch processing when fyler closes
--- (see setup_fyler_autocmd). Call it only in Java projects.
--- Called from: fyler.nvim opts.hooks.on_rename
function M.fyler_on_rename(src, dst)
    require("java-refactor-resolver").register_change(src, dst)
end

--- Fyler.nvim BufUnload autocmd — processes all registered changes when fyler closes.
--- Called from: setup(), or directly by the user config
function M.setup_fyler_autocmd()
    if fyler_autocmd_setup_done then
        return
    end

    local group = vim.api.nvim_create_augroup("JavaRefactorFylerIntegration", { clear = true })
    vim.api.nvim_create_autocmd({ "FileType" }, {
        group = group,
        pattern = { "fyler", "fyler_finder" },
        callback = function(ev)
            vim.api.nvim_create_autocmd({ "BufUnload" }, {
                group = group,
                buf = ev.buf,
                callback = function()
                    local java_refactor = require("java-refactor-resolver")
                    -- Nothing to do (fyler closed without a rename): stay silent
                    if not java_refactor.has_registered_changes() then
                        return
                    end
                    vim.notify("Fyler: fixing after move is running...")
                    java_refactor.process_registerd_changes()
                    vim.cmd("clearjumps")
                    vim.notify("Fyler: fixing after move was finished!")
                end,
            })
        end,
    })

    fyler_autocmd_setup_done = true
end

--- Rename current file via Snacks.rename with Java refactoring.
--- Called from: a user config keymap. Needs snacks.nvim (optional dependency): without it, only a warning.
function M.snacks_rename_current()
    local has_snacks, snacks = pcall(require, "snacks")
    if not has_snacks then
        vim.notify("java-refactor-resolver: renaming the current file needs snacks.nvim", vim.log.levels.WARN)
        return
    end

    local java_refactor = require("java-refactor-resolver")

    snacks.rename.rename_file({
        on_rename = function(new_name, old_name)
            java_refactor.process_single_file_change(old_name, new_name)
        end,
    })
end

--- Setup neo-tree, oil.nvim and fyler.nvim integrations. A file manager that is not installed is skipped
--- (neo-tree) or never fires its event (oil.nvim, fyler.nvim).
--- Called from: the user config (after plugins are loaded), only in Java projects.
function M.setup()
    -- vim.notify("Refactoring init neo-tree.nvim")
    setup_neotree()

    -- vim.notify("Refactoring init oil.nvim")
    setup_oil()

    -- Fyler.nvim: process registered Java refactoring changes on buffer close
    -- vim.notify("Refactoring init fyler.nvim")
    M.setup_fyler_autocmd()
end

return M
