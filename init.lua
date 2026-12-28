-- ============================================================================
--  Longhand — one file that installs, runs, updates and removes itself
-- ============================================================================
--
--  This file is the whole IDE. Started by Neovim as a configuration, it is
--  the editor; run as a script with `nvim -l init.lua <command>`, it is the
--  installer, the uninstaller and everything in between. How to prepare a
--  machine and install is told in README.md, which travels with this file.
--
--  Design creed
--    * One file, every platform. Neovim is the runtime; the same Lua runs on
--      Linux, macOS and Windows. The only work left outside is what must
--      happen before any Neovim exists: install.sh / install.ps1 add the
--      system packages and fetch the pinned Neovim, then hand over to
--      `nvim -l init.lua install`. They hold no IDE logic and take no part
--      in generations.
--    * Bring your own compiler; the IDE brings everything else. Servers,
--      formatters, parsers and debuggers arrive the first time a language
--      is met, so a machine pays only for the languages it speaks.
--    * Reproducible by construction. The LOCK table below pins Neovim and
--      every plugin. The same file installs the same IDE anywhere; language
--      tools come at their latest version the first time they are needed.
--    * A generation is a whole file. Code and versions are only proven
--      together, so history keeps complete copies of this file, never a
--      version table torn from its code. Only :Longhand pin makes a generation.
--    * Leave no footprints. Neovim and the IDE live in your user directory,
--      apart from any system Neovim. The configuration found before install
--      is set aside as nvim-orig and comes back exactly on uninstall.
--    * Never escalate privileges behind your back. A missing system package
--      is named, its command shown, and nothing runs without your yes.
--
--  Map of this file                                      module
--    0. LOCK ............. pinned versions (:Longhand pin)
--    1. Settings ......... the knobs worth turning
--   1a. Keys ............. every key Longhand sets, as data
--    2. Platform ......... where we are, where things live
--    3. Lifecycle ........ install, uninstall, generations
--        ── script mode stops here; the editor starts below ──
--    4. Sandbox .......... private caches and PATH
--    5. Editor options ... display, editing, clipboard
--   5a. Keys ............. binding the actions of 1a         keys
--    6. Habits ........... cursor cross, guides, ...         habits
--    7. Global keymaps ... windows, buffers, lists           keymaps
--    8. Language registry  ONE table for every language      languages
--    9. Provisioning ..... on-demand installers              provision
--   10. LSP .............. native vim.lsp, keys on attach    lsp
--   11. Run & debug ...... <C-F5> runner, DAP on demand      run
--  11a. AI agent ......... send code to an agent             agent
--  11b. Snippets ......... file header, your snippets        snippets
--   12. Plugins .......... lazy.nvim specs                   plugins
--   13. Dashboard ........ the hexagram start screen         dashboard
--   14. Commands ......... :Longhand and its commands        commands
--
--  A section with a module runs inside package.preload["longhand.<module>"],
--  and the require right after it runs it where it stands, so everything
--  still happens in the order of this map. The names another section needs
--  are returned and reached through the module (Keys.bind, Languages.LANGS);
--  everything else stays local to it. The main chunk keeps the data above
--  and the platform, far below Lua's limit of 200 local variables
--  (tools/check.lua holds the count).
--
--  Reading the Lua: the Neovim API in one page
--    A handful of Neovim calls appear again and again. Each is explained
--    where it first matters; this is the overview. Full text: :help lua-guide,
--    and :help <name> for any function below.
--
--    vim.opt.X / vim.o.X     an option, like :set X (vim.opt also takes lists)
--    vim.bo[buf].X           a buffer-local option ('filetype', 'expandtab')
--    vim.wo[win].X           a window-local option ('cursorline')
--    vim.g.X / vim.b[buf].X  a global / buffer variable, like g:X / b:X
--    vim.env.X               an environment variable of this process
--    vim.fn.X(...)           any Vimscript function: executable(), expand(), ...
--    vim.cmd.X(...)          any Ex command: vim.cmd.edit(path) is :edit path
--    vim.keymap.set(mode, lhs, rhs, opts)
--                            a key mapping. mode: "n" Normal, "i" Insert,
--                            "x" Visual, "t" Terminal (or a list of them).
--                            rhs: keys, or a Lua function. opts.desc labels it
--                            (which-key shows it); opts.buf limits it to one
--                            buffer; opts.expr: the function returns the keys.
--    vim.api.nvim_create_user_command(name, fn, opts)
--                            an Ex command such as :Longhand doctor. fn(cmd) gets the
--                            call: cmd.args (the text after the name),
--                            cmd.fargs (that text split on spaces), cmd.bang
--                            (typed with !). opts.nargs: how many arguments —
--                            0 (the default), 1, "?" (0 or 1), "*" (any number);
--                            opts.complete: what <Tab> offers; opts.desc: help.
--    vim.api.nvim_create_autocmd(event, opts)
--                            run opts.callback(ev) whenever an event fires
--                            ("FileType", "VimEnter", "LspAttach", ...). ev.buf
--                            is the buffer, ev.match what matched (for FileType,
--                            the filetype). opts.group: its augroup;
--                            opts.once: fire only the first time.
--    vim.api.nvim_create_augroup(name, { clear = true })
--                            a named set of autocmds; clear = true drops the
--                            old ones first, so loading twice never doubles them.
--    vim.system(cmd, opts, on_exit)
--                            run a program. cmd is a list (no shell, so no
--                            quoting problems). :wait() blocks and returns
--                            { code, stdout, stderr }; with on_exit it returns
--                            at once and calls back when the program ends.
--    vim.schedule(fn), vim.schedule_wrap(fn)
--                            run fn on the main loop as soon as it is free.
--                            Callbacks from vim.system and libuv run in a "fast"
--                            context where most of the API may not be used;
--                            scheduling hops out of it.
--    vim.defer_fn(fn, ms)    run fn once, ms milliseconds from now.
--    vim.wait(ms, cond, step) keep the event loop turning until cond() is true
--                            or ms pass: how headless runs wait for background work.
--    uv (vim.uv)             libuv, the event library under Neovim. uv.fs_stat,
--                            uv.fs_rename, uv.fs_symlink, ...: file-system calls
--                            made directly, never through a shell.
--    vim.fs.*, vim.json.*, vim.iter, vim.tbl_*
--                            plain helpers for paths, JSON and tables.
--    pcall(f, ...)           call f, catching any error: returns ok, then the
--                            result (or the error message).
--    require("x")            load a Lua module, Neovim's own or a plugin's;
--                            wrapped in pcall where the plugin may be missing.
--
--  Authors: Rocky (author) · ChatGPT · Claude
--  License: MIT (see LICENSE) · Copyright (c) 2026 Rocky
-- ============================================================================

-- Script mode (`nvim -l` sets _G.arg[0] to the script; the editor has an
-- empty _G.arg) installs and updates, and runs in Neovim 0.12 or newer; the
-- editor needs 0.13 (LC.release_tags offers no older one). has("nvim-0.13")
-- is 1 when this Neovim is 0.13 or newer.
-- Older ones get a bare editor (interactive) or exit code 1 (script mode).
-- When Longhand's own Neovim is installed here, an older `nvim` came first
-- on PATH: name both, and give the command that runs ours by its full path
-- (in script mode the same command line, so `uninstall` always works); when
-- ours is the old one, give the command that installs from this file.
-- This part runs in old Neovims, so it uses only long-standing functions.
-- The runtime of the Neovim that runs this. A Longhand before 2.0.0, updating
-- to a release with another Neovim, starts it for :Longhand sync with its own
-- runtime in the environment ($VIMRUNTIME, $VIM): the new Neovim then loads the
-- old one's files and stops at E5113. Those releases cannot be changed, but it
-- is this file that runs here, so it puts the paths right first.
do
  local real = (vim.uv or vim.loop).fs_realpath
  local got, prog = vim.env.VIMRUNTIME, real(vim.v.progpath)
  local own = prog and real(vim.fn.fnamemodify(prog, ":h:h") .. "/share/nvim/runtime")
  if got and own and got:gsub("\\", "/"):find("/longhand/", 1, true) and real(got) ~= own then
    vim.env.VIMRUNTIME, vim.env.VIM = own, vim.fn.fnamemodify(own, ":h")
    for _, o in ipairs({ "runtimepath", "packpath" }) do
      vim.o[o] = vim.o[o]:gsub(vim.pesc(got), (own:gsub("%%", "%%%%")))
    end
  end
end

do
  local script = type(_G.arg) == "table" and _G.arg[0] ~= nil
  local needs = script and "0.12" or "0.13"
  if vim.fn.has("nvim-" .. needs) == 0 then
    local win = vim.fn.has("win32") == 1
    local ours = win and ((os.getenv("LOCALAPPDATA") or "") .. "\\longhand\\current\\bin\\nvim.exe")
      or ((os.getenv("HOME") or "") .. "/.local/bin/nvim")
    local found = ("found %s at %s"):format(tostring(vim.version()), vim.v.progpath)
    local msg
    local real = (vim.uv or vim.loop).fs_realpath   -- follows links and Windows junctions
    if not script and vim.fn.executable(ours) == 1 and real(ours) == real(vim.v.progpath) then
      -- Longhand's own Neovim is the old one: this init.lua came from a newer
      -- release. Installing from it in script mode (which runs on this Neovim)
      -- brings the Neovim its LOCK names.
      msg = ("Longhand needs Neovim %s or newer; Longhand's own is older (%s).\n"
        .. "To install the Neovim this init.lua needs, run in a terminal:\n  %s -l %s install\n")
        :format(needs, found, ours, vim.env.MYVIMRC or "init.lua")
    elseif vim.fn.executable(ours) == 1 then
      if script then
        local cmd = { ours, "-l", _G.arg[0] }
        for i = 1, #_G.arg do cmd[#cmd + 1] = _G.arg[i] end
        msg = ("Longhand needs Neovim %s or newer (%s).\nRun it with Longhand's own Neovim:  %s")
          :format(needs, found, table.concat(cmd, " "))
      else
        msg = ("Longhand needs Neovim %s or newer (%s). Start %s instead, or put its directory first on PATH.")
          :format(needs, found, ours)
      end
    else
      msg = ("Longhand needs Neovim %s or newer (%s). See README.md."):format(needs, found)
    end
    if script then io.stderr:write(msg, "\n"); os.exit(1) end
    vim.api.nvim_echo({ { msg .. (msg:sub(-1) == "\n" and "" or " ") .. "Loading a bare editor instead.", "ErrorMsg" } }, true, {})
    return
  end
end

-- ============================================================================
-- 0. LOCK
-- ============================================================================
-- The versions this file was proven with. :Longhand pin rewrites the block between
-- the two markers; edit it by hand only if you know why.
-- `release` is the published Longhand release this file is based on
-- (major.feature.fix, tag v<release> in SETTINGS.repo). :Longhand pin keeps it;
-- :Longhand update uses it to find what you changed since, and moves it on.
-- @@LOCK BEGIN
local LOCK = {
  release = "2.3.3",
  pinned = "2026-12-27",
  neovim = "v0.13.0",
  plugins = {
    ["LuaSnip"] = { branch = "master", commit = "642b0c595e11608b4c18219e93b88d7637af27bc" },
    ["NeoSolarized.nvim"] = { branch = "master", commit = "3c55ad358c062aa4879950c4f83b4deeac6b72df" },
    ["blink.cmp"] = { branch = "main", commit = "78336bc89ee5365633bcf754d93df01678b5c08f" },
    ["conform.nvim"] = { branch = "master", commit = "d016443b1275c990cb7b278777e1129ee403191f" },
    ["diffview.nvim"] = { branch = "main", commit = "3d1254fcf0f7b340c1bb66ae4fdae3870952c960" },
    ["friendly-snippets"] = { branch = "main", commit = "7a1c9f7897a4eb078b157a04c7af81e5869215b1" },
    ["fzf-lua"] = { branch = "main", commit = "eabc3960f3b6748f4d799ab7d5774538b5150f4c" },
    ["gitsigns.nvim"] = { branch = "main", commit = "af9d944f1975414b5642cc189fb80af65f04d547" },
    ["indent-blankline.nvim"] = { branch = "master", commit = "241f445e6b6e71880a5c535d450e36d9e85c9f61" },
    ["lazy.nvim"] = { branch = "main", commit = "306a05526ada86a7b30af95c5cc81ffba93fef97" },
    ["lualine.nvim"] = { branch = "master", commit = "221ce6b2d999187044529f49da6554a92f740a96" },
    ["mason.nvim"] = { branch = "main", commit = "2a6940af80375532e5e9e7c1f2fc6319a1b7a69d" },
    ["neo-tree.nvim"] = { branch = "v3.x", commit = "1a14083046d96e88e361d1da00761c40d45012f3" },
    ["neogen"] = { branch = "main", commit = "23e7e9f883d01289ebd90e98025acc860ea26366" },
    ["nui.nvim"] = { branch = "main", commit = "10fc361835c856ba4233ef5ea135b919bf3dce97" },
    ["nvim-autopairs"] = { branch = "master", commit = "f44225babc62e66ab77e4a9ab3af5223cbe518e4" },
    ["nvim-dap"] = { branch = "master", commit = "844fb68fb8716fb85e68e133668f4f195ac7aa5f" },
    ["nvim-dap-ui"] = { branch = "master", commit = "cc9dd33aade7f20bae414d0cba163bc60d4d4b43" },
    ["nvim-lspconfig"] = { branch = "master", commit = "6658acf2ccc5234cc779207df69e0c82abb6b5f4" },
    ["nvim-nio"] = { branch = "master", commit = "edcc181a875301dd21840189aa2f2f9ad69fc172" },
    ["nvim-surround"] = { branch = "main", commit = "8b47db616ef658b8fc27e61db2896aa2f40134de" },
    ["nvim-treesitter"] = { branch = "main", commit = "f06404ea8171441169e7007c9d2729942e864db3" },
    ["nvim-treesitter-context"] = { branch = "master", commit = "020b45f4e7ae427bbd1f2379079c13b34319fd3b" },
    ["nvim-web-devicons"] = { branch = "master", commit = "a4ae0b8c865d28e45eb364168ec0548cc54ab82b" },
    ["oil.nvim"] = { branch = "master", commit = "4111fbea7a68b1f64527f3e531f78be895b286ee" },
    ["outline.nvim"] = { branch = "main", commit = "6f95d46ff1d128fd4e6ec77f660caec6ad40a122" },
    ["persistence.nvim"] = { branch = "main", commit = "b20b2a7887bd39c1a356980b45e03250f3dce49c" },
    ["plenary.nvim"] = { branch = "master", commit = "74b06c6c75e4eeb3108ec01852001636d85a932b" },
    ["rainbow-delimiters.nvim"] = { branch = "master", commit = "65734f76783705255d9ede8a6e4692e1572801a5" },
    ["toggleterm.nvim"] = { branch = "main", commit = "50ea089fc548917cc3cc16b46a8211833b9e3c7c" },
    ["vim-flog"] = { branch = "master", commit = "676198e8d43b3eef380b01aea2535826574fba28" },
    ["vim-fugitive"] = { branch = "master", commit = "3b753cf8c6a4dcde6edee8827d464ba9b8c4a6f0" },
    ["which-key.nvim"] = { branch = "main", commit = "3aab2147e74890957785941f0c1ad87d0a44c15a" },
    ["yanky.nvim"] = { branch = "main", commit = "edcbe0f6d693b9e7860626094f886a2d79cfe63b" },
  },
}
-- @@LOCK END

-- ============================================================================
-- 1. Settings
-- ============================================================================
-- The only table you should need to edit. Everything below reads from it.
local SETTINGS = {
  leader          = " ",     -- <leader> in every mapping below (a space)
  format_on_save  = true,    -- toggle at runtime with <leader>tf
  snippet_tab     = true,    -- <Tab> in a snippet: the menu if it is open, else the next field; false: older behaviour
  swapfile        = true,    -- swap files (unsaved changes survive a crash); false: none at all
  keep_generations = 10,     -- pinned generations kept, and set-aside init.lua files; false: all
  show_trailing   = true,    -- show trailing whitespace as · (<leader>cw removes it)
  unix_eol        = true,    -- saving turns Windows line endings (CRLF) into LF; false: kept
  project_hint    = true,    -- one line when a language server cannot find your project's headers or packages
  symbol_highlight = true,   -- the symbol under the cursor, highlighted where else it is used; <leader>ts
  inlay_hints     = false,   -- parameter names and types in the code, at start; <leader>th toggles
  fold            = true,    -- folds follow the syntax (zM closes all, zo opens one); files open unfolded
  context         = true,    -- the enclosing function stays at the top of the window; <leader>tt
  yank_history    = true,    -- p remembers what you yanked: [y / ]y after p, <leader>p to pick
  todo            = true,    -- TODO, FIXME, NOTE… stand out in comments; <leader>st lists them
  debug           = true,    -- DAP support; adapters still download on first <F5>
  keymap          = true,    -- :Longhand keymap: a keymap scheme between Longhand's keys and SETTINGS.keys
  build           = true,    -- <F7> builds; <C-F5> and <F5> build the project first; :Project clean, rebuild, target
  update_clock    = true,    -- the :Longhand update window shows the time so far; Ctrl+C cancels from Normal mode too
  update_menu     = true,    -- :Longhand update opens a menu: newest release preselected, Tab lists the others
  auto_install    = true,    -- fetch tooling the first time a language is opened
  python_provider = false,   -- only legacy remote plugins need pynvim
  ui2             = false,   -- Neovim's experimental message UI (no more "Press ENTER")
  agent           = true,    -- <leader>a… keys that send code to an AI agent
  agent_send      = "location", -- "location": file and lines; "code": the code itself too
  agent_cmd       = "",        -- the agent <leader>aa runs outside tmux; "" = choose from a menu
  agents          = {},        -- more agents for that menu: { { "Qwen Code", "qwen" }, … }
  keys            = {},        -- your keys: { ["search.grep"] = "<leader>rg" }; false: no key (ids in KEYS below)
  -- Your snippets, by filetype ("c,cpp" for several): { c = { sep = { "/* $1 */" } } }.
  -- A trigger of Longhand's own (filehdr) is replaced by yours of the same name.
  snippets        = {},
  -- Your doc comment for <leader>ng, by filetype: lines of { item, text }, where item
  -- is nil (a fixed line) or "parameter", "return", "tparam", …; see the manual.
  doc_templates   = {},

  -- Download sources. Point these at mirrors when GitHub or nodejs.org are
  -- slow or unreachable.
  github          = "https://github.com",
  github_raw      = "https://raw.githubusercontent.com",   -- single files of a repository
  repo            = "smartcub/longhand",             -- where :Longhand update finds releases
  neovim_releases = "https://github.com/neovim/neovim/releases/download",
  node_dist       = "https://nodejs.org/dist",
  adoptium_api    = "https://api.adoptium.net",
}

-- ============================================================================
-- 1a. Keys — every key Longhand sets, as data
-- ============================================================================
-- One row per action: { id, modes, keys, description, … }. The code below
-- binds each action by its id; the manual's key tables are generated from
-- this block (between the two markers: keep them), so the two cannot drift
-- apart. To change a key, set SETTINGS.keys rather than editing a row here:
-- your choice then survives :Longhand update unchanged.
--   modes   "n" Normal, "x" Visual, "i" Insert, "t" Terminal; or a list
--   keys    one key or a list; "<leader>" is SETTINGS.leader
--   family  the group it is listed under in the manual (families, below)
--   scope   where the key exists: "global" (default); "lsp", "clangd", "git",
--           "agent", "start": only in those buffers; "complete": a key of
--           the completion menu; "plugin": a key a plugin sets from its options
--   when    the setting that must be on for the key to exist
--   readme  listed in README's summary as well
--   doc     the manual's description, when it says more than the short one
--   cmd     the command that does the same, for an action with no key
-- @@KEYS BEGIN
local KEYS = {
  families = {
    { "files",      "Files" },
    { "search",     "Search" },
    { "buffers",    "Buffers" },
    { "windows",    "Windows" },
    { "terminals",  "Terminals" },
    { "code",       "Understanding and tidying code" },
    { "editing",    "Editing" },
    { "bookmarks",  "Your highlighted lines" },
    { "lists",      "Lists" },
    { "toggles",    "Toggles" },
    { "completion", "Completion" },
    { "git",        "Git" },
    { "run",        "Running and debugging" },
    { "agent",      "AI agent" },
    { "session",    "Sessions" },
    { "config",     "Configuration and help" },
    { "start",      "Start screen menu" },
  },
  -- The key families: what the keys under a prefix are for. which-key shows
  -- the name when you press the prefix and wait; the manual shows doc.
  -- which_key = false: a family of the manual only, not a leader prefix.
  prefixes = {
    { "<leader>a", "AI agent", { "n", "x" }, doc = "the AI agent" },
    { "<leader>b", "buffers", doc = "buffers" },
    { "<leader>c", "code", { "n", "x" },
      doc = "code: who calls what, parent classes and subclasses, includes, source / header, formatting, trailing whitespace ([Understanding and tidying code](#understanding-and-tidying-code))" },
    { "<leader>d", "debug", doc = "debugging" },
    { "<leader>f", "file", doc = "files: find, recent" },
    { "<leader>g", "git review", doc = "git: review and history" },
    { "<leader>h", "git changes", doc = "git: the changes in this file" },
    { "<leader>l", "config/help", doc = "the configuration, and help: init.lua, help, keys, commands" },
    { "<leader>n", "neogen docs", doc = "doc comments (neogen)" },
    { "<leader>q", "session", doc = "sessions" },
    { "<leader>s", "search", { "n", "x" }, doc = "search the project: text, the word under the cursor, diagnostics, TODOs" },
    { "<leader>t", "toggle", doc = "switching things on and off" },
    { "<leader>x", "lists", doc = "lists: quickfix and location list" },
    { "m", "highlighted lines", doc = "your highlighted lines", which_key = false },
    { "gr", "LSP", doc = "the language server: references, definitions, rename … (Neovim's own family)", which_key = false },
    { "] / [", "next / previous", doc = "next / previous: change, diagnostic, buffer, list item", which_key = false },
    { "<F5>–<F11>", "function keys", doc = "running and debugging", which_key = false },
  },
  actions = {
    -- Files
    { "file.find", "n", { "<C-p>", "<leader>ff" }, "Find files", family = "files", readme = true, scope = "plugin" },
    { "file.recent", "n", "<leader>fr", "Recent files", family = "files", readme = true, scope = "plugin" },
    { "file.tree", "n", "<leader>e", "Explorer (neo-tree)", family = "files", readme = true, scope = "plugin",
      doc = "File tree (neo-tree; closes itself when a file is opened; `.` there makes a folder the current directory)" },
    { "file.oil", "n", "-", "Oil (parent directory)", family = "files", readme = true, scope = "plugin",
      doc = "Oil: edit the parent directory as a buffer (`` ` `` there makes it the current directory)" },
    -- Search
    { "search.grep", "n", "<leader>sg", "Live grep", family = "search", readme = true, scope = "plugin",
      doc = "Search the text of every file under the current directory, as you type" },
    { "search.word", { "n", "x" }, "<leader>sw", "Search the word under the cursor", family = "search", readme = true,
      scope = "plugin", doc = "Search the files for the word under the cursor (Visual mode: the selected text)" },
    { "search.in_buffer", "n", "<leader>/", "Fuzzy search this buffer", family = "search", readme = true,
      scope = "plugin", doc = "Fuzzy search the lines of this buffer" },
    { "search.open_files", "n", "<leader>s/", "Fuzzy search the open files", family = "search", scope = "plugin",
      doc = "Fuzzy search the lines of every open buffer, unsaved changes included" },
    { "search.diagnostics", "n", "<leader>sd", "Diagnostics", family = "search", readme = true, scope = "plugin",
      doc = "The diagnostics (errors, warnings) of every open buffer" },
    { "search.todo", "n", "<leader>st", "TODO, FIXME… in the project", family = "search", scope = "plugin",
      when = "todo", doc = "List the TODO, FIXME, XXX, HACK, BUG, NOTE and WIP words in the files under the current directory" },
    { "search.resume", "n", "<leader>sr", "Resume the last search", family = "search", scope = "plugin" },
    { "search.clear", "n", "<Esc>", "Clear search highlight", family = "search", readme = true },
    -- Buffers
    { "buffer.list", "n", "<leader>bb", "Buffers", family = "buffers", readme = true, scope = "plugin",
      doc = "The open buffers" },
    { "buffer.close_others", "n", "<leader>bo", "Close the other buffers", family = "buffers", readme = true,
      doc = "Close the other buffers, except those with unsaved changes, those on screen, and terminals" },
    -- Windows
    { "window.left", "n", "<C-h>", "Window left", family = "windows", readme = true },
    { "window.down", "n", "<C-j>", "Window down", family = "windows", readme = true },
    { "window.up", "n", "<C-k>", "Window up", family = "windows", readme = true },
    { "window.right", "n", "<C-l>", "Window right", family = "windows", readme = true },
    { "window.left_alt", "n", "<C-Left>", "Window left (alternative)", family = "windows",
      doc = "Window left, for terminals that eat `<C-h>` ([Terminal](#terminal))" },
    { "window.right_alt", "n", "<C-Right>", "Window right (alternative)", family = "windows",
      doc = "Window right, for terminals that eat `<C-l>` ([Terminal](#terminal))" },
    -- Terminals
    { "terminal.toggle", { "n", "i", "t" }, "<C-\\>", "Toggle floating terminal", family = "terminals", readme = true,
      scope = "plugin" },
    { "terminal.normal", "t", "<Esc>", "Terminal normal mode", family = "terminals",
      doc = "Leave Terminal mode (inside the fuzzy finder, `<Esc>` closes it instead)" },
    -- Understanding and tidying code
    { "code.references", "n", "grr", "References", family = "code", readme = true, scope = "lsp",
      doc = "References: a list when there are several, a jump when there is one" },
    { "code.definitions", "n", "grd", "Definition", family = "code", scope = "lsp",
      doc = "Definition: a list when there are several (`<C-]>` jumps to the first)" },
    { "code.declaration", "n", "grD", "Declaration", family = "code", scope = "lsp" },
    { "code.implementation", "n", "gri", "Implementation", family = "code", scope = "lsp",
      doc = "Implementation; where the language server has none, the definition" },
    { "code.type", "n", "grt", "Type definition", family = "code", scope = "lsp",
      doc = "Type definition; where the language server has none, the definition" },
    { "code.document_symbols", "n", "gO", "Symbols of this file", family = "code", scope = "lsp" },
    { "code.symbol", "n", "gW", "Find a symbol in the project", family = "code", readme = true,
      doc = "Find a function, type or variable in the project by name (language server)" },
    { "code.callers", "n", "<leader>cc", "Who calls this", family = "code", readme = true,
      doc = "Who calls this function (language server)" },
    { "code.callees", "n", "<leader>cd", "What this calls", family = "code", readme = true,
      doc = "What this function calls (language server)" },
    { "code.parents", "n", "<leader>cp", "Parent classes", family = "code", readme = true,
      doc = "Parent classes (language server)" },
    { "code.children", "n", "<leader>cs", "Child classes (subclasses)", family = "code", readme = true,
      doc = "Child classes, or subclasses (language server)" },
    { "code.includers", "n", "<leader>ci", "Files that include this one", family = "code", readme = true,
      doc = "Files that `#include` this one (searches the current directory)" },
    { "code.source_header", "n", "<leader>ch", "Switch source/header (clangd)", family = "code", scope = "clangd" },
    { "code.outline", "n", "<leader>o", "Outline (symbols)", family = "code", readme = true, scope = "plugin",
      doc = "Outline: the symbols of this file in a side bar that follows the cursor (again: close)" },
    { "code.format", "n", "<leader>cf", "Format buffer", family = "code", readme = true, scope = "plugin" },
    { "code.trim", "n", "<leader>cw", "Remove trailing whitespace", family = "code", readme = true,
      doc = "Remove trailing whitespace in the buffer (`u` brings it back)" },
    { "code.trim_selection", "x", "<leader>cw", "Remove trailing whitespace", family = "code",
      doc = "Remove trailing whitespace in the selected lines" },
    -- Editing
    { "edit.undo_tree", "n", "<leader>u", "Undo tree", family = "editing", readme = true,
      doc = "Undo tree (built into Neovim)" },
    { "edit.doc_comment", "n", "<leader>ng", "Neogen: document symbol", family = "editing", scope = "plugin",
      doc = "Generate a doc comment for the symbol under the cursor (neogen)" },
    { "edit.file_header", "n", "<leader>nf", "File header", family = "editing", scope = "plugin",
      doc = "File header at the top: `filehdr` in C, C++ and assembly, neogen's elsewhere" },
    { "edit.paste_after", { "n", "x" }, "p", "Paste after", family = "editing", scope = "plugin", when = "yank_history",
      doc = "Paste after the cursor (Neovim's `p`, remembered for `[y` / `]y`)" },
    { "edit.paste_before", { "n", "x" }, "P", "Paste before", family = "editing", scope = "plugin", when = "yank_history",
      doc = "Paste before the cursor (Neovim's `P`, remembered for `[y` / `]y`)" },
    { "edit.yank_older", "n", "[y", "Paste the older yank instead", family = "editing", scope = "plugin",
      when = "yank_history", doc = "Right after a paste: put the yank before it in its place (again: older still)" },
    { "edit.yank_newer", "n", "]y", "Paste the newer yank instead", family = "editing", scope = "plugin",
      when = "yank_history", doc = "Right after a paste: put the yank after it in its place" },
    { "edit.yank_history", "n", "<leader>p", "Paste from the yank history", family = "editing",
      scope = "plugin", when = "yank_history", readme = true,
      doc = "Pick from what you yanked and deleted, kept across sessions, and paste it" },
    -- Your highlighted lines
    { "bookmark.toggle", "n", "mm", "Highlight this line, or clear it", family = "bookmarks", readme = true,
      doc = "Highlight this line; on a highlighted line, clear it. A highlight moves with its line as you edit and lasts until Neovim exits. Mark `m` gives way to it; `ma`, `mb` and the other marks are unchanged" },
    { "bookmark.next", "n", "m]", "Next highlighted line", family = "bookmarks", readme = true,
      doc = "Next highlighted line (past the last, back to the first)" },
    { "bookmark.prev", "n", "m[", "Previous highlighted line", family = "bookmarks", readme = true },
    { "bookmark.list", "n", "m/", "List the highlighted lines", family = "bookmarks", readme = true,
      doc = "List the highlighted lines in the location list" },
    { "bookmark.clear", "n", "m<Space>", "Clear the highlighted lines in this buffer", family = "bookmarks",
      readme = true },
    -- Lists
    { "list.quickfix", "n", "<leader>xq", "Quickfix list (toggle)", family = "lists", readme = true,
      doc = "Open or close the quickfix list: one for the whole editor (grep results, compiler errors)" },
    { "list.location", "n", "<leader>xl", "Location list (toggle)", family = "lists", readme = true,
      doc = "Open or close the location list: one per window, for this file (`m/` fills one)" },
    -- Toggles
    { "toggle.format_on_save", "n", "<leader>tf", "Toggle format-on-save", family = "toggles", readme = true,
      scope = "plugin" },
    { "toggle.column_guides", "n", "<leader>tc", "Toggle column guides (80/100/120)", family = "toggles" },
    { "toggle.indent_guides", "n", "<leader>ti", "Toggle indent guides", family = "toggles", scope = "plugin" },
    { "toggle.cursor_cross", "n", "<leader>tx", "Toggle cursor cross (line/column)", family = "toggles" },
    { "toggle.inlay_hints", "n", "<leader>th", "Toggle inlay hints", family = "toggles",
      doc = "Toggle inlay hints: parameter names and inferred types, from the language server" },
    { "toggle.symbol_highlight", "n", "<leader>ts", "Toggle symbol highlight", family = "toggles",
      when = "symbol_highlight",
      doc = "Toggle highlighting the symbol under the cursor where else it is used (reads and writes apart)" },
    { "toggle.context", "n", "<leader>tt", "Toggle the context at the top", family = "toggles", scope = "plugin",
      when = "context", doc = "Toggle the enclosing function (and block) kept at the top of the window" },
    -- Completion
    { "complete.accept", "i", "<CR>", "Accept", family = "completion", scope = "complete",
      doc = "Accept the selected completion item; with none selected, a plain newline" },
    { "complete.next", "i", "<Tab>", "Next", family = "completion", scope = "complete",
      doc = "With the menu open: next item; otherwise, in a snippet: next field ([Completion in a snippet](#completion-in-a-snippet))" },
    { "complete.prev", "i", "<S-Tab>", "Previous", family = "completion", scope = "complete",
      doc = "With an item selected: previous item; otherwise, in a snippet: previous field" },
    { "complete.down", "i", "<Down>", "Next item", family = "completion", scope = "complete",
      doc = "Next item while the menu is open" },
    { "complete.up", "i", "<Up>", "Previous item", family = "completion", scope = "complete",
      doc = "Previous item while the menu is open" },
    { "complete.show", "i", "<C-Space>", "Show", family = "completion", scope = "complete",
      doc = "Open completion / toggle its documentation" },
    { "complete.show_next", "i", "<C-n>", "Show / next", family = "completion", scope = "complete",
      doc = "Open completion; with the menu open: next item. For when an input method or the terminal keeps `<C-Space>`" },
    { "complete.show_prev", "i", "<C-p>", "Show / previous", family = "completion", scope = "complete",
      doc = "Open completion; with the menu open: previous item" },
    { "complete.cancel", "i", "<C-e>", "Cancel", family = "completion", scope = "complete",
      doc = "Close the completion menu" },
    { "complete.doc_up", "i", "<C-b>", "Documentation up", family = "completion", scope = "complete",
      doc = "Scroll the item's documentation up" },
    { "complete.doc_down", "i", "<C-f>", "Documentation down", family = "completion", scope = "complete",
      doc = "Scroll the item's documentation down" },
    { "complete.signature", "i", "<C-s>", "Signature", family = "completion", scope = "complete",
      doc = "Show or hide the parameters of the function being called (it also opens by itself after `(`)" },
    -- Git
    { "git.next_change", "n", "]c", "Next git change", family = "git", readme = true, scope = "git",
      doc = "Next git change (in a diff window: the next difference, as in Neovim)" },
    { "git.prev_change", "n", "[c", "Previous git change", family = "git", readme = true, scope = "git",
      doc = "Previous git change (in a diff window: the previous difference)" },
    { "git.preview", "n", "<leader>hp", "Preview this git change", family = "git", readme = true, scope = "git",
      doc = "Preview this git change (old and new lines)" },
    { "git.discard_change", "n", "<leader>hr", "Discard this git change (u restores it)", family = "git",
      readme = true, scope = "git", doc = "Discard this git change: back to the last commit (`u` restores it)" },
    { "git.blame", "n", "<leader>hb", "Who changed this line, in which commit", family = "git", readme = true,
      scope = "git" },
    { "git.base", "n", "<leader>hB", "Git changes: since last commit / since last push", family = "git", scope = "git",
      doc = "Mark changes since the last push instead of the last commit (again: back)" },
    { "git.review", "n", "<leader>gd", "Review uncommitted changes (toggle)", family = "git", readme = true,
      scope = "plugin", doc = "Review uncommitted changes: every changed file in one tab (again: close)" },
    { "git.review_branch", "n", "<leader>gD", "Review a branch against its base (toggle)", family = "git",
      readme = true, scope = "plugin", doc = "Review a branch against its base (asks, e.g. `main...HEAD`; again: close)" },
    { "git.history", "n", "<leader>gl", "Commit history of the repository (toggle)", family = "git", readme = true,
      scope = "plugin", doc = "Commit history: commits listed below, the chosen one's diffs above (again: close)" },
    { "git.file_history", "n", "<leader>gL", "Commit history of this file (toggle)", family = "git", readme = true,
      scope = "plugin" },
    { "git.graph", "n", "<leader>gg", "Commit graph (toggle)", family = "git", readme = true, scope = "plugin",
      doc = "Commit graph with its branch lines (again: close)" },
    -- Running and debugging. A function key with Ctrl or Shift reaches Neovim
    -- as <C-F5> in some terminals and as <F29> in others (<S-F5>: <F17>,
    -- <S-F11>: <F23>), so both are set; the <leader> key is for terminals
    -- that send neither.
    { "run.start", "n", { "<C-F5>", "<F29>", "<leader>r" }, "Run (project, else this file)", family = "run",
      readme = true,
      doc = "Run without the debugger: the project (Cargo, Go module, CMake, Make, npm, Maven or Gradle), else this file; CMake and Make build first" },
    { "run.build", "n", "<F7>", "Build (project, else this file)", family = "run", readme = true, when = "build",
      doc = "Build the project with its build system, which decides what to rebuild; else compile this C, C++ or Rust file" },
    { "run.clean", "n", {}, "Clean the build", family = "run", when = "build", cmd = "Project clean",
      doc = "Clean the build with the build system's own command (make clean, cargo clean …)" },
    { "run.rebuild", "n", {}, "Rebuild (clean, then build)", family = "run", when = "build", cmd = "Project rebuild" },
    { "run.target", "n", {}, "Pick the program to run", family = "run", when = "build", cmd = "Project target",
      doc = "Pick again the program Debug starts, and in a CMake or Make project the one Run starts (kept for this session)" },
    { "debug.continue", "n", "<F5>", "Debug: continue / start", family = "run", readme = true, scope = "plugin",
      when = "debug",
      doc = "Debug: start or continue (fetches the adapter on first use); in a CMake, Make or Cargo project, builds first" },
    { "debug.stop", "n", { "<S-F5>", "<F17>", "<leader>dt" }, "Debug: stop", family = "run", readme = true,
      scope = "plugin", when = "debug" },
    { "debug.breakpoint", "n", { "<F9>", "<leader>db" }, "Debug: toggle breakpoint", family = "run", readme = true,
      scope = "plugin", when = "debug" },
    { "debug.condition", "n", "<leader>dB", "Debug: conditional breakpoint", family = "run", scope = "plugin",
      when = "debug" },
    { "debug.step_over", "n", "<F10>", "Debug: step over", family = "run", readme = true, scope = "plugin",
      when = "debug" },
    { "debug.step_into", "n", "<F11>", "Debug: step into", family = "run", readme = true, scope = "plugin",
      when = "debug" },
    { "debug.step_out", "n", { "<S-F11>", "<F23>", "<leader>do" }, "Debug: step out", family = "run", readme = true,
      scope = "plugin", when = "debug" },
    { "debug.repl", "n", "<leader>dr", "Debug: REPL", family = "run", scope = "plugin", when = "debug" },
    { "debug.ui", "n", "<leader>du", "Debug: UI toggle", family = "run", scope = "plugin", when = "debug" },
    -- AI agent
    { "agent.send", "n", "<leader>as", "Send this file to the agent", family = "agent", readme = true, when = "agent" },
    { "agent.send_selection", "x", "<leader>as", "Send the selection to the agent", family = "agent", readme = true,
      when = "agent" },
    { "agent.choose", "n", "<leader>at", "Choose the agent (inside tmux: its pane)", family = "agent", readme = true,
      when = "agent", doc = "Choose the agent: in tmux its pane, otherwise which agent `<leader>aa` runs" },
    { "agent.terminal", "n", "<leader>aa", "Agent terminal (toggle)", family = "agent", readme = true, when = "agent",
      doc = "Agent terminal, outside tmux ([Working with AI agents](#working-with-ai-agents))" },
    { "agent.esc", "t", "<Esc>", "Esc to the agent", family = "agent", scope = "agent", when = "agent",
      doc = "In the agent terminal: `<Esc>` goes to the agent" },
    { "agent.leave", "t", "<C-q>", "Leave Terminal mode", family = "agent", scope = "agent", when = "agent",
      doc = "In the agent terminal: leave Terminal mode" },
    -- Sessions
    { "session.restore", "n", "<leader>qs", "Restore session (this directory)", family = "session", readme = true,
      scope = "plugin" },
    { "session.last", "n", "<leader>ql", "Restore last session", family = "session", readme = true, scope = "plugin" },
    -- Configuration
    { "config.edit", "n", "<leader>le", "Edit init.lua", family = "config", readme = true },
    { "config.help", "n", "<leader>lh", "Help", family = "config", readme = true, scope = "plugin",
      doc = "Search Neovim's and the plugins' help" },
    { "config.keymaps", "n", "<leader>lk", "Keys", family = "config", readme = true, scope = "plugin",
      doc = "Every key that is set, with what it does" },
    { "config.commands", "n", "<leader>lc", "Commands", family = "config", scope = "plugin",
      doc = "Every command, to run one" },
    { "config.pickers", "n", "<leader>ls", "Choose a search", family = "config", scope = "plugin",
      doc = "Every kind of search fzf-lua has" },
    -- Start screen (nvim without a file)
    { "start.files", "n", "f", "Find file", family = "start", scope = "start" },
    { "start.recent", "n", "r", "Recent files", family = "start", scope = "start" },
    { "start.grep", "n", "g", "Grep text", family = "start", scope = "start" },
    { "start.session", "n", "s", "Restore session", family = "start", scope = "start" },
    { "start.explorer", "n", "e", "File explorer", family = "start", scope = "start" },
    { "start.config", "n", "c", "Edit config", family = "start", scope = "start" },
    { "start.doctor", "n", "d", "Doctor", family = "start", scope = "start" },
    { "start.plugins", "n", "u", "Plugins", family = "start", scope = "start" },
    { "start.quit", "n", "q", "Quit", family = "start", scope = "start" },
  },
}
-- @@KEYS END

-- The keymap scheme in use (:Longhand keymap writes it; :Longhand keymap
-- default empties it): its keys replace those above, and SETTINGS.keys theirs.
-- @@KEYMAP BEGIN
-- @@KEYMAP END

-- ============================================================================
-- 2. Platform
-- ============================================================================
-- Pure facts and helpers: nothing here writes to disk when it runs, because
-- the installer must look around before it is allowed to touch anything
-- (longhand.fs at the end only defines how files are written).
--
-- What the whole file uses stays a local of its own (uv, OS, IS_WIN, HOME,
-- HEADLESS, exe, joinpath, DIR, FILE, notify), as do the modules (Fs, Proc,
-- Source). What only a few places use, mostly installing and uninstalling,
-- is a field of Platform, so it takes no local of the main chunk (Lua allows
-- 200; see check.lua).
local uv = vim.uv
local Platform = {}
local OS
do
  local uname = uv.os_uname()
  OS = (uname.sysname == "Darwin" and "mac")
    or (uname.sysname:find("Windows") and "win")
    or "linux"
  Platform.ARCH = (uname.machine:find("arm64") or uname.machine:find("aarch64")) and "arm64" or "x64"
end
local IS_WIN = OS == "win"
Platform.PATH_SEP = IS_WIN and ";" or ":"
Platform.EXE = IS_WIN and ".exe" or ""
Platform.SCRIPT = type(_G.arg) == "table" and _G.arg[0] ~= nil   -- run by `nvim -l`
local HEADLESS = Platform.SCRIPT or #vim.api.nvim_list_uis() == 0
local HOME = vim.fs.normalize(uv.os_homedir() or "")

local function exe(name) return vim.fn.executable(name) == 1 end

-- Added to network errors: what the user can do about them.
Platform.NET_HINT = "Check the network, or set a mirror in SETTINGS (README: Settings)."
local function joinpath(...) return vim.fs.joinpath(...) end

-- Neovim's four directories for an application name, computed the way Neovim
-- computes them. The uninstaller runs under a borrowed name, so it cannot
-- simply ask stdpath() for the real ones.
function Platform.nvim_dirs(name)
  local env = vim.env
  if IS_WIN then
    local lad = env.LOCALAPPDATA or joinpath(HOME, "AppData", "Local")
    return {
      config = joinpath(env.XDG_CONFIG_HOME or lad, name),
      data   = joinpath(env.XDG_DATA_HOME or lad, name .. "-data"),
      state  = joinpath(env.XDG_STATE_HOME or lad, name .. "-data"),
      cache  = joinpath(env.XDG_CACHE_HOME or env.TEMP or lad, name),
    }
  end
  return {
    config = joinpath(env.XDG_CONFIG_HOME or joinpath(HOME, ".config"), name),
    data   = joinpath(env.XDG_DATA_HOME or joinpath(HOME, ".local", "share"), name),
    state  = joinpath(env.XDG_STATE_HOME or joinpath(HOME, ".local", "state"), name),
    cache  = joinpath(env.XDG_CACHE_HOME or joinpath(HOME, ".cache"), name),
  }
end

-- DIR and FILE are filled in by Platform.relocate(), which the uninstaller
-- calls again to point every helper at the real application name.
local DIR, FILE = {}, {}
Platform.BIN_DIR = joinpath(HOME, ".local", "bin")
-- Platform.ENTRY, set by relocate(): the command entry, a link on Unix, a
-- user PATH entry on Windows.

function Platform.relocate(name)
  local base = Platform.nvim_dirs(name)
  if not Platform.SCRIPT then   -- inside the editor Neovim's own answer is authoritative
    for k in pairs(base) do base[k] = vim.fn.stdpath(k) end
  end
  for k in pairs(DIR) do DIR[k] = nil end
  for k, v in pairs(base) do DIR[k] = vim.fs.normalize(v) end
  DIR.home     = joinpath(DIR.data, "longhand")
  DIR.bin      = joinpath(DIR.home, "bin")         -- portable rg / fd / fzf
  DIR.runtimes = joinpath(DIR.home, "runtimes")    -- portable Node.js / JDK
  DIR.records  = joinpath(DIR.home, "records")     -- what we changed, for a clean uninstall
  DIR.gens     = joinpath(DIR.home, "generations") -- every pinned init.lua, one file each
  DIR.rejected = joinpath(DIR.home, "rejected")    -- unpinned edits set aside by a switch
  DIR.boot     = joinpath(DIR.home, "bootstrap")   -- install.sh / install.ps1, for :Longhand export
  DIR.clangd   = joinpath(DIR.cache, "clangd-index")
  DIR.xdg      = joinpath(DIR.cache, "xdg")        -- private XDG cache for clangd
  DIR.dl       = joinpath(DIR.cache, "downloads")
  DIR.opt      = IS_WIN and joinpath(vim.env.LOCALAPPDATA or joinpath(HOME, "AppData", "Local"), "longhand")
                         or joinpath(HOME, ".local", "opt", "longhand")   -- our own Neovim builds
  DIR.trash    = joinpath(vim.fs.dirname(DIR.data), ".longhand-trash")

  FILE.init      = joinpath(DIR.config, "init.lua")
  FILE.marker    = joinpath(DIR.config, ".longhand")
  FILE.lockfile  = joinpath(DIR.home, "lazy-lock.json")   -- written from LOCK.plugins
  FILE.manifest  = joinpath(DIR.records, "install.tsv")
  FILE.history   = joinpath(DIR.records, "history.tsv")
  FILE.candidate = joinpath(DIR.records, "candidate.json")
  FILE.pending   = joinpath(DIR.records, "pending.json")
  Platform.ENTRY = IS_WIN and joinpath(DIR.opt, "current", "bin") or joinpath(Platform.BIN_DIR, "nvim")
end
Platform.APPNAME = vim.env.NVIM_APPNAME or "nvim"
Platform.relocate(Platform.APPNAME)

-- Append a line to a record file (one record per line, tab-separated fields).
function Platform.record(file, ...)
  vim.fn.mkdir(DIR.records, "p")
  local f = io.open(joinpath(DIR.records, file), "a")
  if f then
    f:write(table.concat({ ... }, "\t"), "\n")
    f:close()
  end
end

function Platform.read_records(file)
  local out = {}
  local f = io.open(joinpath(DIR.records, file))
  if not f then return out end
  for line in f:lines() do
    if line ~= "" then out[#out + 1] = vim.split(line, "\t", { plain = true }) end
  end
  f:close()
  return out
end

-- Print text on stdout, or on stderr (fd 2), at once. A Windows console reads
-- plain bytes in its own code page (936 on a Chinese Windows), where UTF-8
-- comes out garbled; libuv's terminal handle writes to it in Unicode.
do
  local console = {}
  function Platform.print(text, fd)
    fd = fd or 1
    if IS_WIN and console[fd] == nil then
      console[fd] = uv.guess_handle(fd) == "tty" and uv.new_tty(fd, false) or false
    end
    if console[fd] and console[fd]:try_write(text) then return end
    local stream = fd == 2 and io.stderr or io.stdout
    stream:write(text)
    stream:flush()
  end
end

-- A message for the user. Without a UI (a script, or a headless editor such
-- as :Longhand sync in its window) it is written to stdout at once, one line each,
-- so it keeps its place among other output (lazy.nvim's task lines);
-- vim.notify would hold its line open until the next message.
local function notify(msg, level)
  if HEADLESS then
    Platform.print(((level or 0) >= vim.log.levels.WARN and "!!  " or "==> ") .. msg .. "\n")
    return
  end
  vim.schedule(function()
    vim.notify(msg, level or vim.log.levels.INFO, { title = "Longhand" })
  end)
end

-- A mistake in SETTINGS found while Neovim starts. A line said then is gone at
-- the next message (the start screen, a language's tooling), so they wait for
-- start-up to end and are said together, in a message long enough for Neovim
-- to wait for <Enter>. Nothing waits during start-up itself, and without a UI
-- each is one line of output, as any message.
do
  local problems = {}
  Platform.settings_problem = function(msg)
    if HEADLESS or vim.v.vim_did_enter == 1 then return notify(msg, vim.log.levels.WARN) end
    problems[#problems + 1] = msg
    if #problems > 1 then return end
    -- A moment after VimEnter, so the messages start-up itself queues (a
    -- language's tooling being prepared) come first rather than after.
    vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = function()
      vim.defer_fn(function()
        local chunks = { { "Longhand: problems in SETTINGS (init.lua)", "WarningMsg" } }
        for _, p in ipairs(problems) do chunks[#chunks + 1] = { "\n  " .. p } end
        vim.api.nvim_echo(chunks, true, {})
      end, 300)
    end })
  end
end

-- Processes: every external program Longhand runs goes through these.
--   run(cmd, opts, wait_ms)  waits; returns vim.system's result
--                            { code, signal, stdout, stderr }
--   start(cmd, opts, cb)     does not wait; cb(result) runs on the main loop
--   run_then(cmd, opts, cb)  start, but with no UI it waits first: a headless
--                            command ends with +qa before a callback could run
--   curl(...)                the curl command line for a download (below)
-- opts are vim.system's; its callback comes from libuv's "fast" context, where
-- most of the API is off limits, hence the main loop. A program that is not
-- there gives code 127 and says so in stderr, where vim.system raises an
-- error: the caller's own failure message then shows, with the reason.
-- (run_tty and run_shielded in section 3 are for the installer's programs
-- that need the terminal or must outlive Ctrl+C.)
package.preload["longhand.proc"] = function()
  -- The curl command line for every download, followed by its own arguments.
  -- It gives up instead of waiting forever on a dead network: 10 s to
  -- connect, then it stops when fewer than 1 KB/s arrive for 20 s, so a large
  -- file on a slow line still completes but a stalled one does not hang. A
  -- failed try is retried (twice) only within the first 30 s, which keeps a
  -- dead network to about 40 s in all.
  local function curl(...)
    return vim.list_extend({ "curl", "-fsSL", "--retry", "2", "--retry-max-time", "30",
      "--connect-timeout", "10", "--speed-limit", "1024", "--speed-time", "20" }, { ... })
  end
  local function missing(cmd, err)
    if not tostring(err):find("ENOENT") then error(err, 0) end   -- a bug, not a missing program
    return { code = 127, signal = 0, stdout = "",
      stderr = ("%s: not found (is it installed and on PATH?)"):format(tostring(cmd[1])) }
  end
  local function run(cmd, opts, wait_ms)
    local ok, job = pcall(vim.system, cmd, opts)
    if not ok then return missing(cmd, job) end
    return job:wait(wait_ms)
  end
  local function start(cmd, opts, cb)
    local done = vim.schedule_wrap(cb)
    local ok, err = pcall(vim.system, cmd, opts or {}, done)
    if not ok then done(missing(cmd, err)) end
  end
  local function run_then(cmd, opts, cb)
    if HEADLESS then return cb(run(cmd, opts)) end
    start(cmd, opts, cb)
  end
  return { run = run, start = start, run_then = run_then, curl = curl, NULL_DEV = IS_WIN and "NUL" or "/dev/null" }
end
local Proc = require("longhand.proc")

-- The C compiler that builds Tree-sitter's parsers. On Linux and macOS any cc
-- on PATH does. On Windows `tree-sitter build` finds Visual Studio by itself
-- (cl.exe need not be on PATH) and tries another compiler only when CC names
-- it; clang from winget's LLVM is of no use alone, having neither C headers
-- nor libraries. So without Visual Studio it is a MinGW gcc: yours, or winget's
-- WinLibs (x64 only). install.ps1 makes the same check.
Platform.WINLIBS = "BrechtSanders.WinLibs.POSIX.UCRT"
Platform.MINGW = (Platform.ARCH == "arm64" and "aarch64" or "x86_64") .. "-w64-"   -- what such a gcc builds for
do
  local msvc, gcc

  -- The bin directory of winget's WinLibs, or nil. winget puts it on the user
  -- PATH, which programs started before that do not see.
  function Platform.winlibs_bin()
    local packages = joinpath(vim.env.LOCALAPPDATA or "", "Microsoft/WinGet/Packages")
    for name in vim.fs.dir(packages) do   -- "<id>_<source>"
      local bin = joinpath(packages, name, "mingw64/bin")
      if vim.startswith(name, Platform.WINLIBS .. "_") and exe(joinpath(bin, "gcc.exe")) then return bin end
    end
  end

  function Platform.has_msvc()
    if msvc == nil then
      msvc = exe("cl")
      local vswhere = joinpath(vim.env["ProgramFiles(x86)"] or "C:/Program Files (x86)",
        "Microsoft Visual Studio/Installer/vswhere.exe")   -- Microsoft's fixed place for it
      if not msvc and exe(vswhere) then
        local found = Proc.run({ vswhere, "-latest", "-products", "*", "-property", "installationPath",
          "-requires", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64" }, { text = true })
        msvc = found.code == 0 and vim.trim(found.stdout) ~= ""
      end
    end
    return msvc
  end

  -- Full path of the gcc to use, or nil. A 32-bit or Cygwin one builds
  -- parsers this Neovim cannot load, so each one is asked what it builds for.
  function Platform.mingw_gcc()
    local bin = not gcc and Platform.winlibs_bin()
    for _, path in ipairs(gcc and {} or { vim.fn.exepath("gcc"), bin and joinpath(bin, "gcc.exe") or "" }) do
      if path ~= "" and vim.startswith(Proc.run({ path, "-dumpmachine" }, { text = true }).stdout, Platform.MINGW) then
        gcc = path
        break
      end
    end
    return gcc
  end

  function Platform.have_cc()
    if IS_WIN then return vim.env.CC ~= nil or Platform.has_msvc() or Platform.mingw_gcc() ~= nil end
    return exe("cc") or exe("gcc") or exe("clang")
  end

  -- The environment while parsers are built; call the function it returns
  -- when done. The tree-sitter CLI keeps a lock directory under
  -- $XDG_CACHE_HOME, so that points into the sandbox; CC names the gcc, where
  -- one is needed and you set none. Builds can overlap: the first one sets
  -- the environment, the last one to finish puts yours back.
  local building, saved = 0, nil
  function Platform.parser_env()
    if building == 0 then
      saved = { XDG_CACHE_HOME = vim.env.XDG_CACHE_HOME, CC = vim.env.CC }
      vim.env.XDG_CACHE_HOME = DIR.xdg
      if IS_WIN and not saved.CC and not Platform.has_msvc() then vim.env.CC = Platform.mingw_gcc() end
    end
    building = building + 1
    return function()
      building = building - 1
      if building == 0 then vim.env.XDG_CACHE_HOME, vim.env.CC = saved.XDG_CACHE_HOME, saved.CC end
    end
  end
end

-- Files: read, write (atomically where a half-written file would hurt), move,
-- remove, links. Section 3 and the editor both use these; a failure raises
-- an error without file:line, which the caller shows (error(msg, 0)).
package.preload["longhand.fs"] = function()
  local function fail(msg) error(msg, 0) end
  local function lexists(p) return uv.fs_lstat(p) ~= nil end
  local function is_dir(p) local st = uv.fs_stat(p); return st ~= nil and st.type == "directory" end
  local function is_link(p) local st = uv.fs_lstat(p); return st ~= nil and st.type == "link" end
  local function norm(s)
    s = tostring(s or "")
    return s:find("\r", 1, true) and (s:gsub("\r\n", "\n")) or s   -- scanning is cheap, rewriting is not
  end
  local function read_file(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
  end
  local function write_file(p, s)
    vim.fn.mkdir(vim.fs.dirname(p), "p")
    local f = io.open(p, "wb")
    if not f then fail("cannot write " .. p) end
    f:write(s)
    f:close()
  end
  -- Replace a file in one step: a crash halfway leaves the old file intact.
  local function write_atomic(p, s)
    local tmp = p .. ".tmp"
    write_file(tmp, s)
    -- A rename within one directory is atomic: readers see the old file or
    -- the new one, never half of each. libuv calls return nil, err on failure.
    local ok, err = uv.fs_rename(tmp, p)
    if not ok then fail("cannot replace " .. p .. ": " .. tostring(err)) end
  end
  -- delete(p, "rf"): recursive and forced, like rm -rf; never follows links.
  local function rm(p) if lexists(p) then vim.fn.delete(p, "rf") end end
  local function mv(a, b)
    local ok, err = uv.fs_rename(a, b)
    if not ok then fail(("cannot move %s to %s: %s"):format(a, b, tostring(err))) end
  end
  local function same_path(a, b)
    a, b = vim.fs.normalize(a or ""), vim.fs.normalize(b or "")
    if IS_WIN then a, b = a:lower(), b:lower() end
    return a == b
  end
  -- A symlink on Unix, a directory junction on Windows (no admin rights needed).
  local function make_link(target, link)
    local ok, err = uv.fs_symlink(target, link, { dir = true, junction = true })
    if not ok then fail(("cannot link %s -> %s: %s"):format(link, target, tostring(err))) end
  end
  local function remove_link(p)
    if not is_link(p) then return end
    -- A Windows junction is removed like an empty directory (rmdir), a Unix
    -- symlink like a file (unlink). Neither touches what the link points to.
    if not (IS_WIN and uv.fs_rmdir(p)) then uv.fs_unlink(p) end
  end
  local function link_points_to(link, target)
    return is_link(link) and same_path(uv.fs_readlink(link), target)
  end
  local function json_read(p)
    local s = read_file(p)
    if not s then return nil end
    local ok, t = pcall(vim.json.decode, s)
    return ok and t or nil
  end
  -- State files (pending.json, candidate.json): never half written.
  local function json_write(p, t) write_atomic(p, vim.json.encode(t)) end
  -- A whole directory tree, for the uninstaller's private copy of Neovim.
  local function copy_tree(src, dst)
    vim.fn.mkdir(dst, "p")
    for name, kind in vim.fs.dir(src) do
      local a, b = joinpath(src, name), joinpath(dst, name)
      if kind == "directory" then copy_tree(a, b) else uv.fs_copyfile(a, b) end
    end
  end
  return {
    lexists = lexists, is_dir = is_dir, is_link = is_link, norm = norm, read_file = read_file,
    write_file = write_file, write_atomic = write_atomic, rm = rm, mv = mv, same_path = same_path,
    make_link = make_link, remove_link = remove_link, link_points_to = link_points_to,
    json_read = json_read, json_write = json_write, copy_tree = copy_tree,
  }
end
local Fs = require("longhand.fs")

-- Marked blocks of init.lua: a "-- @@NAME BEGIN" line and a "-- @@NAME END"
-- line (indented or not), with what Longhand writes for you between them:
-- LOCK (section 0, :Longhand pin), KEYS (section 1a), PLUGINS (section 12,
-- :Longhand add). Code that rewrites a part of init.lua finds it this way.
--   span(text, name)          s, e: text:sub(s, e - 1) is what lies between
--                             the two lines; e is the newline before the END
--                             line. nil when the block is not there.
--   replace(text, name, body) the text with that part replaced by body
--   edit_init(fn)             reads init.lua, writes fn(text) back (atomically,
--                             only if it changed), returns the new text
package.preload["longhand.source"] = function()
  local function span(text, name)
    local b = text:find("\n[ \t]*%-%- @@" .. name .. " BEGIN\n")
    if not b then return nil end
    local s = text:find("\n", b + 1, true) + 1
    local e = text:find("\n[ \t]*%-%- @@" .. name .. " END", s - 1)
    if not e then return nil end
    return s, e
  end
  local function replace(text, name, body)
    local s, e = span(text, name)
    if not s then error("this init.lua has no @@" .. name .. " block", 0) end
    return text:sub(1, s - 1) .. body .. text:sub(e)
  end
  local function edit_init(fn)
    local text = Fs.norm(Fs.read_file(FILE.init) or "")
    local new = fn(text) or text
    if new ~= text then Fs.write_atomic(FILE.init, new) end
    return new
  end
  return { span = span, replace = replace, edit_init = edit_init }
end
local Source = require("longhand.source")

-- ============================================================================
-- 3. Lifecycle — install, uninstall and generations
-- ============================================================================
-- Built only on Neovim's own modules (vim.uv, vim.system, vim.fs, vim.json),
-- so the same code runs under `nvim -l` (no plugins, no UI) and behind the
-- :Longhand subcommands. Everything lives in the LC table and a do-block, which
-- keeps the main chunk well under Lua's limit of 200 local variables.
local LC = { yes = false, started = os.time() }

do
  -- Messages ------------------------------------------------------------------
  local function log_line(line)
    if not LC.log then return end
    local f = io.open(LC.log, "a")
    if f then f:write(line, "\n"); f:close() end
  end
  function LC.say(msg)
    log_line("==> " .. msg)
    -- Script mode has no UI: plain stdout, flushed so the line shows at once.
    if Platform.SCRIPT then Platform.print("==> " .. msg .. "\n"); return end
    -- In the editor these steps block (downloads), so show them right away.
    vim.api.nvim_echo({ { msg } }, true, {})
    if not HEADLESS then vim.cmd.redraw() end
  end
  function LC.warn(msg)
    log_line("!!  " .. msg)
    if Platform.SCRIPT then Platform.print("!!  " .. msg .. "\n") else notify(msg, vim.log.levels.WARN) end
  end
  -- A failure stops the operation; script mode prints it and exits 1, the
  -- editor shows it as an error. error(msg, 0) keeps file:line out of it.
  local function fail(msg) error(msg, 0) end
  LC.fail = fail

  -- One line from stdin; nil at end of input. From a terminal it is read
  -- through the event loop, which keeps running while we wait, so Ctrl+C at a
  -- question still reaches the installer's undo ("Cancel and undo").
  -- io.read would block in C until Enter, and Ctrl+C would only count then.
  -- (libuv opens its own handle on the terminal, so the blocking mode of
  -- stdin, which programs started later inherit, stays as it was.)
  local function read_line()
    if uv.guess_handle(0) ~= "tty" then return io.read("*l") end
    local tty = uv.new_tty(0, true)
    local buf, line, eof = "", nil, false
    tty:read_start(function(_, data)
      if not data then eof = true; return end
      buf = buf .. data
      line = buf:match("^(.-)\r?\n")
    end)
    vim.wait(24 * 3600 * 1000, function() return line ~= nil or eof end, 50)
    tty:read_stop()
    tty:close()
    return line
  end

  -- Ask a yes/no question. --yes takes the default; the editor uses a dialog.
  function LC.ask(question, default_yes)
    if LC.yes then return default_yes end
    if not Platform.SCRIPT then
      return vim.fn.confirm(question, "&Yes\n&No", default_yes and 1 or 2) == 1
    end
    Platform.print(question .. (default_yes and " [Y/n] " or " [y/N] "))
    local reply = read_line()
    if reply == nil or vim.trim(reply) == "" then return default_yes end
    return reply:match("^%s*[yY]") ~= nil
  end

  -- Files: section 2 (longhand.fs) -------------------------------------------------
  local lexists, is_dir, is_link, norm, read_file = Fs.lexists, Fs.is_dir, Fs.is_link, Fs.norm, Fs.read_file
  local write_file, write_atomic, rm, mv, same_path = Fs.write_file, Fs.write_atomic, Fs.rm, Fs.mv, Fs.same_path
  local make_link, remove_link, link_points_to = Fs.make_link, Fs.remove_link, Fs.link_points_to
  local json_read, json_write, copy_tree = Fs.json_read, Fs.json_write, Fs.copy_tree

  -- Processes ---------------------------------------------------------------------
  -- The full environment plus a few overrides, as uv.spawn wants it.
  local function env_list(env)
    local list = {}
    for k, v in pairs(env) do list[#list + 1] = k .. "=" .. v end
    return list
  end
  local function env_with(extra)
    -- environ() returns this process's environment as a { NAME = value } table.
    local env = vim.fn.environ()
    for k, v in pairs(extra or {}) do env[k] = v end
    return env_list(env)
  end
  -- A Neovim exports VIMRUNTIME and VIM, the places of its runtime files, to
  -- the programs it starts, and a Neovim finds its runtime from either.
  -- Longhand's own Neovim, started from one of another release (the installer
  -- on an older one, the editor after a switch), would load that release's
  -- runtime and fail: it gets this environment without them.
  function LC.nvim_env()
    local env = vim.fn.environ()
    env.VIMRUNTIME, env.VIM = nil, nil
    return env
  end
  -- Run a program on this terminal (it can prompt, sudo can ask for a
  -- password) and wait for it, with the environment `env` (a list of
  -- "NAME=value"; nil: this one). Returns the exit code.
  local function run_tty(cmd, args, env)
    local done, code = false, -1
    -- uv.spawn starts the program directly. stdio = { 0, 1, 2 } hands it
    -- our own stdin/stdout/stderr, i.e. the terminal (vim.system would capture
    -- them). The callback receives the exit code; vim.wait turns the event
    -- loop until it has arrived.
    local handle = uv.spawn(cmd, { args = args, stdio = { 0, 1, 2 }, env = env },
      function(c) code, done = c, true end)
    if not handle then return -1 end
    LC.child = handle   -- an install's undo stops it first (see "Cancel and undo")
    vim.wait(24 * 3600 * 1000, function() return done end, 100)
    LC.child = nil
    handle:close()
    return code
  end
  LC.run_tty = run_tty

  -- Run a program out of reach of Ctrl+C and wait for it, saying every
  -- `every` seconds how long it has taken so far. detached = true gives it a
  -- session of its own (Unix) or no console (Windows), so the terminal's
  -- Ctrl+C does not reach it; its output is dropped, as it may have no
  -- terminal to write to. For work that must not be cut short (an undo).
  local function run_shielded(cmd, args, every, label, env)
    local done, code = false, -1
    local handle = uv.spawn(cmd, { args = args, env = env, detached = true }, function(c) code, done = c, true end)
    if not handle then return -1 end
    local start = uv.now()   -- milliseconds, from the event loop's clock
    local shown = 0
    while not vim.wait(1000, function() return done end, 100) do
      local secs = math.floor((uv.now() - start) / 1000)
      if secs - shown >= every then
        shown = secs
        LC.say(("%s (%d:%02d so far)"):format(label, math.floor(secs / 60), secs % 60))
      end
    end
    handle:close()
    return code
  end

  -- History -------------------------------------------------------------------------
  function LC.history(action, detail)
    Platform.record("history.tsv", os.date("%Y-%m-%d %H:%M"), action, detail or "")
  end

  -- Versions ------------------------------------------------------------------------
  local function parse_tag(tag)
    local a, b, c = tostring(tag or ""):match("^v?(%d+)%.(%d+)%.(%d+)$")
    if a then return { tonumber(a), tonumber(b), tonumber(c) } end
  end
  function LC.running_tag()
    local v = vim.version()
    return ("v%d.%d.%d"):format(v.major, v.minor, v.patch)
  end
  LC.parse_tag = parse_tag

  -- Neovim builds under DIR.opt -------------------------------------------------------
  local function nvim_asset()
    if OS == "linux" then return Platform.ARCH == "arm64" and "nvim-linux-arm64.tar.gz" or "nvim-linux-x86_64.tar.gz" end
    if OS == "mac" then return Platform.ARCH == "arm64" and "nvim-macos-arm64.tar.gz" or "nvim-macos-x86_64.tar.gz" end
    return Platform.ARCH == "arm64" and "nvim-win-arm64.zip" or "nvim-win64.zip"
  end
  local function build_dir(tag) return joinpath(DIR.opt, "nvim-" .. tag) end
  local function build_exe(dir) return joinpath(dir, "bin", "nvim" .. Platform.EXE) end
  local function current_link() return joinpath(DIR.opt, "current") end
  function LC.current_exe() return build_exe(current_link()) end
  LC.build_dir, LC.build_exe = build_dir, build_exe

  -- Does this binary run, and is it the version we expect?
  -- `--version` works without the runtime files, so those are looked for too:
  -- before 2.3.2 an uninstall on Windows could leave a build of bin/ alone.
  local function build_works(dir, tag)
    local bin = build_exe(dir)
    if vim.fn.executable(bin) ~= 1 or not uv.fs_stat(joinpath(dir, "share/nvim/runtime/filetype.lua")) then return false end
    local r = Proc.run({ bin, "--clean", "--headless", "--version" },
      { text = true, env = { NVIM_APPNAME = "longhand-probe" } })
    local v = (r.stdout or ""):match("NVIM (v%d+%.%d+%.%d+)")
    rm(Platform.nvim_dirs("longhand-probe").state)   -- every Neovim start leaves an empty log directory
    return r.code == 0 and (tag == nil or v == tag)
  end

  -- Delete a build, all of it or nothing. Windows does not delete a program
  -- that runs, so nvim.exe goes first: while it cannot, the rest stays too.
  -- wait_ms: how long to let a Neovim that is closing finish. False: still there.
  local function remove_build(dir, wait_ms)
    local bin = build_exe(dir)
    local gone = vim.wait(wait_ms or 0, function()
      uv.fs_unlink(bin)
      return not lexists(bin)
    end, 100)
    if gone then rm(dir) end
    return gone and not lexists(dir)
  end

  -- Download a release into DIR.opt/nvim-<tag>. It is unpacked beside the
  -- final place and tested there first, so a failed download changes nothing.
  -- LC.archive (install --archive FILE) is the release archive install.sh /
  -- install.ps1 already downloaded to start this installer: it is used instead
  -- of a second download, and left in place, because the script owns it. A
  -- wrong archive is still caught: the version check below rejects it.
  function LC.fetch_neovim(tag)
    local dest = build_dir(tag)
    if build_works(dest, tag) then return dest end
    local asset = nvim_asset()
    local url = ("%s/%s/%s"):format(SETTINGS.neovim_releases, tag, asset)
    local tmp, file = joinpath(DIR.opt, ".incoming-" .. tag), joinpath(DIR.opt, asset)
    local own = not (LC.archive and uv.fs_stat(LC.archive))   -- false: unpack the script's archive
    rm(tmp)
    vim.fn.mkdir(tmp, "p")
    if own then
      LC.say(("Downloading Neovim %s (%s); given up after 20 s without data …"):format(tag, asset))
      local r = Proc.run(Proc.curl("-o", file, url), { text = true })
      if r.code ~= 0 then
        rm(tmp); os.remove(file)
        fail("download failed: " .. url .. "\n    " .. vim.trim(r.stderr or "") .. "\n    " .. Platform.NET_HINT)
      end
    else
      file = LC.archive
      LC.say(("Unpacking Neovim %s from %s …"):format(tag, file))
    end
    local r = Proc.run({ "tar", "-xf", file, "-C", tmp, "--strip-components=1" }, { text = true })
    if own then os.remove(file) end
    if r.code ~= 0 then rm(tmp); fail("unpacking " .. asset .. " failed: " .. vim.trim(r.stderr or "")) end
    if OS == "mac" then Proc.run({ "xattr", "-cr", tmp }) end   -- Gatekeeper's quarantine flag
    if not build_works(tmp, tag) then rm(tmp); fail("the downloaded Neovim " .. tag .. " does not run here") end
    if lexists(dest) and not remove_build(dest) then
      rm(tmp)
      fail(("%s is damaged, and a running Neovim keeps it from being replaced; close every Neovim and try again"):format(dest))
    end
    mv(tmp, dest)
    return dest
  end

  -- Point DIR.opt/current at a build. The command entry follows the link,
  -- so switching versions never touches PATH again.
  function LC.set_current(tag)
    local link = current_link()
    if lexists(link) and not is_link(link) then fail(link .. " exists and is not a link") end
    remove_link(link)
    make_link(build_dir(tag), link)
  end
  -- Make a Neovim already fetched the current one. Parsers are compiled
  -- against one Neovim's ABI, so a different one leaves them to be rebuilt.
  function LC.use_neovim(tag)
    local before = LC.current_tag()
    LC.set_current(tag)
    if before ~= tag then LC.mark_pending("parsers") end
  end
  function LC.current_tag()
    local target = uv.fs_readlink(current_link())
    return target and vim.fs.basename(vim.fs.normalize(target)):match("^nvim%-(v[%d.]+)$") or nil
  end

  -- Keep one generation on disk: remove every build except the ones named.
  function LC.prune_builds(keep)
    if not is_dir(DIR.opt) then return end
    for name in vim.fs.dir(DIR.opt) do
      local tag = name:match("^nvim%-(v[%d.]+)$")
      if (tag and not keep[tag]) or name:match("^%.incoming") then remove_build(joinpath(DIR.opt, name)) end
    end
  end

  -- Order for table.sort: is version tag x older than y? (vX.Y.Z, by number)
  local function older_tag(x, y)
    local a, b = parse_tag(x), parse_tag(y)
    for i = 1, 3 do if a[i] ~= b[i] then return a[i] < b[i] end end
    return false
  end

  -- The tags of a git repository, without cloning it (and without the GitHub
  -- API's rate limit). It never waits long:
  --   * a stalled connection: git itself gives up after 15 s at under 1 KB/s
  --     (http.lowSpeedLimit / http.lowSpeedTime);
  --   * anything else (no answer while connecting): after 20 s the whole
  --     process group is killed. git runs its HTTP helper as a child that
  --     holds the output pipes, so killing git alone would leave us waiting
  --     for them; detach = true gives git its own group to kill (Unix).
  --   * no password prompt (GIT_TERMINAL_PROMPT=0), which a missing
  --     repository would otherwise show.
  -- LC.ls_remote starts it and returns at once; on_done(out, err) runs once,
  -- from libuv (no editor API there: vim.schedule first). The function it
  -- returns stops it; on_done is then not called.
  function LC.ls_remote(url, on_done)
    local finished, job = false, nil
    local timer = uv.new_timer()
    local function finish(out, err)
      if finished then return end
      finished = true
      timer:stop(); timer:close()
      if on_done then on_done(out, err) end
    end
    local function kill()
      if job and not (not IS_WIN and pcall(uv.kill, -job.pid, "sigkill")) then pcall(job.kill, job, "sigkill") end
    end
    job = vim.system({ "git", "-c", "http.lowSpeedLimit=1000", "-c", "http.lowSpeedTime=15",
      "ls-remote", "--tags", "--refs", url },
      -- LC_ALL = "C": git's errors in English, which LC.cause reads.
      { text = true, detach = not IS_WIN, env = { GIT_TERMINAL_PROMPT = "0", LC_ALL = "C" } },
      function(r)
        if r.code == 0 then return finish(r.stdout or "") end
        finish(nil, ("cannot list the tags of %s: %s\n    %s"):format(url, vim.trim(r.stderr or ""), Platform.NET_HINT))
      end)
    timer:start(20000, 0, function()
      kill(); finish(nil, ("no answer in 20 s from %s\n    %s"):format(url, Platform.NET_HINT))
    end)
    return function() on_done = nil; kill(); finish() end
  end
  local function ls_remote_tags(url)
    local out, err
    LC.abort = LC.ls_remote(url, function(o, e) out, err = o, e end)   -- Ctrl+C: see "Cancel and undo"
    vim.wait(25000, function() return out ~= nil or err ~= nil end, 50)
    LC.abort = nil
    if not out then fail(err or ("no answer from " .. url)) end
    return out
  end

  -- What went wrong, out of a whole error, for where there is room for a line:
  -- the reason curl or git gives, without the address (it can fill the line),
  -- else the error's first line.
  function LC.cause(err)
    return err:match(".*curl: %(%d+%) ([^\n]+)") or err:match("unable to access '[^\n]-': ([^\n]+)")
      or err:match("fatal: ([^\n]+)") or err:match("^[^\n]*")
  end

  -- The vX.Y.Z tags in ls-remote's output, oldest first.
  function LC.version_tags(out)
    local tags = {}
    for tag in out:gmatch("refs/tags/(v%d+%.%d+%.%d+)\n") do tags[#tags + 1] = tag end
    table.sort(tags, older_tag)
    return tags
  end

  -- Release tags >= 0.13, newest last: the oldest the editor runs on (see the
  -- version check at the top), the floor of :Longhand update-unsafe.
  function LC.release_tags()
    local out = ls_remote_tags(SETTINGS.github .. "/neovim/neovim")
    local tags = {}
    for tag in out:gmatch("refs/tags/(v%d+%.%d+%.%d+)\n") do
      local v = parse_tag(tag)
      if v[1] > 0 or v[2] >= 13 then tags[#tags + 1] = tag end
    end
    table.sort(tags, older_tag)
    return tags
  end

  -- The LOCK block ---------------------------------------------------------------------
  local function lock_span(text) return Source.span(text, "LOCK") end
  -- Read the LOCK of any init.lua without running the rest of it.
  function LC.lock_from_text(text)
    text = norm(text)
    local s, e = lock_span(text)
    if not s then return nil end
    -- The LOCK block is Lua (`local LOCK = { ... }`), so Lua reads it:
    -- loadstring compiles the text to a function without running it, and
    -- setfenv(chunk, {}) gives that function an empty global table, so the
    -- block can build a table but cannot call anything (no os, no io, no vim).
    local chunk = loadstring(text:sub(s, e - 1) .. "\nreturn LOCK", "=LOCK")
    if not chunk then return nil end
    setfenv(chunk, {})
    local ok, t = pcall(chunk)
    return ok and type(t) == "table" and t or nil
  end
  -- Deterministic text: sorted keys, one entry per line, so a diff between
  -- two generations shows exactly what moved.
  function LC.lock_render(lk)
    local L = { "local LOCK = {" }
    if lk.release then L[#L + 1] = ("  release = %q,"):format(lk.release) end
    L[#L + 1] = ("  pinned = %q,"):format(lk.pinned or "")
    L[#L + 1] = ("  neovim = %q,"):format(lk.neovim)
    local function block(name, tbl, fmt)
      local keys = vim.tbl_keys(tbl or {})
      table.sort(keys)
      if #keys == 0 then L[#L + 1] = "  " .. name .. " = {},"; return end
      L[#L + 1] = "  " .. name .. " = {"
      for _, k in ipairs(keys) do L[#L + 1] = fmt(k, tbl[k]) end
      L[#L + 1] = "  },"
    end
    block("plugins", lk.plugins, function(k, p)
      return ("    [%q] = { branch = %q, commit = %q },"):format(k, p.branch, p.commit)
    end)
    L[#L + 1] = "}"
    return table.concat(L, "\n")
  end
  function LC.lock_replace(text, lk)
    return Source.replace(norm(text), "LOCK", LC.lock_render(lk))
  end

  -- Generations -----------------------------------------------------------------------
  -- One complete init.lua per pinned state, named by time and Neovim version.
  -- records/generation names the one in effect.
  local function gen_path(name) return joinpath(DIR.gens, name) end
  function LC.gen_list()
    local t = {}
    if is_dir(DIR.gens) then
      for name, kind in vim.fs.dir(DIR.gens) do
        if kind == "file" and name:match("%.lua$") then t[#t + 1] = name end
      end
    end
    table.sort(t)
    return t
  end
  function LC.gen_text(name) local s = read_file(gen_path(name)); return s and norm(s) or nil end
  function LC.gen_current()
    local name = vim.trim(read_file(joinpath(DIR.records, "generation")) or "")
    if name ~= "" and lexists(gen_path(name)) then return name end
    local all = LC.gen_list()
    return all[#all]
  end
  -- A text without the time it was pinned: two pins of the same state differ
  -- only there.
  local function state_of(text)
    text = norm(text)
    local a, b = text:find('\n  pinned = "[^"\n]*",\n')
    return a and text:sub(1, a) .. text:sub(b + 1) or text
  end
  -- The generation with this text; `loose`: or this state.
  local function gen_find(text, loose)
    local want = loose and state_of(text) or text
    for _, name in ipairs(LC.gen_list()) do
      local t = LC.gen_text(name)
      if t and (loose and state_of(t) or t) == want then return name end
    end
  end
  -- Store a text as a generation (or find the identical one) and make it current.
  function LC.gen_add(text)
    text = norm(text)
    local name = gen_find(text)
    if not name then
      local lk = LC.lock_from_text(text) or {}
      name = ("%s_nvim-%s.lua"):format(os.date("%Y%m%d-%H%M%S"), lk.neovim or "unknown")
      write_atomic(gen_path(name), text)   -- never half a generation, even after Ctrl+C
    end
    write_atomic(joinpath(DIR.records, "generation"), name .. "\n")
    return name
  end

  -- Keep generations/ and rejected/ to SETTINGS.keep_generations files each.
  -- Never removed: the generation in effect and the one before it. Files that
  -- differ only in when they were pinned are one state: one of those two is
  -- kept, else the newest. Called
  -- last, after everything else is written, so an interruption can only leave
  -- files over. Returns a line for the user when something was removed.
  local KEEP = SETTINGS.keep_generations
  if KEEP ~= false and not (type(KEEP) == "number" and KEEP >= 1 and KEEP % 1 == 0) then
    Platform.settings_problem(("SETTINGS.keep_generations = %s: use a whole number from 1, or false; keeping every generation.")
      :format(vim.inspect(KEEP)))
    KEEP = false
  end
  LC.KEEP = KEEP
  -- The init.lua files set aside in rejected/, oldest first.
  function LC.set_aside()
    local t = {}
    for name in vim.fs.dir(DIR.rejected) do
      if name:match("^init%.lua%.%d+%-%d+$") then t[#t + 1] = name end
    end
    table.sort(t)
    return t
  end
  local function tidy()
    local removed = { 0, 0 }
    local function remove(i, p) if os.remove(p) then removed[i] = removed[i] + 1 end end
    -- Leftovers of a write cut short; a minute old, so not another Nvim's.
    for _, d in ipairs({ DIR.gens, DIR.rejected }) do
      for name in vim.fs.dir(d) do
        local p = joinpath(d, name)
        local st = name:match("%.tmp$") and uv.fs_stat(p)
        if st and st.mtime.sec < os.time() - 60 then os.remove(p) end
      end
    end
    local gens, protect = LC.gen_list(), {}
    local cur = LC.gen_current()
    for i, name in ipairs(gens) do
      if name == cur then protect[name], protect[gens[i - 1] or name] = true, true end
    end
    -- Each file is read once and its state becomes a table key: equal states meet there, nothing is
    -- compared pair by pair. Newest first: a state already kept makes its
    -- copies go, then KEEP states stay. Set-aside files come second, so one
    -- equal to a kept generation goes too: :Longhand switch brings it back.
    local seen = {}
    local function prune(dir, names, keep, i)
      local state, left = {}, KEEP
      for _, name in ipairs(names) do
        local text = read_file(joinpath(dir, name))
        state[name] = text and state_of(text) or name
        if keep[name] then seen[state[name]] = true end
      end
      for k = #names, 1, -1 do
        local name = names[k]
        if keep[name] then
          left = left - 1
        elseif seen[state[name]] or left <= 0 then
          remove(i, joinpath(dir, name))
        else
          seen[state[name]], left = true, left - 1
        end
      end
    end
    prune(DIR.gens, gens, protect, 1)
    prune(DIR.rejected, LC.set_aside(), {}, 2)
    local what = {}
    for i, unit in ipairs({ { "old generation", "old generations" }, { "set-aside file", "set-aside files" } }) do
      if removed[i] > 0 then what[#what + 1] = ("%d %s"):format(removed[i], unit[removed[i] == 1 and 1 or 2]) end
    end
    if #what == 0 then return end
    LC.history("tidy", table.concat(what, ", "))
    return ("Removed %s."):format(table.concat(what, " and "))
  end
  -- Tidying never makes the operation before it fail: what is not removed
  -- now is removed next time.
  function LC.tidy()
    if not KEEP then return end
    local ok, line = pcall(tidy)
    return ok and line or nil
  end
  LC.gen_find, LC.gen_path = gen_find, gen_path

  -- The candidate being tried (records/candidate.json) and the work left for
  -- a later start (records/pending.json: parsers to rebuild). Everything
  -- reads and writes them through these.
  function LC.candidate() return json_read(FILE.candidate) end
  function LC.has_candidate() return lexists(FILE.candidate) end   -- even if unreadable
  function LC.set_candidate(t) json_write(FILE.candidate, t) end
  function LC.drop_candidate() os.remove(FILE.candidate) end
  function LC.pending() return json_read(FILE.pending) or {} end
  function LC.mark_pending(key)
    local p = LC.pending()
    p[key] = true
    json_write(FILE.pending, p)
  end
  function LC.clear_pending(key)
    local p = LC.pending()
    p[key] = nil
    if next(p) then json_write(FILE.pending, p) else os.remove(FILE.pending) end
  end

  -- The state of the generations. These read lazy.nvim's view of the plugins,
  -- so they mean something in the editor (headless included) only; the
  -- terminal commands (install, update, uninstall) do not call them.
  --
  -- lazy.nvim rewrites its lockfile only after its own operations (install,
  -- update, clean, ...). Right after you delete a plugin's spec, the file still
  -- names that plugin, and a :Longhand pin reading it would write the deleted plugin
  -- back into the LOCK. So rewrite the file first from the live truth:
  -- lazy.manage.lock.update() (a lazy.nvim internal) records every plugin that is
  -- declared now and installed, at the commit actually checked out.
  function LC.refresh_lockfile()
    local ok, lock = pcall(require, "lazy.manage.lock")   -- pcall: lazy may be missing
    if ok then pcall(lock.update) end
  end

  -- Plugin directories still on disk but no longer declared. lazy.nvim lists
  -- them in Config.to_clean when it reads the specs; :Longhand sync deletes them.
  function LC.undeclared_plugins()
    local ok, cfg = pcall(require, "lazy.core.config")
    return ok and #(cfg.to_clean or {}) or 0
  end

  -- What is running right now, in LOCK form. A generation is init.lua, the
  -- Neovim release and the plugin commits; language tools (servers,
  -- formatters, debuggers) are not part of it: they are installed at their
  -- latest version the first time a language is opened.
  function LC.live_lock()
    LC.refresh_lockfile()   -- see above: never trust a stale lockfile
    return {
      pinned = os.date("%Y-%m-%d %H:%M"),
      neovim = LC.running_tag(),
      plugins = json_read(FILE.lockfile) or {},
    }
  end

  -- :Longhand pin, once the command has checked it may: the live state is
  -- written into init.lua's LOCK and stored as a generation.
  function LC.pin()
    local lk = LC.live_lock()
    local text = Source.edit_init(function(file)
      -- The release this file is based on does not change by pinning.
      lk.release = (LC.lock_from_text(file) or {}).release
      return LC.lock_replace(file, lk)
    end)
    local name = LC.gen_add(text)
    LC.drop_candidate()
    LC.prune_builds({ [lk.neovim] = true })
    -- Directories of plugins no longer declared (a deleted spec, debug = false)
    -- are not part of what was just pinned: remove them now, as :Longhand sync
    -- would, or the state would still read "unpinned" right after this pin.
    if LC.undeclared_plugins() > 0 then pcall(function() require("lazy.manage").clean({ wait = true, show = false }) end) end
    LC.history("pin", name)
    LOCK = lk   -- this session now agrees with the file
    return name, lk, LC.tidy()
  end

  -- Where :Longhand rollback goes: the generation a candidate started from,
  -- else the one in effect. The second value tells whether a candidate is
  -- being dropped.
  function LC.rollback_target()
    local cand = LC.candidate()
    return cand and cand.base or LC.gen_current(), cand ~= nil
  end

  -- `git -C dir args…`, its output lines; nil when git fails (e.g. a commit that
  -- is not in the local history).
  function LC.git_lines(dir, args)
    local r = Proc.run(vim.list_extend({ "git", "-C", dir }, args), { text = true })
    if r.code ~= 0 then return nil end
    return vim.split(vim.trim(r.stdout), "\n", { trimempty = true })
  end

  LC.DIFF_SUBJECTS = 6   -- commit subjects shown per plugin

  -- A plugin's directory: from lazy.nvim's spec, else its default place.
  function LC.plugin_dir(name)
    local ok, cfg = pcall(require, "lazy.core.config")
    local p = ok and cfg.plugins[name]
    return p and p.dir or joinpath(DIR.data, "lazy", name)
  end

  -- How one plugin moved from commit `old` to `new`: a summary, then the
  -- subjects of the newest commits (or of those undone, when it went back).
  function LC.plugin_moves(name, old, new)
    local dir = LC.plugin_dir(name)
    local function count(range)
      local out = LC.git_lines(dir, { "rev-list", "--count", range })
      return out and tonumber(out[1])
    end
    local fwd, back = count(old .. ".." .. new), count(new .. ".." .. old)
    if not fwd or not back then return "history not available locally", {} end
    local range = fwd > 0 and (old .. ".." .. new) or (new .. ".." .. old)
    local subjects = LC.git_lines(dir, { "log", "--format=%h %s", "-n", tostring(LC.DIFF_SUBJECTS), range }) or {}
    local total = fwd > 0 and fwd or back
    if total > #subjects then subjects[#subjects + 1] = ("… %d more"):format(total - #subjects) end
    local what = fwd > 0 and ("%d new commit%s"):format(fwd, fwd == 1 and "" or "s")
      or ("%d commit%s back"):format(back, back == 1 and "" or "s")
    if fwd > 0 and back > 0 then what = what .. (", %d dropped (history rewritten)"):format(back) end
    return what, subjects
  end

  -- :Longhand export, once the command has settled the directory and any
  -- overwrite: generation `gen` as dir/init.lua, with every generation under
  -- dir/generations when with_history. The bootstrap scripts kept at install
  -- time go along, so the other machine needs no Neovim beforehand; returns
  -- the names of those copied.
  function LC.export(dir, gen, with_history)
    write_file(joinpath(dir, "init.lua"), LC.gen_text(gen))
    if with_history then
      for _, name in ipairs(LC.gen_list()) do write_file(joinpath(dir, "generations", name), LC.gen_text(name)) end
    end
    local scripts = {}
    for _, name in ipairs(LC.SCRIPTS) do
      local text = read_file(joinpath(DIR.boot, name))
      if text then write_file(joinpath(dir, name), text); scripts[#scripts + 1] = name end
    end
    LC.history("export", gen .. " → " .. dir)
    return scripts
  end

  -- Plugins `name` depends on, directly or not, as declared in its spec
  -- (lazy.nvim keeps `dependencies` as a list of plugin names).
  function LC.plugin_deps(name, out)
    out = out or {}
    local ok, cfg = pcall(require, "lazy.core.config")
    local p = ok and cfg.plugins[name]
    for _, dep in ipairs(p and p.dependencies or {}) do
      if not out[dep] then out[dep] = true; LC.plugin_deps(dep, out) end
    end
    return out
  end

  -- Find everything newer, without changing anything, and call back with a
  -- list of items: { kind = "neovim" | "plugin", name, detail, … }. tags:
  -- Neovim's release tags, oldest first (the command keeps them cached).
  -- Plugins: lazy.nvim's check fetches each repository and records in
  -- plugin._.updates where an update would move it (from/to commits).
  function LC.check_updates(tags, cb)
    local Provision = require("longhand.provision")   -- section 9, loaded by now
    local items, problems = {}, {}
    local newest = tags[#tags]
    local cur, new = LC.parse_tag(LOCK.neovim), newest and LC.parse_tag(newest)
    if new and cur and (new[1] > cur[1] or (new[1] == cur[1] and (new[2] > cur[2] or (new[2] == cur[2] and new[3] > cur[3])))) then
      local minor = new[1] ~= cur[1] or new[2] ~= cur[2]
      items[#items + 1] = { kind = "neovim", name = "Neovim", tag = newest,
        detail = ("%s → %s%s"):format(LOCK.neovim, newest, minor and "   (new minor version: plugins not yet proven on it)" or "") }
    end
    local jobs = {}
    jobs[#jobs + 1] = function(done)
      local ok_lazy, manage = pcall(require, "lazy.manage")
      if not ok_lazy then return done(false, "lazy.nvim is not available") end
      manage.check({ show = false }):wait(Provision.main(function()
        local cfg = require("lazy.core.config")
        local names = vim.tbl_keys(cfg.plugins)
        table.sort(names)
        for _, name in ipairs(names) do
          local p = cfg.plugins[name]
          local up = p._.updates
          if up and up.from and up.to and up.from.commit ~= up.to.commit then
            local n = LC.git_lines(p.dir, { "rev-list", "--count", up.from.commit .. ".." .. up.to.commit })
            n = n and tonumber(n[1])
            items[#items + 1] = { kind = "plugin", name = name,
              detail = n and ("%d new commit%s"):format(n, n == 1 and "" or "s") or "new commits" }
          end
        end
        done(true)
      end))
    end
    Provision.all(jobs, function(results)
      for _, r in ipairs(results) do if not r.ok and r.why then problems[#problems + 1] = r.why end end
      -- Neovim first, then plugins sorted by name.
      local order = { neovim = 1, plugin = 2 }
      table.sort(items, function(a, b)
        if a.kind ~= b.kind then return order[a.kind] < order[b.kind] end
        return a.name < b.name
      end)
      cb(items, problems)
    end)
  end

  -- Make the chosen items a candidate: the Neovim build (if chosen) goes in
  -- place, then the chosen plugins are updated. Parsers follow
  -- nvim-treesitter, whose plugin decides their versions. Calls back with the
  -- problems met (none: an empty list); an error before the work starts is
  -- raised, for the command to report.
  function LC.apply_updates(chosen, scope, cb)
    local Provision = require("longhand.provision")   -- section 9, loaded by now
    do
      local base = LC.gen_current() or LC.fail("no generation stored yet; :Longhand pin first")
      local tag, plugins, parsers = LOCK.neovim, {}, false
      for _, it in ipairs(chosen) do
        if it.kind == "neovim" then tag = it.tag
        else
          plugins[#plugins + 1] = it.name
          if it.name == "nvim-treesitter" then parsers = true end
        end
      end
      if tag ~= LC.current_tag() then
        LC.fetch_neovim(tag)
        LC.use_neovim(tag)
      end
      LC.set_candidate({ base = base, prev = LOCK.neovim, new = tag, scope = scope, count = #chosen })
      local names = vim.tbl_map(function(it) return it.kind == "neovim" and ("nvim " .. it.tag) or it.name end, chosen)
      LC.history("update", ("%s (candidate)"):format(table.concat(names, ", ")))

      local jobs = {}
      if #plugins > 0 then
        jobs[#jobs + 1] = function(cb)
          -- show = false: no :Lazy window; only the named plugins are updated.
          require("lazy.manage").update({ show = false, plugins = plugins }):wait(function() cb(true) end)
        end
      end
      local ok_ts, nts = pcall(require, "nvim-treesitter")
      if parsers and ok_ts and #nts.get_installed("parsers") > 0 then
        jobs[#jobs + 1] = function(cb)
          local restore_env = Platform.parser_env()
          -- nvim-treesitter's update returns a task; :await(cb) calls back when
          -- it ends (err is nil on success).
          nts.update():await(Provision.main(function(e)
            restore_env()
            cb(not e, e and ("parsers: " .. tostring(e)) or nil)
          end))
        end
      end
      notify(("Updating %d item(s) …"):format(#chosen))
      Provision.busy("update", true)
      Provision.all(jobs, function(results)
        Provision.busy("update", false)
        local problems = {}
        for _, r in ipairs(results) do if not r.ok and r.why then problems[#problems + 1] = r.why end end
        cb(problems)
      end)
    end
  end

  -- How many plugins are not checked out at the LOCK's commit (or are
  -- missing, or not in it).
  function LC.plugins_moved()
    LC.refresh_lockfile()   -- compare what is declared and checked out, not a stale file
    local lf, moved = json_read(FILE.lockfile) or {}, 0
    for name, p in pairs(lf) do
      if not LOCK.plugins[name] or LOCK.plugins[name].commit ~= p.commit then moved = moved + 1 end
    end
    for name in pairs(LOCK.plugins) do if not lf[name] then moved = moved + 1 end end
    return moved
  end

  -- After a change of release or of Neovim: how many plugins its sync has not
  -- brought to the LOCK (0: none, or nothing changed). A release tried as a
  -- candidate, or a switch (no candidate, parsers to rebuild); update-unsafe's
  -- candidate is left out: its plugins are away from the LOCK until the pin.
  function LC.sync_due()
    local cand = LC.candidate()
    local changed = cand and cand.scope == "release" or not cand and LC.pending().parsers
    return changed and LC.plugins_moved() or 0
  end

  -- "pinned", "modified" or "candidate", with the reasons.
  function LC.generation_state()
    local cand = LC.candidate()
    if cand then
      -- scope: "release" (:Longhand update), or from :Longhand update-unsafe "all" (--all),
      -- "selected" (chosen in the checklist), "neovim" (vX.Y.Z).
      if cand.scope == "release" then
        return "candidate", { ("trying release %s (was %s); %s"):format(cand.to or "?", cand.from or "unknown",
          ({ clean = "you had no changes of your own", merged = "your changes to init.lua are merged in",
            replace = "your changes to init.lua were replaced" })[cand.how] or "") }
      end
      local nvim = cand.new ~= cand.prev and (", Neovim %s → %s"):format(cand.prev or "?", cand.new or "?") or ""
      return "candidate", { cand.scope == "neovim" and ("trying Neovim %s; was %s"):format(cand.new or "?", cand.prev or "?")
        or ("trying %s update(s)%s"):format(cand.scope == "all" and ("all " .. (cand.count or "")) or (cand.count or "?") .. " selected", nvim) }
    end
    local why = {}
    local gen = LC.gen_current()
    if not gen then
      why[#why + 1] = "no generation stored yet (install with `nvim -l init.lua install`, or :Longhand pin)"
    elseif LC.gen_text(gen) ~= norm(read_file(FILE.init)) then
      why[#why + 1] = "init.lua was edited since generation " .. gen
    end
    if LC.running_tag() ~= LOCK.neovim then
      why[#why + 1] = ("running Neovim %s, the LOCK says %s"):format(LC.running_tag(), LOCK.neovim)
    end
    local moved = LC.plugins_moved()
    if moved > 0 then why[#why + 1] = moved .. " plugin(s) differ from the LOCK" end
    local stale = LC.undeclared_plugins()
    if stale > 0 then why[#why + 1] = stale .. " plugin directory(ies) no longer declared (:Longhand sync removes them)" end
    return #why == 0 and "pinned" or "modified", why
  end

  -- Set an unpinned init.lua aside before replacing it.
  local function keep_rejected(text, quiet)
    -- A state a generation holds is not set aside: :Longhand switch brings it back.
    if not text or gen_find(norm(text), KEEP) then return end
    local p = joinpath(DIR.rejected, "init.lua." .. os.date("%Y%m%d-%H%M%S"))
    write_atomic(p, text)
    if not quiet then LC.warn("Your unpinned init.lua was set aside as " .. p) end
    return p
  end

  -- Make a stored generation the live one: its Neovim, its init.lua, its
  -- plugin lock. Plugins and parsers are then brought in line by
  -- :Longhand sync, which must run under the new Neovim and the new file.
  function LC.switch(name)
    local text = LC.gen_text(name) or fail("no such generation: " .. tostring(name))
    local lk = LC.lock_from_text(text) or fail(name .. " has no readable LOCK")
    -- A release being tried wrote init.lua itself (LC.release_update); what
    -- the user had before it is the generation it started from.
    local cand = LC.candidate()
    local aside = not (cand and cand.scope == "release") and keep_rejected(read_file(FILE.init), true) or nil
    LC.fetch_neovim(lk.neovim)
    LC.use_neovim(lk.neovim)
    write_atomic(FILE.init, text)
    json_write(FILE.lockfile, lk.plugins)
    write_atomic(joinpath(DIR.records, "generation"), name .. "\n")
    LC.drop_candidate()
    -- The Neovim running this code keeps its build until the next pin or
    -- switch: deleting a live runtime pulls the floor from under it.
    LC.prune_builds({ [lk.neovim] = true, [LC.running_tag()] = true })
    return lk, aside   -- where the unpinned init.lua went, if anywhere: the caller says so
  end

  -- Run :Longhand sync with the live Neovim on this terminal (installer, import).
  -- shielded: as part of an undo, out of reach of Ctrl+C, with a line
  -- every 15 seconds instead of the sync's own output, so a long wait never
  -- looks like a hang.
  function LC.sync_here(shielded)
    local args = { "--headless", "+Longhand sync", "+qa" }
    if shielded then
      LC.say("Restoring the previous generation's plugins and parsers. This can take a few")
      LC.say("minutes; please wait. Ctrl+C is ignored until it is done.")
      if run_shielded(LC.current_exe(), args, 15, "Still restoring …", env_list(LC.nvim_env())) ~= 0 then
        LC.warn("The restore reported problems; start nvim and run :Longhand sync.")
      end
      return
    end
    LC.say("Bringing plugins in line with the LOCK (first time: a few minutes; 5 at most per plugin) …")
    local code = run_tty(LC.current_exe(), args, env_list(LC.nvim_env()))
    Platform.print("\n")
    if code ~= 0 then LC.warn("Sync reported problems; start nvim and run :Longhand doctor.") end
  end

  -- System prerequisites (installer) ------------------------------------------------------
  local function python() return exe("python3") and "python3" or (exe("python") and "python") or nil end
  local function have_venv()
    local py = python()
    return py ~= nil and Proc.run({ py, "-c", "import ensurepip, venv" }).code == 0
  end

  local function check_system(pending)
    local items = {
      { "git", function() return exe("git") end, true, apt = "git", win = "Git.Git", mac = true },
      { "curl", function() return exe("curl") end, true, apt = "curl" },
      { "tar", function() return exe("tar") end, true, apt = "tar" },
      { "unzip", function() return IS_WIN or exe("unzip") end, false, apt = "unzip" },
      { "a C compiler", Platform.have_cc, false, apt = "build-essential", mac = true,
        win = Platform.ARCH == "x64" and Platform.WINLIBS or nil },
      { "python3 with venv", have_venv, false, apt = python() and "python3-venv" or "python3 python3-venv",
        win = "Python.Python.3.12" },
    }
    if OS == "linux" and vim.env.WAYLAND_DISPLAY and not exe("wl-copy") then
      items[#items + 1] = { "wl-clipboard", function() return exe("wl-copy") end, false, apt = "wl-clipboard" }
    elseif OS == "linux" and vim.env.DISPLAY and not (exe("xclip") or exe("xsel")) then
      items[#items + 1] = { "xclip", function() return exe("xclip") or exe("xsel") end, false, apt = "xclip" }
    end
    local missing = {}
    for _, it in ipairs(items) do if not it[2]() then missing[#missing + 1] = it end end
    if #missing == 0 then return end
    LC.say("Missing: " .. table.concat(vim.tbl_map(function(it) return it[1] end, missing), ", "))

    if OS == "linux" and exe("apt-get") then
      local pkgs = table.concat(vim.tbl_map(function(it) return it.apt end, missing), " ")
      local sudo = (uv.getuid and uv.getuid() == 0) and "" or "sudo "
      local cmd = ("%sapt-get -o DPkg::Lock::Timeout=600 update && %sapt-get -o DPkg::Lock::Timeout=600 install -y %s")
        :format(sudo, sudo, pkgs)
      LC.say("Proposed: " .. cmd)
      if LC.ask("Run it now?", true) then
        os.execute(cmd)
        for _, it in ipairs(missing) do
          if it[2]() then pending[#pending + 1] = { "system-packages.tsv", OS, it.apt, cmd } end
        end
      end
    elseif OS == "mac" then
      if vim.iter(missing):any(function(it) return it.mac end) then
        LC.say("Starting Apple's installer for git and the compiler (xcode-select --install).")
        os.execute("xcode-select --install")
        fail("Finish the Command Line Tools installation, then run this command again.")
      end
    elseif IS_WIN and exe("winget") then
      for _, it in ipairs(missing) do
        if it.win and LC.ask(("Install %s with winget (%s)?"):format(it[1], it.win), true) then
          local cmd = "winget install -e --id " .. it.win
          if os.execute(cmd) == 0 then pending[#pending + 1] = { "system-packages.tsv", OS, it.win, cmd } end
        end
      end
    end

    local still = {}
    for _, it in ipairs(missing) do
      if not it[2]() then
        still[#still + 1] = it[1]
        if it[3] then
          fail(("%s is required. Install it (see README.md, section 2)%s, then run this again.")
            :format(it[1], IS_WIN and " and open a new terminal" or ""))
        end
      end
    end
    if #still > 0 then LC.warn("Continuing without: " .. table.concat(still, ", ") .. " (README.md explains what each is for).") end
  end

  -- The `nvim` command -------------------------------------------------------------------
  -- Windows keeps the user PATH in the registry. PowerShell prints in the
  -- system's code page (936 on a Chinese Windows), and a directory named in
  -- Chinese does not survive that, so your PATH never passes through here:
  -- the script edits it in place, touches no entry but ours, and answers with
  -- one word. Ours reaches it as an environment variable, which needs no quoting.
  local EDIT_USER_PATH = [[
$ErrorActionPreference = 'Stop'
try {
  $ours = $env:LONGHAND_ENTRY
  $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
  $kind = [Microsoft.Win32.RegistryValueKind]::ExpandString
  if ($key.GetValueNames() -contains 'Path') { $kind = $key.GetValueKind('Path') }
  if (@('String', 'ExpandString') -notcontains [string]$kind) { throw 'Path is not text' }
  $old = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
  $others = @($old.Split(';') | Where-Object {
    [Environment]::ExpandEnvironmentVariables($_).Trim().Replace('/', '\').TrimEnd('\') -ne $ours })
  $found = $others.Count -ne $old.Split(';').Count
  if ($env:LONGHAND_EDIT -eq 'add') { $change = -not $found; $new = $ours; if ($old) { $new = $ours + ';' + $old } }
  else { $change = $found; $new = $others -join ';' }
  if ($change) {
    if ($new) { $key.SetValue('Path', $new, $kind) } else { $key.DeleteValue('Path') }
  }
  $key.Close()
} catch { [Console]::Out.Write('failed ' + $_.Exception.GetType().Name); exit 1 }
if ($change) {
  [Console]::Out.Write('changed')
  # Tells running programs, so that new terminals see it: .NET does so after
  # any change of a user variable, also when it deletes one that is not there.
  [Environment]::SetEnvironmentVariable('LONGHAND_ENTRY', $null, 'User')
} else { [Console]::Out.Write('unchanged') }
]]
  local function ps(cmd, env)
    return Proc.run({ "powershell", "-NoProfile", "-NonInteractive", "-Command", cmd }, { text = true, env = env })
  end
  -- edit: "add" (in front) or "remove". Returns whether PATH was changed, or
  -- nil and the reason.
  local function edit_user_path(edit, dir)
    local r = ps(EDIT_USER_PATH, { LONGHAND_EDIT = edit, LONGHAND_ENTRY = dir })
    local word = r.stdout:match("^%a+")
    if word == "changed" or word == "unchanged" then return word == "changed" end
    return nil, r.stdout:match("^failed (%w+)") or ("PowerShell exit code %d"):format(r.code)
  end
  -- The system PATH, as base64 of UTF-8 for the same reason.
  local function system_path()
    local r = ps("[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes([Environment]::GetEnvironmentVariable('Path', 'Machine')))")
    local ok, text = pcall(vim.base64.decode, vim.trim(r.stdout))
    return ok and text or ""
  end

  -- The line added to a shell's startup file when ~/.local/bin is not on its
  -- PATH. It adds the directory only when it is missing, so a file read twice
  -- (bash's ~/.profile sourcing ~/.bashrc) or a PATH that already has it is
  -- left alone.
  local RC_LINE = 'case ":$PATH:" in *":$HOME/.local/bin:"*) ;; '
    .. '*) export PATH="$HOME/.local/bin:$PATH" ;; esac   # added by Longhand'

  -- The first `nvim` on a PATH string that is not ours.
  local function shadowing(path_string, ours_dir)
    for d in vim.gsplit(path_string or "", Platform.PATH_SEP, { plain = true }) do
      if d ~= "" then
        if same_path(d, ours_dir) then return nil end
        local cand = joinpath(d, "nvim" .. Platform.EXE)
        if vim.fn.executable(cand) == 1 then return cand end
      end
    end
  end

  -- The user's login shell: $SHELL, or the account's entry when it is unset
  -- (a container, a cron job).
  local function login_shell()
    local sh = vim.env.SHELL
    if not sh or sh == "" then
      local pw = uv.os_get_passwd()
      sh = pw and pw.shell or ""
    end
    return sh, vim.fs.basename(sh)
  end

  -- PATH as that shell will have it, asked from the shell itself.
  --   login     a login (SSH, a console, macOS terminals): -l, and -i too,
  --             because many users extend PATH in ~/.zshrc or ~/.bashrc
  --   terminal  a terminal opened on a Linux desktop: -i without -l. Its PATH
  --             comes from the desktop session, which started before this
  --             install and so lacks ~/.local/bin unless a file adds it.
  -- The shell gets a clean environment, so what this installer's own process
  -- inherited does not count, and no terminal: stdin is closed, so nothing in
  -- those files can wait for input, and it runs in a session of its own
  -- (detach). An interactive bash or zsh whose stderr is not a terminal opens
  -- /dev/tty and makes itself the terminal's foreground job, so Ctrl+C would
  -- reach it instead of this installer, which would go on as if nothing had
  -- been pressed. Themes may print, so PATH is fenced by markers. A startup
  -- file that hangs (`exec tmux`, say) hits the timeout; a login is then asked
  -- again without -i.
  local function shell_env(sh)
    return { HOME = HOME, USER = vim.env.USER, LOGNAME = vim.env.LOGNAME, SHELL = sh, TERM = "dumb",
      LANG = vim.env.LANG, PATH = "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
      ZDOTDIR = vim.env.ZDOTDIR }
  end
  local function shell_path(sh, kind)
    local env = shell_env(sh)
    local probe = [[printf '\n@@LONGHAND-PATH@@%s@@\n' "$PATH"]]
    local tries = kind == "login" and { { "-l", "-i" }, { "-l" } } or { { "-i" } }
    for _, flags in ipairs(tries) do
      local ok, job = pcall(vim.system, vim.list_extend({ sh }, vim.list_extend(vim.deepcopy(flags), { "-c", probe })),
        { env = env, clear_env = true, text = true, cwd = HOME, detach = true })
      if ok then
        local r = job:wait(10000)
        local found = r.code == 0 and (r.stdout or ""):match("@@LONGHAND%-PATH@@(.-)@@")
        if found then return found end
      end
    end
  end

  -- The startup file that puts ~/.local/bin on PATH for each kind of shell
  -- (see shell_path), or nil when we do not edit that shell's files (fish
  -- and the rest: the user is told what to add).
  --   zsh   both kinds: on macOS ~/.zprofile, because /etc/zprofile
  --         (path_helper) puts the system directories first and would push an
  --         earlier entry back; elsewhere ~/.zshenv, which every zsh reads.
  --         In ZDOTDIR when the system sets one, as zsh reads them from there.
  --   bash  login: the login file bash reads (the first of ~/.bash_profile,
  --         ~/.bash_login, ~/.profile); terminal: ~/.bashrc, if there is one.
  local function rc_files(sh, name)
    if name == "zsh" then
      local r = Proc.run({ sh, "-c", 'printf %s "${ZDOTDIR:-$HOME}"' },
        { env = shell_env(sh), clear_env = true, text = true }, 10000)
      local dir = (r.code == 0 and r.stdout ~= "") and r.stdout or HOME
      local f = joinpath(dir, OS == "mac" and ".zprofile" or ".zshenv")
      return { login = f, terminal = f }
    elseif name == "bash" then
      local login = joinpath(HOME, ".profile")
      for _, f in ipairs({ ".bash_profile", ".bash_login", ".profile" }) do
        if lexists(joinpath(HOME, f)) then login = joinpath(HOME, f); break end
      end
      local rc = joinpath(HOME, ".bashrc")
      return { login = login, terminal = lexists(rc) and rc or nil }
    end
  end

  -- Append RC_LINE to a file, recorded for the undo: the file, whether the
  -- install created it, and whether a newline had to go first (the file did
  -- not end with one). The rows go in before the write, so an interrupted
  -- install still finds them.
  local function add_rc_line(pending, file)
    local text = read_file(file)
    if text and text:find(RC_LINE, 1, true) then return end
    if not text then
      pending[#pending + 1] = { "install.tsv", "shell-rc-created", file }
    elseif text ~= "" and text:sub(-1) ~= "\n" then
      pending[#pending + 1] = { "install.tsv", "shell-rc-newline", file }
    end
    pending[#pending + 1] = { "install.tsv", "shell-rc", file }
    local f = assert(io.open(file, "a"))
    f:write((text and text ~= "" and text:sub(-1) ~= "\n") and "\n" or "", RC_LINE, "\n")
    f:close()
  end

  -- Returns the closing advice ({ level, text } lines) instead of printing
  -- it: the plugin sync that follows prints hundreds of lines, so the
  -- installer repeats this advice as its very last words.
  local function install_entry(pending)
    local notes = {}
    local function note(level, text) notes[#notes + 1] = { level, text } end
    if IS_WIN then
      local entry = Platform.ENTRY:gsub("/", "\\")
      local changed, why = edit_user_path("add", entry)
      if changed then pending[#pending + 1] = { "install.tsv", "user-path", entry } end
      if changed == nil then
        note("warn", ("The user PATH could not be changed (%s). Add this directory to it yourself:"):format(why))
        note("warn", "  " .. entry)
      end
      local other = shadowing(system_path(), entry)
      if other then
        note("warn", ("%s comes first on the system PATH, so `nvim` would start it instead of Longhand."):format(other))
        -- Windows searches the system PATH before the user PATH, and changing
        -- the system PATH needs administrator rights, so only explain.
        note("warn", "If you do not need that Neovim, remove it (winget installs it as Neovim.Neovim) and open a new terminal;")
        note("warn", "otherwise start Longhand by its full path: " .. joinpath(Platform.ENTRY, "nvim.exe"))
      else
        note("say", "If `nvim` is not found in this window, open a new terminal: the user PATH changed.")
      end
      return notes
    end
    if not lexists(Platform.ENTRY) then
      vim.fn.mkdir(Platform.BIN_DIR, "p")
      make_link(joinpath(DIR.opt, "current", "bin", "nvim"), Platform.ENTRY)
      pending[#pending + 1] = { "install.tsv", "entry", Platform.ENTRY }
    end
    -- Whether new shells find ~/.local/bin, judged by the login shell itself
    -- for each kind (macOS has only logins); where one does not, add RC_LINE
    -- to the file that serves that kind.
    local sh, name = login_shell()
    local kinds = OS == "mac" and { "login" } or { "login", "terminal" }
    local function on_path(p)
      return p and vim.iter(vim.split(p, ":", { plain = true })):any(function(d) return same_path(d, Platform.BIN_DIR) end)
    end
    local paths = {}
    for _, k in ipairs(kinds) do paths[k] = sh ~= "" and shell_path(sh, k) or nil end
    local rc, files = rc_files(sh, name) or {}, {}
    for _, k in ipairs(kinds) do
      if paths[k] and not on_path(paths[k]) and rc[k] and not vim.tbl_contains(files, rc[k]) then
        files[#files + 1] = rc[k]
      end
    end
    if #files > 0 then
      local shown = table.concat(vim.tbl_map(function(f) return vim.fn.fnamemodify(f, ":~") end, files), " and ")
      if LC.ask(("~/.local/bin is not on %s's PATH. Add one line to %s (removed again on uninstall)?"):format(name, shown), true) then
        for _, f in ipairs(files) do add_rc_line(pending, f) end
        LC.say("Added ~/.local/bin to PATH in " .. shown .. ".")
        for _, k in ipairs(kinds) do paths[k] = shell_path(sh, k) end
      end
    end
    -- Report what a new login will run when the user types `nvim`; a desktop
    -- terminal that still lacks it (bash without ~/.bashrc) needs a new login.
    local path = paths.login
    if path and on_path(path) and not shadowing(path, Platform.BIN_DIR) and paths.terminal and not on_path(paths.terminal) then
      note("say", "Log out and back in so that `nvim` starts Longhand in every terminal.")
    elseif not path then
      note("say", "Could not ask " .. (sh ~= "" and sh or "your shell") .. " for its PATH. Make sure ~/.local/bin is on it, or start " .. Platform.ENTRY)
    elseif not on_path(path) then
      if name == "fish" then
        note("warn", "~/.local/bin is not on fish's PATH. Run once:  fish_add_path ~/.local/bin")
      else
        note("warn", ("~/.local/bin is not on %s's PATH. Add it in your shell's startup file, or start %s"):format(name, Platform.ENTRY))
      end
    elseif shadowing(path, Platform.BIN_DIR) then
      note("warn", shadowing(path, Platform.BIN_DIR) .. " comes before ~/.local/bin on PATH; reorder PATH or start " .. Platform.ENTRY)
    else
      -- This shell still has the PATH and command cache it started with.
      note("say", "Open a new terminal, or run:  exec $SHELL -l   so that `nvim` starts Longhand.")
    end
    return notes
  end

  local function undo_entry(M)
    if IS_WIN then
      for _, entry in ipairs(M["user-path"] or {}) do
        local changed, why = edit_user_path("remove", entry)
        if changed == nil then
          LC.warn(("The user PATH could not be changed (%s). Take this directory out of it yourself: %s"):format(why, entry))
        end
      end
      return
    end
    for _, entry in ipairs(M.entry or {}) do
      if link_points_to(entry, joinpath(DIR.opt, "current", "bin", "nvim")) then os.remove(entry) end
    end
    -- Take out exactly what add_rc_line appended (its last copy), so the file
    -- is byte for byte as before; a file the install created goes when empty.
    local function listed(kind, f) return vim.tbl_contains(M[kind] or {}, f) end
    for _, f in ipairs(M["shell-rc"] or {}) do
      local text = read_file(f)
      if text then
        local block = (listed("shell-rc-newline", f) and "\n" or "") .. RC_LINE .. "\n"
        local at, last = 0, nil
        while true do
          at = text:find(block, at + 1, true)
          if not at then break end
          last = at
        end
        if last then text = text:sub(1, last - 1) .. text:sub(last + #block) end
        if listed("shell-rc-created", f) and text == "" then os.remove(f) else write_file(f, text) end
      end
    end
  end

  -- Put git's core.editor back as the install found it ("<unset>": it had none),
  -- and drop a ~/.gitconfig the install created if nothing else is in it.
  local function undo_git(M)
    local prev = (M["git-editor"] or {})[1]
    if not (prev and exe("git")) then return end
    if prev == "<unset>" then
      Proc.run({ "git", "config", "--global", "--unset", "core.editor" })
    else
      Proc.run({ "git", "config", "--global", "core.editor", prev })
    end
    local gc = (M["gitconfig-created"] or {})[1]
    local st = gc and uv.fs_stat(gc)
    if st and st.size == 0 then os.remove(gc) end
  end

  -- Manifest ------------------------------------------------------------------------------
  -- install.tsv rows (kind, value) as { kind = { value, ... } }. The rows
  -- come from the file, or (rows given) from an install still in progress.
  local function manifest(rows)
    local M = {}
    if rows then
      for _, r in ipairs(rows) do
        if r[1] == "install.tsv" then M[r[2]] = M[r[2]] or {}; table.insert(M[r[2]], r[3]) end
      end
      return M
    end
    for _, r in ipairs(Platform.read_records("install.tsv")) do
      M[r[1]] = M[r[1]] or {}
      table.insert(M[r[1]], r[2])
    end
    return M
  end
  -- When a file or directory came into being, from fs_stat: its birth time
  -- where the file system records one, else its last status change.
  local function born(st) return (st.birthtime and st.birthtime.sec > 0) and st.birthtime.sec or st.ctime.sec end

  -- Every Neovim start, this installer's included, creates <state>/nvim.log.
  -- A state directory holding nothing else is ours, not the user's.
  local function only_a_log(dir)
    if not is_dir(dir) then return false end
    for name in vim.fs.dir(dir) do if name ~= "nvim.log" then return false end end
    return true
  end
  -- Parents that did not exist before this run (or were made by its own start):
  -- removed again, when empty, on uninstall.
  local function new_parents()
    if IS_WIN then return {} end
    local list = {}
    -- Only ~/.local and ~/.local/state can have been made by this Neovim's own
    -- start (its log); for those, a birth within the last seconds counts.
    local by_log = { [joinpath(HOME, ".local")] = true, [vim.fs.dirname(DIR.state)] = true }
    for _, d in ipairs({ joinpath(HOME, ".config"), joinpath(HOME, ".local"), joinpath(HOME, ".local", "share"),
      vim.fs.dirname(DIR.state), joinpath(HOME, ".cache"), Platform.BIN_DIR, joinpath(HOME, ".local", "opt"), DIR.opt }) do
      local st = uv.fs_stat(d)
      if not st or (by_log[d] and born(st) >= LC.started - 5) then list[#list + 1] = d end
    end
    return list
  end
  local function roots()   -- the directories Neovim owns, without duplicates (Windows shares data/state)
    local seen, out = {}, {}
    for _, k in ipairs({ "config", "data", "state", "cache" }) do
      if not seen[DIR[k]] then seen[DIR[k]] = true; out[#out + 1] = DIR[k] end
    end
    return out
  end

  -- The bootstrap scripts that came with this file (install.sh, install.ps1)
  -- are kept, so :Longhand export can hand a machine without Neovim everything it
  -- needs. Not part of any generation: a later install simply replaces them.
  -- A file installed without them (plain `nvim -l`) keeps the old copies.
  LC.SCRIPTS = { "install.sh", "install.ps1" }
  local function keep_scripts(src)
    for _, name in ipairs(LC.SCRIPTS) do
      local from = joinpath(vim.fs.dirname(src), name)
      if uv.fs_stat(from) then
        vim.fn.mkdir(DIR.boot, "p")
        uv.fs_copyfile(from, joinpath(DIR.boot, name))
      end
    end
  end

  -- Cancel and undo (installer) ------------------------------------------------------------
  -- The installer notes how to undo each change just before making it. If it
  -- does not reach the end, those undo steps run newest first, and the
  -- machine is as it was before the install started. There are two ways for
  -- it to stop early:
  --   * An error (LC.fail or any Lua error). The caller in section 4 prints
  --     it, calls LC.undo() and exits 1.
  --   * Ctrl+C, or the terminal closing (SIGINT, SIGHUP, SIGTERM). In script
  --     mode Neovim treats these as fatal: it prints "Nvim: Caught deadly
  --     signal …" and exits, but on the way out it still runs VimLeavePre.
  --     That autocommand runs the undo and exits 130 (the shell's code for
  --     "interrupted"). libuv delivers Ctrl+C as SIGINT on Windows too.
  --     Neovim ignores further fatal signals while it exits, so a second
  --     Ctrl+C cannot cut the undo short, and what the undo itself
  --     runs is started out of the terminal's reach (run_shielded).
  -- Not undone: system packages (apt, winget) installed by this run. Other
  -- programs may use them; the undo lists them.
  -- (Not to be confused with :Longhand rollback, which goes back to the
  -- generation in effect; this undoes a run that stopped halfway.)
  local journal = nil   -- { { what, fn }, ... } while an install is running
  local cancel_hook = nil
  local kept_rows = {}   -- the install's pending records; system packages are among them

  -- Note how to undo the change about to be made. what names it in a warning
  -- if the undo itself fails.
  local function on_undo(what, fn)
    if journal then journal[#journal + 1] = { what, fn } end
  end

  -- Run the undo steps, newest first. Each is taken off the list before it
  -- runs, so an undo that is itself interrupted and started again goes
  -- on with the steps still left. One that fails is reported and skipped:
  -- the others still put back what they can.
  function LC.undo(why)
    if not journal then return end
    local pkgs = vim.tbl_filter(function(r) return r[1] == "system-packages.tsv" end, kept_rows)
    local changed = #journal > 0   -- nothing changed yet: say nothing about putting back
    if changed then LC.say(why .. " Putting everything back as it was …") end
    -- A program the installer started (the sync) must stop before the
    -- directories it writes to go away. After Ctrl+C it is already on its
    -- way out (the terminal sent it the same signal); SIGHUP or SIGTERM
    -- may have reached this process only.
    local child = LC.child
    if child and child:is_active() then
      child:kill("sigterm")
      vim.wait(10000, function() return not child:is_active() end, 100)
    end
    while #journal > 0 do
      local step = table.remove(journal)
      local ok, err = pcall(step[2])
      if not ok then LC.warn("Could not undo " .. step[1] .. ": " .. tostring(err)) end
    end
    if changed then LC.say("Rolled back: nothing was changed.") end
    journal = nil
    if #pkgs > 0 then
      LC.say("System packages installed by this run were kept (other programs may use them):")
      for _, r in ipairs(pkgs) do LC.say("    " .. r[3]) end
    end
  end

  -- Start a journal, and the Ctrl+C hook that undoes it. rows: the
  -- install's pending records, read by the undo's closing note.
  local function begin_journal(rows)
    journal, kept_rows = {}, rows
    cancel_hook = vim.api.nvim_create_autocmd("VimLeavePre", {
      once = true,
      callback = function()
        Platform.print("\n")
        -- git ls-remote has a process group of its own: Ctrl+C did not reach it.
        if LC.abort then LC.abort() end
        if journal and #journal == 0 then LC.say("Cancelled: nothing had been changed yet.") end
        LC.undo("Cancelled.")
        os.exit(130)
      end,
    })
  end
  -- Reached the end: nothing to undo any more.
  local function end_journal()
    journal = nil
    if cancel_hook then pcall(vim.api.nvim_del_autocmd, cancel_hook) end
    cancel_hook = nil
  end

  -- The small files an install or import writes, read now, and a function
  -- that puts them back exactly so: files that were absent are deleted, files
  -- added to these directories since (a generation, a set-aside init.lua, a
  -- record) are removed. Plugins and tools are larger and handled per case.
  local function snapshot_files()
    local dirs = { DIR.records, DIR.gens, DIR.rejected, DIR.boot }
    local files = { FILE.init, FILE.marker, FILE.lockfile }
    local listed = {}
    for _, d in ipairs(dirs) do
      listed[d] = {}
      if is_dir(d) then
        for name, kind in vim.fs.dir(d) do
          listed[d][name] = true
          if kind == "file" and d ~= DIR.gens then files[#files + 1] = joinpath(d, name) end
        end
      end
    end
    local saved = {}   -- path -> contents, or false for "did not exist"
    for _, p in ipairs(files) do saved[p] = read_file(p) or false end
    return function()
      for d, names in pairs(listed) do
        if is_dir(d) then
          for name in vim.fs.dir(d) do
            if not names[name] then rm(joinpath(d, name)) end
          end
        end
      end
      for p, text in pairs(saved) do
        if text then write_file(p, text) else os.remove(p) end
      end
    end
  end

  -- Releases of Longhand itself ------------------------------------------------------------
  -- :Longhand update and `nvim -l init.lua update` move an install to a published
  -- release: the init.lua at tag vX.Y.Z of SETTINGS.repo, proven as a whole.
  -- What the user changed in their own init.lua travels along by a three-way
  -- merge, as git merges two branches:
  --   base    the release the user's file is based on (its LOCK.release)
  --   mine    the user's init.lua (pinned: equal to the generation in effect)
  --   theirs  the release to move to
  -- Outside the LOCK block, `git merge-file` applies base→mine and base→theirs
  -- together; changes to different places merge, changes to the same lines
  -- are a conflict. The LOCK block is merged by meaning instead (merge_locks):
  -- as text its neighbouring commit lines would conflict almost every time.
  -- The result is staged as a candidate (try it, then :Longhand pin or :Longhand rollback).

  -- Published releases (tags vX.Y.Z of SETTINGS.repo), oldest first.
  local function ide_releases()
    return LC.version_tags(ls_remote_tags(SETTINGS.github .. "/" .. SETTINGS.repo))
  end

  -- The init.lua published as release `tag`; nil and the reason when it
  -- cannot be downloaded.
  local function release_text(tag)
    local url = ("%s/%s/%s/init.lua"):format(SETTINGS.github_raw, SETTINGS.repo, tag)
    local r = Proc.run(Proc.curl(url), { text = true })
    if r.code ~= 0 then return nil, url .. ": " .. vim.trim(r.stderr or "") .. "\n    " .. Platform.NET_HINT end
    return norm(r.stdout)
  end

  -- An init.lua with the contents of its LOCK block left out.
  local function body_of(text)
    local s, e = lock_span(text)
    return s and (text:sub(1, s - 1) .. "local LOCK = {}" .. text:sub(e)) or nil
  end

  -- The release's LOCK (versions proven together), plus the plugins the user
  -- added on top of their base. A plugin the user removed (in the base, not
  -- in theirs) stays removed.
  local function merge_locks(base, mine, theirs)
    local out = vim.deepcopy(theirs)
    out.plugins = out.plugins or {}
    for name, p in pairs(mine.plugins or {}) do
      if (base.plugins or {})[name] == nil and out.plugins[name] == nil then out.plugins[name] = p end
    end
    for name in pairs(base.plugins or {}) do
      if (mine.plugins or {})[name] == nil then out.plugins[name] = nil end
    end
    return out
  end

  -- Three-way merge of whole texts; nil when the two sides conflict.
  -- `git merge-file -p mine base theirs` prints the merged text and exits 0
  -- when clean, with the number of conflicts otherwise.
  local function merge3(base, mine, theirs)
    local dir = uv.fs_mkdtemp(joinpath(uv.os_tmpdir(), "longhand-merge-XXXXXX"))
    if not dir then return nil end
    local f = { mine = joinpath(dir, "mine.lua"), base = joinpath(dir, "base.lua"), theirs = joinpath(dir, "theirs.lua") }
    write_file(f.mine, mine); write_file(f.base, base); write_file(f.theirs, theirs)
    local r = Proc.run({ "git", "merge-file", "-p", f.mine, f.base, f.theirs }, { text = true })
    rm(dir)
    return r.code == 0 and r.stdout or nil
  end

  -- Work out a move to release `want` (nil: the newest) without changing
  -- anything. Returns { current = true, tag } when already there, else a plan:
  --   tag, from, to   the release tag, and the versions before and after
  --   text            the init.lua to install
  --   status          "clean"    the user changed nothing outside the LOCK
  --                   "merged"   the user's changes were merged in
  --                   "replace"  they could not be: text is the release as
  --                              published, `why` says what stood in the way
  local function release_plan(want)
    if not lexists(FILE.marker) then fail("Longhand is not installed in " .. DIR.config) end
    if LC.has_candidate() then fail("a candidate is being tried: :Longhand pin keeps it, :Longhand rollback drops it") end
    local gen = LC.gen_current() or fail("no generation stored yet: :Longhand pin first")
    local mine = norm(read_file(FILE.init) or "")
    if mine ~= LC.gen_text(gen) then fail("init.lua has unpinned edits: :Longhand pin or :Longhand rollback first") end
    local mine_lk = LC.lock_from_text(mine) or fail("init.lua has no readable LOCK")

    local tags = ide_releases()
    if #tags == 0 then fail(SETTINGS.repo .. " has not published a release yet") end
    LC.say(("Newest release: %s   (you have %s)"):format(tags[#tags], mine_lk.release or "no release"))
    local tag = want or tags[#tags]
    if not vim.tbl_contains(tags, tag) then fail(tag .. " is not a release of " .. SETTINGS.repo) end
    local have = mine_lk.release
    if have and "v" .. have == tag then return { current = true, tag = tag } end

    local theirs, err = release_text(tag)
    if not theirs then fail("download failed: " .. err) end
    local their_lk = LC.lock_from_text(theirs) or fail("the file published as " .. tag .. " has no LOCK block")
    -- A tag whose file names another release was published by mistake.
    if "v" .. tostring(their_lk.release) ~= tag then
      fail(("the file published as %s says release %s; not installing it"):format(tag, tostring(their_lk.release)))
    end
    local plan = { tag = tag, from = have, to = their_lk.release, base_gen = gen,
      prev = mine_lk.neovim, new = their_lk.neovim, text = theirs, status = "replace" }

    local base = have and vim.tbl_contains(tags, "v" .. have) and release_text("v" .. have) or nil
    local base_lk = base and LC.lock_from_text(base)
    if not base_lk then
      plan.why = have and ("release " .. have .. ", which this install is based on, cannot be downloaded")
        or "this install does not say which release it is based on"
      return plan
    end
    local lk = merge_locks(base_lk, mine_lk, their_lk)
    if body_of(mine) == body_of(base) then
      plan.text, plan.status = LC.lock_replace(theirs, lk), "clean"
      return plan
    end
    local merged = merge3(body_of(base), body_of(mine), body_of(theirs))
    if not merged then
      plan.why = "your changes and the release change the same lines"
    elseif not loadstring(merged, "=merged") then   -- compiles it, runs nothing
      plan.why = "merging your changes with the release does not give valid Lua"
    else
      plan.text, plan.status = LC.lock_replace(merged, lk), "merged"
    end
    return plan
  end

  -- The question for a plan whose status is "replace".
  local function release_question(plan)
    return ("Release %s cannot keep your changes to init.lua: %s.\n"
      .. "Replace them with the release as published? They stay stored as generation\n"
      .. "%s (:Longhand switch returns to it)."):format(plan.to, plan.why, plan.base_gen)
  end

  -- Put a plan in place as a candidate: its Neovim, its init.lua, its plugin
  -- lock. :Longhand sync, run by the caller under the new file, does the rest.
  -- candidate.json goes first: from then on :Longhand rollback can undo the rest.
  local function release_stage(plan)
    local lk = LC.lock_from_text(plan.text) or fail("the new init.lua has no readable LOCK")
    LC.fetch_neovim(lk.neovim)
    LC.set_candidate({ base = plan.base_gen, prev = plan.prev, new = lk.neovim,
      scope = "release", from = plan.from, to = plan.to, how = plan.status })
    LC.use_neovim(lk.neovim)
    write_atomic(FILE.init, plan.text)
    json_write(FILE.lockfile, lk.plugins)
    LC.history("update", ("release %s → %s (candidate, %s)"):format(plan.from or "?", plan.to, plan.status))
  end

  -- `nvim -l init.lua update [vX.Y.Z]`: the same from a terminal. Ctrl+C or an
  -- error puts everything back (see "Cancel and undo").
  function LC.update(o)
    LC.say("Ctrl+C cancels at any point and puts everything back.")
    LC.say("Looking for releases of " .. SETTINGS.repo .. " (20 s at most) …")
    begin_journal({})
    local plan = release_plan(o.release)
    if plan.current then
      end_journal()
      return LC.say("Already on release " .. plan.tag:sub(2) .. ".")
    end
    LC.say(("Release %s → %s"):format(plan.from or "?", plan.to))
    if plan.status == "replace" and not LC.ask(release_question(plan), false) then
      end_journal()
      return LC.say("Nothing changed.")
    end
    local restore, before_tag = snapshot_files(), LC.current_tag()
    -- The Neovim first, with an undo of its own: until it is here nothing else
    -- has changed, so cancelling the download needs no sync. Undone last.
    local had_build = lexists(build_dir(plan.new))
    on_undo("Neovim " .. plan.new, function()
      if not had_build then rm(build_dir(plan.new)) end
      rm(joinpath(DIR.opt, ".incoming-" .. plan.new))   -- a download cut short
      os.remove(joinpath(DIR.opt, nvim_asset()))
    end)
    LC.fetch_neovim(plan.new)
    on_undo("the release update", function()
      if before_tag and before_tag ~= LC.current_tag() then LC.set_current(before_tag) end
      restore()   -- init.lua, plugin lock, candidate and pending records
      LC.sync_here(true)
    end)
    release_stage(plan)
    LC.sync_here()
    end_journal()
    LC.say(({ clean = "Release %s is in place as a candidate.",
      merged = "Release %s is in place as a candidate, with your changes to init.lua merged in.",
      replace = "Release %s is in place as a candidate, as published." })[plan.status]:format(plan.to))
    LC.say("Try it in a new Neovim session (:Longhand diff shows what changed); then :Longhand pin keeps it, :Longhand rollback drops it.")
  end

  -- A framed warning on the terminal, bold red where colours are safe (a
  -- terminal, and on Windows only Windows Terminal: the old console would
  -- print the escape codes as text).
  local function banner(lines)
    local red, off = "", ""
    if uv.guess_handle(1) == "tty" and (not IS_WIN or vim.env.WT_SESSION) then red, off = "\27[1;31m", "\27[0m" end
    local width = 0
    for _, l in ipairs(lines) do width = math.max(width, #l) end
    local bar = ("#"):rep(width + 6)
    Platform.print("\n" .. red .. bar .. "\n")
    for _, l in ipairs(lines) do Platform.print("#  " .. l .. (" "):rep(width - #l) .. "  #\n") end
    Platform.print(bar .. off .. "\n\n")
  end

  -- Install ---------------------------------------------------------------------------------
  function LC.install(o)
    local src = vim.fs.normalize(vim.fn.fnamemodify(_G.arg[0], ":p"))
    local text = norm(read_file(src) or fail("cannot read " .. src))
    local lk = LC.lock_from_text(text) or fail(src .. " has no LOCK block; is it a Longhand init.lua?")
    LC.say(("Longhand · Neovim %s · %s/%s"):format(lk.neovim, OS, Platform.ARCH))
    -- Already installed, and this is another file than the live generation:
    -- installing it replaces that generation as it is, with nothing merged.
    -- Say so loudly and ask (--yes: go on), before anything is touched.
    local live = lexists(FILE.marker) and LC.gen_current()
    if live and LC.gen_text(live) ~= text then
      banner({
        "WARNING: Longhand is already installed on this machine.",
        "",
        "Going on replaces the live init.lua with the file being installed, as it is.",
        "Changes you made to your own init.lua are NOT merged into it",
        "(:Longhand update inside the IDE moves to a new release and merges them).",
        "",
        "The current generation stays stored; :Longhand switch returns to it:",
        "  " .. live,
      })
      if not LC.yes and not LC.ask("Replace the live generation with this file?", false) then
        return LC.say("Nothing changed.")
      end
    end
    LC.say("Ctrl+C cancels at any point and puts everything back.")

    -- 1. Look before touching anything.
    if not IS_WIN and lexists(Platform.ENTRY) and not link_points_to(Platform.ENTRY, joinpath(DIR.opt, "current", "bin", "nvim")) then
      fail(Platform.ENTRY .. " already exists and is not Longhand's. Move it aside, then run this again.")
    end
    local created = new_parents()
    local pending = {}   -- records, written once the data directory is ours
    begin_journal(pending)
    -- Runs last: this Neovim's own log, then parents this run created. Every
    -- Neovim start creates <state>/nvim.log, this installer's included, even
    -- before any of this code runs; an empty one born in this run is ours.
    on_undo("new parent directories", function()
      local log = joinpath(DIR.state, "nvim.log")
      local st = uv.fs_stat(log)
      if st and st.size == 0 and born(st) >= LC.started - 5 then os.remove(log) end
      local sd = uv.fs_stat(DIR.state)
      if sd and born(sd) >= LC.started - 5 then uv.fs_rmdir(DIR.state) end   -- only if empty
      table.sort(created, function(a, b) return #a > #b end)   -- deepest first
      for _ = 1, 2 do for _, d in ipairs(created) do uv.fs_rmdir(d) end end
    end)
    check_system(pending)

    -- 2. Already installed: this file becomes a generation and goes live.
    --    Undone by going back to the generation in effect before: its
    --    files exactly as they were, then a sync, because the interrupted
    --    sync may already have moved plugins to the new LOCK.
    if lexists(FILE.marker) then
      LC.say("Longhand is already installed; importing this file as a generation.")
      local before, before_tag = LC.gen_current(), LC.current_tag()
      local restore = snapshot_files()
      on_undo("the previous generation", function()
        if not before then return restore() end
        -- switch() brings back that generation's Neovim (downloading it if it
        -- was pruned), init.lua and plugin lock; restore() then undoes the
        -- rest to the byte (records, the new generation file, …).
        local _, aside = LC.switch(before)
        if aside then LC.warn("Your unpinned init.lua was set aside as " .. aside) end
        restore()
        if before_tag ~= lk.neovim then   -- parsers may have been rebuilt for the other Neovim
          LC.mark_pending("parsers")
        end
        LC.sync_here(true)
      end)
      local beside = joinpath(vim.fs.dirname(src), "generations")
      if is_dir(beside) and not same_path(beside, DIR.gens) then
        for name in vim.fs.dir(beside) do
          if name:match("%.lua$") and not lexists(gen_path(name)) then uv.fs_copyfile(joinpath(beside, name), gen_path(name)) end
        end
      end
      local name = LC.gen_add(text)
      local _, aside = LC.switch(name)
      if aside then LC.warn("Your unpinned init.lua was set aside as " .. aside) end
      keep_scripts(src)
      for _, r in ipairs(pending) do Platform.record(unpack(r)) end
      LC.history("import", name)
      LC.sync_here()
      end_journal()
      local tidied = LC.tidy()   -- after end_journal: an undo cannot bring back what it removes
      if tidied then LC.say(tidied) end
      LC.say("Done. Generation in effect: " .. name)
      return
    end

    -- 3. Fetch our Neovim first: if that fails, nothing has changed.
    local had_opt, had_build = lexists(DIR.opt), lexists(build_dir(lk.neovim))
    on_undo("Neovim " .. lk.neovim, function()
      if not had_opt then rm(DIR.opt) return end
      if not had_build then rm(build_dir(lk.neovim)) end
      rm(joinpath(DIR.opt, ".incoming-" .. lk.neovim))   -- a download cut short
      os.remove(joinpath(DIR.opt, nvim_asset()))
    end)
    vim.fn.mkdir(DIR.opt, "p")
    LC.fetch_neovim(lk.neovim)

    -- 4. Set aside whatever Neovim configuration lives here.
    if only_a_log(DIR.state) then rm(DIR.state) end
    for _, d in ipairs(roots()) do
      if lexists(d) and lexists(d .. "-orig") then
        fail(("both %s and %s exist; resolve that by hand first."):format(d, d .. "-orig"))
      end
    end
    -- Undone by deleting what this install put in Neovim's directories, then
    -- moving each set-aside directory back. A directory that existed and was
    -- not (yet) set aside is not this install's, and is left alone.
    local backups, had_root = {}, {}
    for _, d in ipairs(roots()) do had_root[d] = lexists(d) end
    on_undo("Neovim's directories", function()
      for _, d in ipairs(roots()) do
        local aside = vim.tbl_contains(backups, d)
        if aside or not had_root[d] then rm(d) end
        if aside then mv(d .. "-orig", d); LC.say("Restored " .. d) end
      end
    end)
    for _, d in ipairs(roots()) do
      if lexists(d) then
        mv(d, d .. "-orig")
        backups[#backups + 1] = d
        LC.say("Set aside " .. d .. "  →  " .. d .. "-orig")
      end
    end

    -- 5. State kept by an earlier uninstall. The kept state is deleted only
    --    at the end, so the undo can still put it back where it was.
    local drop_trash = false
    if is_dir(DIR.trash) then
      local saved = vim.trim(read_file(joinpath(DIR.trash, "saved-at")) or "unknown date")
      if LC.ask(("Restore the state kept by the last uninstall (%s)?"):format(saved), true) then
        local moved = {}
        on_undo("the kept state", function()
          for _, k in ipairs(moved) do mv(DIR[k], joinpath(DIR.trash, k)) end
        end)
        for _, k in ipairs({ "data", "state", "config" }) do
          local from = joinpath(DIR.trash, k)
          if is_dir(from) and not lexists(DIR[k]) then
            -- The uninstall removed parents it had created (~/.config, …) once
            -- empty; they come back here, and are in `created` again.
            vim.fn.mkdir(vim.fs.dirname(DIR[k]), "p")
            mv(from, DIR[k])
            moved[#moved + 1] = k
          end
        end
        for line in vim.gsplit(read_file(joinpath(DIR.trash, "created-dirs")) or "", "\n", { plain = true }) do
          if line ~= "" then created[#created + 1] = line end
        end
        drop_trash = true
        LC.say("Restored plugins, tools, generations and history.")
      elseif LC.ask("Delete that kept state?", false) then
        drop_trash = true
      end
    end

    -- 6. Deploy this file as the first (or next) generation. Restored state
    --    (step 5) gets its small files back exactly; anything else written
    --    here is inside directories step 4's undo deletes.
    on_undo("Longhand's own files", snapshot_files())
    keep_rejected(read_file(FILE.init))
    write_atomic(FILE.init, text)
    write_file(FILE.marker, "Longhand\n")
    LC.drop_candidate()
    local name = LC.gen_add(text)
    keep_scripts(src)
    json_write(FILE.lockfile, lk.plugins)
    for _, d in ipairs(backups) do Platform.record("install.tsv", "backup", d) end
    table.sort(created)
    for _, d in ipairs(vim.fn.uniq(created)) do Platform.record("install.tsv", "created-dir", d) end

    -- 7. Make `nvim` start our Neovim. Undone from the rows `pending` holds by
    --    then, exactly as an uninstall undoes them from install.tsv.
    local link = current_link()
    local prev_target = is_link(link) and uv.fs_readlink(link) or nil
    on_undo("the current link", function()
      remove_link(link)
      if prev_target then make_link(prev_target, link) end
    end)
    LC.set_current(lk.neovim)
    on_undo("the nvim command", function() undo_entry(manifest(pending)) end)
    local notes = install_entry(pending)

    -- 8. Optional: git commit messages in Longhand.
    on_undo("git's core.editor", function() undo_git(manifest(pending)) end)
    if exe("git") and (o.git_editor or (not LC.yes and LC.ask("Use Longhand as git's editor (core.editor)?", false))) then
      local cur = Proc.run({ "git", "config", "--global", "--get", "core.editor" }, { text = true })
      -- Killed (Ctrl+C reaches git too, and its end can be seen before the
      -- signal reaches us): what it would have said is unknown, so stop rather
      -- than record a wrong value for the undo to put back.
      if cur.signal ~= 0 then fail("Interrupted while reading git's core.editor.") end
      local gitconfig = joinpath(HOME, ".gitconfig")
      if not lexists(gitconfig) then pending[#pending + 1] = { "install.tsv", "gitconfig-created", gitconfig } end
      pending[#pending + 1] = { "install.tsv", "git-editor", cur.code == 0 and vim.trim(cur.stdout) or "<unset>" }
      Proc.run({ "git", "config", "--global", "core.editor", "nvim" })
    end
    for _, r in ipairs(pending) do Platform.record(unpack(r)) end
    LC.history("install", name)

    -- 9. Plugins and the command-line tools, installed by the pinned Neovim itself.
    LC.sync_here()
    end_journal()
    local tidied = LC.tidy()   -- after end_journal, as above
    if tidied then LC.say(tidied) end
    if drop_trash then rm(DIR.trash) end
    LC.say("Installed. Generation in effect: " .. name)
    if #backups > 0 then   -- only when step 4 actually set something aside
      -- Not on a new machine: there only state/nvim is set aside, which the
      -- Neovim running this installer has just made (its log).
      if lexists(DIR.config .. "-orig") then LC.say("Your previous configuration is kept as *-orig; it still runs with:  NVIM_APPNAME=nvim-orig nvim") end
    end
    for _, n in ipairs(notes) do LC[n[1]](n[2]) end
  end

  -- Uninstall ------------------------------------------------------------------------------
  -- The real work, done by a Neovim that is not using these directories.
  function LC.uninstall(o)
    if o.target then Platform.relocate(o.target) end
    if o.wait_pid then
      while uv.kill(o.wait_pid, 0) == 0 do uv.sleep(200) end
    end
    if not lexists(FILE.marker) then fail("Longhand is not installed in " .. DIR.config) end
    local keep = o.keep
    if keep == nil then keep = LC.ask("Keep Longhand's state in " .. DIR.trash .. " for a later install?", true) end

    -- Read every record first: their directory is about to move.
    local M = manifest()
    local links = Platform.read_records("clangd-links.tsv")
    local excludes = Platform.read_records("git-excludes.tsv")
    local packages = Platform.read_records("system-packages.tsv")

    -- 1. Changes inside projects: clangd index links, .git/info/exclude lines.
    for _, r in ipairs(links) do
      if link_points_to(r[1], r[2]) then remove_link(r[1]) end
    end
    for _, r in ipairs(excludes) do
      local text = read_file(r[1])
      if text then
        local kept = vim.tbl_filter(function(l) return l ~= r[2] end, vim.split(text, "\n", { plain = true }))
        write_file(r[1], table.concat(kept, "\n"))
      end
    end
    LC.say(("Undid %d clangd link(s) and %d git exclude line(s)."):format(#links, #excludes))

    -- 2. git's editor.
    undo_git(M)

    -- 3. The `nvim` command.
    undo_entry(M)

    -- 4. Longhand's own state: into the trash, or gone.
    for _, f in ipairs({ "install.tsv", "clangd-links.tsv", "git-excludes.tsv", "candidate.json", "pending.json" }) do
      os.remove(joinpath(DIR.records, f))
    end
    os.remove(FILE.marker)
    rm(DIR.trash)
    if keep then
      vim.fn.mkdir(DIR.trash, "p")
      for _, k in ipairs({ "config", "data", "state" }) do
        if lexists(DIR[k]) then mv(DIR[k], joinpath(DIR.trash, k)) end
      end
      write_file(joinpath(DIR.trash, "saved-at"), os.date("%Y-%m-%d %H:%M") .. "\n")
      write_file(joinpath(DIR.trash, "created-dirs"), table.concat(M["created-dir"] or {}, "\n") .. "\n")
      LC.say("Kept plugins, tools, generations and history in " .. DIR.trash)
    else
      for _, d in ipairs({ DIR.config, DIR.data, DIR.state }) do rm(d) end
    end
    rm(DIR.cache)

    -- 5. The configuration that was here before.
    for _, d in ipairs(M.backup or {}) do
      if lexists(d .. "-orig") then
        if lexists(d) then LC.warn(d .. " exists again; your original stays at " .. d .. "-orig")
        else mv(d .. "-orig", d); LC.say("Restored " .. d) end
      end
    end

    -- 6. Our Neovim, then empty parents created by the install.
    local in_use = false
    for name in vim.fs.dir(DIR.opt) do
      local dir = joinpath(DIR.opt, name)
      if name:match("^nvim%-v") and not remove_build(dir, 10000) then
        in_use = true
        LC.warn(dir .. " is in use by a running Neovim and was kept; close it, then delete that folder.")
      end
    end
    if not in_use then pcall(rm, DIR.opt) end
    for _, d in pairs(Platform.nvim_dirs("longhand-uninstall")) do pcall(rm, d) end   -- this process's own log
    local dirs = M["created-dir"] or {}
    table.sort(dirs, function(a, b) return #a > #b end)
    for _ = 1, 2 do for _, d in ipairs(dirs) do uv.fs_rmdir(d) end end

    if #packages > 0 then
      LC.say("System packages installed for Longhand were kept (other programs may use them):")
      for _, p in ipairs(packages) do LC.say("    " .. p[2]) end
    end
    LC.say("Longhand has been removed.")
  end

  -- Hand the uninstall to a Neovim that runs from a temporary copy and waits
  -- for this process to exit: nothing can delete the directories it is using.
  -- From the editor (detached) or the terminal (in front, except on Windows).
  -- Prefix of the uninstaller's working directory in the system temp folder.
  LC.UNINSTALL_PREFIX = "longhand-uninstall-"

  function LC.uninstall_handoff(keep, from_editor)
    -- The uninstaller runs from a copy of this file (and, on Windows, of
    -- Neovim) in a directory of its own, which must outlive this Neovim:
    --   * Not Neovim's private temp directory (vim.fn.tempname()): Neovim
    --     deletes that directory when it exits, which may be before the
    --     uninstaller has even read its copy.
    --   * In the system temp folder (uv.os_tmpdir(): $TMPDIR or /tmp, %TEMP%
    --     on Windows), under a unique name made by fs_mkdtemp: it creates the
    --     directory atomically, readable by you alone (mode 0700), so another
    --     user's file of the same name can neither collide with it nor
    --     redirect it elsewhere.
    -- The directory stays afterwards, with the log in it. Leftovers of earlier
    -- uninstalls are removed first, if they are yours: Windows never empties
    -- %TEMP% by itself, and each one holds a copy of Neovim there.
    local base = uv.os_tmpdir()
    for name, kind in vim.fs.dir(base) do
      if kind == "directory" and vim.startswith(name, LC.UNINSTALL_PREFIX) then
        local old = joinpath(base, name)
        local st = uv.fs_lstat(old)
        if st and (IS_WIN or st.uid == uv.getuid()) then pcall(rm, old) end
      end
    end
    local tmp, err = uv.fs_mkdtemp(joinpath(base, LC.UNINSTALL_PREFIX .. "XXXXXX"))
    if not tmp then fail("cannot create a working directory in " .. base .. ": " .. tostring(err)) end
    local script = joinpath(tmp, "init.lua")
    uv.fs_copyfile(FILE.init, script)
    local bin = vim.v.progpath
    if IS_WIN then   -- a running .exe cannot be deleted: run a copy that lives in TEMP
      copy_tree(vim.fs.dirname(vim.fs.dirname(bin)), joinpath(tmp, "nvim"))
      bin = build_exe(joinpath(tmp, "nvim"))
    end
    local log = joinpath(tmp, "uninstall.log")
    local args = { "--clean", "-l", script, "uninstall", "--relocated", "--yes", keep and "--keep-state" or "--discard-state",
      "--target", Platform.APPNAME, "--log", log }
    local env = { NVIM_APPNAME = "longhand-uninstall" }
    if from_editor or IS_WIN then
      vim.list_extend(args, { "--wait-pid", tostring(uv.os_getpid()) })
      -- detached = true: the uninstaller gets its own process group and
      -- outlives this Neovim; unref() lets this one exit without waiting.
      local handle = uv.spawn(bin, { args = args, env = env_with(env), detached = true }, function() end)
      if handle then handle:unref() end
      return log
    end
    os.exit(run_tty(bin, args, env_with(env)))
  end
end

-- ── Script mode ends here ────────────────────────────────────────────────────
-- `nvim -l init.lua <command>` runs the command and leaves before any editor
-- code (options, plugins, UI) is touched. A normal start has no arg[0].
if Platform.SCRIPT then
  local HELP = [[
Longhand — script commands (README.md is the full guide)

  nvim -l init.lua install [--yes] [--git-editor]
      Install Longhand from this file (any Neovim 0.12 or newer). When it is
      already installed, this file replaces the live generation after a
      warning and a question (the generations stored so far are kept).

  nvim -l init.lua help
      This text.

Once installed, run the commands below with Longhand's own Neovim, by its
full path, so an older `nvim` earlier on PATH plays no part (Windows:
%LOCALAPPDATA%\longhand\current\bin\nvim.exe, %LOCALAPPDATA%\nvim\init.lua):

  ~/.local/bin/nvim -l ~/.config/nvim/init.lua update [vX.Y.Z]
      Move to the newest published release of Longhand (or to the one named)
      as a candidate; your own changes to init.lua are merged in. The same as
      :Longhand update inside the IDE.

  ~/.local/bin/nvim -l ~/.config/nvim/init.lua uninstall [--keep-state | --discard-state] [--yes]
      Remove Longhand and bring back the configuration found before install.

  Normally started for you by install.sh / install.ps1, which first add the
  system packages and fetch the pinned Neovim. They pass one more option:
      --archive FILE   the Neovim release archive they downloaded; unpacked
                       instead of downloading it a second time
]]

  -- _G.arg is the argument list of `nvim -l init.lua <args>`: arg[0] is the
  -- script's path, arg[1] the command, arg[2...] its options.
  local function parse(a)
    local o, i = { cmd = a[1] }, 2
    while a[i] do
      local x = a[i]
      if x == "--yes" or x == "-y" then o.yes = true
      elseif x == "--git-editor" then o.git_editor = true
      elseif x == "--keep-state" then o.keep = true
      elseif x == "--discard-state" then o.keep = false
      elseif x == "--relocated" then o.relocated = true
      elseif x == "--wait-pid" then i = i + 1; o.wait_pid = tonumber(a[i])
      elseif x == "--target" then i = i + 1; o.target = a[i]
      elseif x == "--log" then i = i + 1; o.log = a[i]
      elseif x == "--archive" then i = i + 1; o.archive = a[i]
      elseif o.cmd == "update" and x:match("^v%d+%.%d+%.%d+$") then o.release = x
      else LC.fail("unknown option " .. x .. " (see: nvim -l init.lua help)") end
      i = i + 1
    end
    return o
  end

  -- Every failure is an error() with a message (LC.fail); pcall catches it
  -- here, so the user sees one "xx" line and exit code 1, not a stack trace.
  local ok, err = pcall(function()
    local o = parse(_G.arg)
    LC.yes, LC.log = o.yes or false, o.log
    -- Absolute, because the installer later runs with other working directories.
    LC.archive = o.archive and vim.fn.fnamemodify(o.archive, ":p") or nil
    if o.cmd == "install" then
      LC.install(o)
    elseif o.cmd == "update" then
      LC.update(o)
    elseif o.cmd == "uninstall" then
      if o.relocated then return LC.uninstall(o) end   -- the handed-over half
      if not Fs.lexists(FILE.marker) then LC.fail("Longhand is not installed in " .. DIR.config) end
      local keep = o.keep
      if keep == nil then
        keep = LC.ask("Keep Longhand's state (plugins, tools, generations) in " .. DIR.trash .. " for a later install?", true)
      end
      local log = LC.uninstall_handoff(keep, false)   -- Unix: runs here and exits
      LC.say("Uninstalling in the background (Windows cannot delete a running Neovim); log: " .. log)
    elseif o.cmd == nil or o.cmd == "help" or o.cmd == "--help" or o.cmd == "-h" then
      Platform.print(HELP)
    else
      LC.fail("unknown command '" .. o.cmd .. "' (see: nvim -l init.lua help)")
    end
  end)
  if not ok then
    Platform.print("xx  " .. tostring(err) .. "\n", 2)
    if LC.log then
      local f = io.open(LC.log, "a")
      if f then f:write("xx  ", tostring(err), "\n"); f:close() end
    end
    -- An install or update that stopped halfway puts back what it changed
    -- (section 3, "Cancel and undo"); for other commands this does nothing.
    LC.undo("Stopped.")
    os.exit(1)
  end
  os.exit(0)   -- leave here: none of the editor code below runs in script mode
end

-- ============================================================================
-- 4. Sandbox — private directories, caches and PATH for this Neovim
-- ============================================================================
-- From here on we are the editor, and these directories are ours to write.
-- <leader> in a mapping stands for this key. It must be set before any
-- mapping is made: a mapping records the leader at the time it is created.
vim.g.mapleader = SETTINGS.leader
-- vim._core.ui2 is internal and still experimental, hence pcall.
if SETTINGS.ui2 then pcall(function() require("vim._core.ui2").enable({}) end) end

for _, d in ipairs({ DIR.bin, DIR.runtimes, DIR.records, DIR.gens, DIR.clangd, DIR.xdg, DIR.dl }) do
  vim.fn.mkdir(d, "p")   -- "p": create parents too, and no error if it exists
end

-- Add a directory to PATH for this Neovim process only. Children inherit it;
-- the shell you started from never sees it.
local function path_add(dir, prepend)
  if not dir or vim.fn.isdirectory(dir) == 0 then return end
  local entry = IS_WIN and (dir:gsub("/", "\\")) or dir
  local current = vim.env.PATH or ""
  for e in vim.gsplit(current, Platform.PATH_SEP, { plain = true }) do
    if e == entry then return end
  end
  vim.env.PATH = prepend and (entry .. Platform.PATH_SEP .. current) or (current .. Platform.PATH_SEP .. entry)
end

-- Package managers love to scribble caches into $HOME. Keep the ones Mason
-- triggers inside our sandbox. (Go's module cache and Cargo's registry are
-- left alone: they belong to toolchains you already own.)
vim.env.npm_config_cache = joinpath(DIR.cache, "npm")
vim.env.npm_config_update_notifier = "false"
vim.env.PIP_CACHE_DIR = joinpath(DIR.cache, "pip")
vim.env.PIP_DISABLE_PIP_VERSION_CHECK = "1"

-- wget (Mason's fallback downloader) keeps an HSTS database in $HOME; give it
-- a private config that turns that off — unless you already configure wget.
if not vim.env.WGETRC and vim.fn.filereadable(joinpath(HOME, ".wgetrc")) == 0 then
  local rc = joinpath(DIR.home, "wgetrc")
  if vim.fn.filereadable(rc) == 0 then vim.fn.writefile({ "hsts = off" }, rc) end
  vim.env.WGETRC = rc
end

path_add(DIR.bin)   -- appended: a tool you installed yourself always wins

-- Windows: winget's WinLibs, when the PATH this Neovim got has no gcc yet (see
-- winlibs_bin). clangd and the run keys look for it there.
if IS_WIN and not exe("gcc") then path_add(Platform.winlibs_bin()) end

-- ============================================================================
-- 5. Editor options — display, editing, indentation, clipboard
-- ============================================================================
-- vim.opt.X = value is :set X=value (the primer at the top lists such forms).
local o = vim.opt

o.number         = true
o.relativenumber = true
o.termguicolors  = true
o.signcolumn     = "yes"
o.splitbelow     = true
o.splitright     = true
o.updatetime     = 120
o.mouse          = "a"     -- keyboard first; the mouse is for the occasional selection
o.ignorecase     = true
o.smartcase      = true
o.scrolloff      = 7
o.undofile       = true    -- undo history survives restarts (kept under stdpath("state"))
o.confirm        = true    -- ask instead of failing on :q with unsaved changes
-- The arrow keys cross line ends: <Left> at the start of a line goes to the
-- end of the one above, in Normal mode (< >) and Insert mode ([ ]) alike;
-- h and l stay within the line. Backspace already does it (b, the default).
o.whichwrap:append("<,>,[,]")

-- Swap files stay, as Neovim has them: they warn when a file is open in two
-- Nvims, and keep unsaved changes after a crash. Neovim already deletes, without
-- a word, a swap file whose Nvim has exited on this host and which holds no
-- unsaved change, and opens the file of a running Nvim with only a W325 note;
-- so E325 is left for swap files with something in them. swapfile = false
-- turns swap files off altogether.
if not SETTINGS.swapfile then o.swapfile = false end

-- Cursor shape follows the mode: block / beam / underline (terminal permitting).
o.guicursor = "n-v-c:block,i-ci-ve:ver25,r-cr:hor20,o:hor50"

-- Two-space indentation is the house default; section 6 adapts it per
-- language and defers to .editorconfig whenever a project ships one.
o.tabstop     = 2
o.softtabstop = 2
o.shiftwidth  = 2
o.expandtab   = true
o.smarttab    = true
o.autoindent  = true
o.smartindent = true

-- Extra filetype rules: assembly sources and JSP pages.
-- vim.filetype.add() teaches Neovim filename → filetype rules; the filetype
-- then decides syntax, indentation, language server and so on.
-- Assembly is GNU as ("asm") unless the file says otherwise in its first five
-- lines, as Neovim reads it: "; asmsyntax=nasm" makes a NASM file. Neovim's own
-- guesses beyond that (TI, VMS assemblers) are left out on purpose.
do
  local function asm_type(_, buf)
    local head = " " .. table.concat(vim.api.nvim_buf_get_lines(buf, 0, 5, false), " "):lower() .. " "
    return head:match("%sasmsyntax=(%w+)%s") or "asm"
  end
  vim.filetype.add({
    extension = { S = asm_type, s = asm_type, asm = asm_type, inc = asm_type, jsp = "jsp" },
  })
end

-- Legacy providers serve old remote plugins only. Switching them off keeps
-- startup free of probes and :checkhealth free of noise.
-- vim.g.loaded_X_provider = 0 tells Neovim that provider is "already loaded",
-- so it never goes looking for it.
vim.g.loaded_ruby_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_node_provider = 0
if not SETTINGS.python_provider then vim.g.loaded_python3_provider = 0 end

-- Clipboard. Copying goes through OSC 52 when Neovim has no clipboard that
-- reaches you: over SSH (the server's clipboard is not yours), and wherever
-- no clipboard tool exists at all, as on a server after sudo or su, which
-- drop the SSH_* variables. OSC 52 is an escape sequence that travels back
-- to the terminal you are typing in, which puts the text on your local
-- clipboard. Pasting reads from a local cache, because few terminals allow
-- programs to read the clipboard.
--   desktop  a forwarded or local X/Wayland clipboard tool: always preferred
--   own      a clipboard Neovim finds by itself: macOS, Windows, WSL's
--            win32yank, or tmux's paste buffer
do
  local remote = vim.env.SSH_TTY or vim.env.SSH_CONNECTION
  local desktop = (vim.env.WAYLAND_DISPLAY and exe("wl-copy"))
    or (vim.env.DISPLAY and (exe("xclip") or exe("xsel")))
  local own = OS ~= "linux" or exe("win32yank.exe") or vim.env.TMUX
  if not desktop and (remote or not own) then
    local osc52 = require("vim.ui.clipboard.osc52")
    local cache = { {}, "v" }
    local function copy(reg)
      local send = osc52.copy(reg)
      return function(lines, regtype)
        cache = { lines, regtype }
        send(lines)
      end
    end
    local function paste() return cache end
    -- vim.g.clipboard replaces Neovim's search for a clipboard tool: "copy"
    -- and "paste" give a function per register ("+" and "*"). :help clipboard
    vim.g.clipboard = {
      name  = "OSC 52 (copy) + local cache (paste)",
      copy  = { ["+"] = copy("+"), ["*"] = copy("*") },
      paste = { ["+"] = paste, ["*"] = paste },
    }
  end
  -- 'clipboard' = "unnamedplus": plain y/p use the system clipboard ("+).
  if vim.g.clipboard or vim.fn.has("clipboard") == 1 then
    o.clipboard = "unnamedplus"
  end
end

-- ============================================================================
-- 5a. Keys — binding the actions of section 1a
-- ============================================================================
package.preload["longhand.keys"] = function()
  -- Every key below is set through bind(id, …), lazy_keys(…) or blink_keys(…),
  -- which look its keys up by action id: KEYS gives the defaults, and
  -- SETTINGS.keys replaces them. Nothing else sets a key of Longhand's own.
  local ACTION = {}   -- action id -> its row in KEYS.actions
  for _, a in ipairs(KEYS.actions) do ACTION[a[1]] = a end

  local function as_list(v) return type(v) == "table" and v or { v } end

  -- A value of SETTINGS.keys that names keys: false, a key, or a list of keys.
  local function valid_keys(v)
    if v == false or type(v) == "string" then return true end
    if type(v) ~= "table" then return false end
    for _, k in ipairs(v) do if type(k) ~= "string" then return false end end
    return true
  end

  -- An action's keys after the keymap scheme and SETTINGS.keys: not named in
  -- either keeps the row's; false leaves it without a key; a key or a list of
  -- keys replaces them. A value that is none of these keeps the row's (and is
  -- reported below).
  local SCHEME = SETTINGS.keymap and KEYS.scheme and KEYS.scheme.keys or {}
  local function keys_of(id)
    local a = assert(ACTION[id], "no key action " .. id)
    local mine = SETTINGS.keys[id]
    if mine == nil then mine = SCHEME[id] end
    if mine == nil or not valid_keys(mine) then return as_list(a[3]) end
    if mine == false then return {} end
    return as_list(mine)
  end

  -- A key as the user types it, for messages: "<leader>aa" is "<Space>aa".
  local function typed(key)
    return (key:gsub("<[Ll][Ee][Aa][Dd][Ee][Rr]>", function() return vim.fn.keytrans(SETTINGS.leader) end))
  end
  -- An action's first key, typed: keytext("agent.terminal") is "<Space>aa".
  local function keytext(id)
    local k = keys_of(id)[1]
    return k and typed(k) or ("(no key for " .. id .. " in SETTINGS.keys)")
  end

  -- Map an action's keys to rhs. opts as for vim.keymap.set; the description
  -- comes from the action unless opts gives one.
  local function bind(id, rhs, opts)
    local a = assert(ACTION[id], "no key action " .. id)
    opts = vim.tbl_extend("force", { desc = a[4] }, opts or {})
    for _, k in ipairs(keys_of(id)) do vim.keymap.set(a[2], k, rhs, opts) end
  end

  -- The `keys` of a lazy.nvim plugin spec: { { id, rhs }, … }. lazy.nvim
  -- loads the plugin the first time one of them is pressed. An action whose
  -- setting (`when`) is off gets no key.
  local function lazy_keys(list)
    local out = {}
    for _, item in ipairs(list) do
      local a = assert(ACTION[item[1]], "no key action " .. item[1])
      for _, k in ipairs(a.when and not SETTINGS[a.when] and {} or keys_of(item[1])) do
        -- Named fields of the item (remap = true for a <Plug> key) pass through.
        local spec = { k, item[2], mode = a[2], desc = a[4] }
        for name, v in pairs(item) do if type(name) == "string" then spec[name] = v end end
        out[#out + 1] = spec
      end
    end
    return out
  end

  -- blink.cmp's keymap: { [id] = { blink actions } } becomes { [key] = … }.
  local function blink_keys(list)
    local out = { preset = "none" }
    for id, actions in pairs(list) do
      for _, k in ipairs(keys_of(id)) do out[k] = actions end
    end
    return out
  end

  -- SETTINGS.keys is checked once, at startup: an id KEYS does not have, a
  -- value that is not a key, or two actions on one key in the same mode and
  -- place, where only one of them can work. :Longhand doctor repeats it.
  local KEY_PROBLEMS = {}
  do
    for id, v in pairs(SETTINGS.keys) do
      if not ACTION[id] then
        KEY_PROBLEMS[#KEY_PROBLEMS + 1] = ("SETTINGS.keys: no action %q (the ids are in KEYS, section 1a)"):format(id)
      elseif not valid_keys(v) then
        KEY_PROBLEMS[#KEY_PROBLEMS + 1] = ("SETTINGS.keys[%q]: a key, a list of keys, or false"):format(id)
      end
    end
    local seen = {}
    for _, a in ipairs(KEYS.actions) do
      -- Keys of the completion menu and of plugin options act everywhere, as
      -- global ones do; clangd's keys sit in the same buffers as the LSP ones.
      local place = a.scope or "global"
      if place == "complete" or place == "plugin" then place = "global" end
      if place == "clangd" then place = "lsp" end
      if not a.when or SETTINGS[a.when] then
        for _, k in ipairs(keys_of(a[1])) do
          local norm = vim.fn.keytrans(vim.keycode(typed(k)))
          for _, m in ipairs(as_list(a[2])) do
            local slot = m .. " " .. place .. " " .. norm
            if seen[slot] then
              KEY_PROBLEMS[#KEY_PROBLEMS + 1] = ("%s (mode %s) is the key of both %s and %s: only one can work; change one in SETTINGS.keys")
                :format(typed(k), m, seen[slot], a[1])
            else
              seen[slot] = a[1]
            end
          end
        end
      end
    end
    for _, p in ipairs(KEY_PROBLEMS) do Platform.settings_problem(p) end
  end
  return { ACTION = ACTION, KEY_PROBLEMS = KEY_PROBLEMS, as_list = as_list, valid_keys = valid_keys, bind = bind, blink_keys = blink_keys, keys_of = keys_of, keytext = keytext, lazy_keys = lazy_keys, typed = typed }
end
local Keys = require("longhand.keys")

-- ============================================================================
-- 6. Habits
-- ============================================================================
package.preload["longhand.habits"] = function()

  -- Cursor cross: cursorline + cursorcolumn in the active window only,
  -- toggled with <leader>tx. Colours come from the colorscheme; if it forgets
  -- CursorColumn, we borrow CursorLine's.
  vim.g.cursor_cross = true
  local NO_CROSS = { longhand = true, ["neo-tree"] = true, fzf = true, toggleterm = true, lazy = true, mason = true }

  -- vim.wo[win] holds the options of one window; vim.bo[buf] those of one buffer.
  local function cross_apply(win, on)
    if not vim.api.nvim_win_is_valid(win) then return end   -- the window may be closed already
    local buf = vim.api.nvim_win_get_buf(win)
    if on and (NO_CROSS[vim.bo[buf].filetype] or vim.bo[buf].buftype == "terminal") then on = false end
    vim.wo[win].cursorline = on
    vim.wo[win].cursorcolumn = on
  end

  local function cross_fix_hl()
    -- nvim_get_hl(0, ...) reads a highlight group from the global namespace (0);
    -- link = false follows links to the colours actually used.
    local hl = vim.api.nvim_get_hl(0, { name = "CursorColumn", link = false })
    if not (hl.bg or hl.ctermbg or hl.reverse or hl.underline) then
      vim.api.nvim_set_hl(0, "CursorColumn", { link = "CursorLine" })
    end
  end

  -- One augroup for this section's autocmds (clear = true: never registered twice).
  local habits = vim.api.nvim_create_augroup("longhand_habits", { clear = true })
  vim.api.nvim_create_autocmd("ColorScheme", { group = habits, callback = cross_fix_hl })
  -- A list of events: the callback runs for each of them.
  vim.api.nvim_create_autocmd({ "VimEnter", "WinEnter", "BufWinEnter", "FileType" }, {
    group = habits,
    callback = function() cross_apply(vim.api.nvim_get_current_win(), vim.g.cursor_cross) end,
  })
  vim.api.nvim_create_autocmd("WinLeave", {
    group = habits,
    callback = function() cross_apply(vim.api.nvim_get_current_win(), false) end,
  })
  -- A Normal-mode ("n") mapping whose right-hand side is a Lua function.
  Keys.bind("toggle.cursor_cross", function()
    vim.g.cursor_cross = not vim.g.cursor_cross
    cross_apply(vim.api.nvim_get_current_win(), vim.g.cursor_cross)
  end)

  -- Column guides at 80/100/120: gentle fences against runaway lines.
  local function guides(on)
    vim.g.column_guides = on
    vim.opt.colorcolumn = on and "80,100,120" or ""
  end
  guides(true)
  local function guides_toggle() guides(not vim.g.column_guides) end
  -- Commands without arguments: opts may be empty (nargs defaults to 0).
  vim.api.nvim_create_user_command("ColumnGuidesToggle", guides_toggle, {})
  vim.api.nvim_create_user_command("ColumnGuidesOn", function() guides(true) end, {})
  vim.api.nvim_create_user_command("ColumnGuidesOff", function() guides(false) end, {})
  Keys.bind("toggle.column_guides", guides_toggle)

  -- Trailing whitespace shows as · in the windows of ordinary files (not in
  -- terminals, file trees, finders or the start screen). Tabs stay invisible, so
  -- a Makefile is not covered in marks. Insert mode hides the dots until it
  -- ends: the spaces being typed would flicker in and out of view.
  if SETTINGS.show_trailing then
    o.listchars = "tab:  ,trail:·,nbsp:␣"
    local trailing = vim.api.nvim_create_augroup("longhand_trailing", { clear = true })
    vim.api.nvim_create_autocmd({ "BufWinEnter", "FileType", "TermOpen" }, {
      group = trailing,
      callback = function() vim.wo.list = vim.bo.buftype == "" end,
    })
    vim.api.nvim_create_autocmd("InsertEnter", {
      group = trailing, callback = function() vim.opt_local.listchars:remove("trail") end,
    })
    vim.api.nvim_create_autocmd("InsertLeave", {
      group = trailing, callback = function() vim.cmd("setlocal listchars<") end,
    })
  end

  -- Saving turns Windows line endings (CRLF) into LF: whole-CRLF files (which
  -- Neovim reads as fileformat=dos) and the stray ^M of mixed ones alike. Not on
  -- Windows, nor where CRLF is wanted: .bat / .cmd files, and projects that ask
  -- for it in .editorconfig (end_of_line = crlf) or .gitattributes (eol=crlf, or
  -- -text). Opening such a file says what saving will do. u brings back the ^M
  -- of a mixed file; a whole-CRLF file returns to CRLF with :set ff=dos and :w.
  if SETTINGS.unix_eol and not IS_WIN then
    local eol = vim.api.nvim_create_augroup("longhand_eol", { clear = true })

    local function has_crlf(buf)
      return vim.bo[buf].fileformat == "dos"
        or vim.api.nvim_buf_call(buf, function() return vim.fn.search([[\r$]], "nw") > 0 end)
    end

    -- Whether this buffer keeps its CRLF. git is asked once per buffer, and
    -- only for files that have CRLF at all.
    local function keeps_crlf(buf)
      local bo = vim.bo[buf]
      if bo.buftype ~= "" or bo.binary or not bo.modifiable or bo.filetype == "dosbatch" then return true end
      local ec = vim.b[buf].editorconfig
      if type(ec) == "table" and ec.end_of_line == "crlf" then return true end
      if vim.b[buf].lh_git_crlf == nil then
        local file = vim.api.nvim_buf_get_name(buf)
        local r = Proc.run({ "git", "check-attr", "eol", "text", "--", vim.fs.basename(file) },
          { cwd = vim.fs.dirname(file), text = true })
        local out = r.code == 0 and r.stdout or ""
        vim.b[buf].lh_git_crlf = out:find(": eol: crlf") ~= nil or out:find(": text: unset") ~= nil
      end
      return vim.b[buf].lh_git_crlf
    end

    vim.api.nvim_create_autocmd("BufReadPost", {
      group = eol,
      callback = function(ev)
        -- Scheduled: .editorconfig is read on the same event, after us.
        vim.schedule(function()
          if vim.api.nvim_buf_is_valid(ev.buf) and has_crlf(ev.buf) and not keeps_crlf(ev.buf) then
            notify("This file has Windows line endings (CRLF); saving converts them to LF (unix_eol = false keeps them).")
          end
        end)
      end,
    })
    vim.api.nvim_create_autocmd("BufWritePre", {
      group = eol,
      callback = function(ev)
        if not has_crlf(ev.buf) or keeps_crlf(ev.buf) then return end
        vim.api.nvim_buf_call(ev.buf, function()   -- :wall saves buffers not on screen too
          local view = vim.fn.winsaveview()
          vim.cmd([[keepjumps keeppatterns silent! %s/\r$//e]])
          vim.fn.winrestview(view)
        end)
        vim.bo[ev.buf].fileformat = "unix"
        notify("Converted Windows line endings to LF.")
      end,
    })
  end

  -- Return to the last cursor position when a file is reopened. Scheduled so
  -- that the filetype is already known when we check the exclusions. Whatever
  -- opened the file may already have placed the cursor (a jump to a definition,
  -- a grep or quickfix result, `nvim +42 file`); that runs before this, so the
  -- position is restored only while the cursor is still where every file opens,
  -- at the very start. A file with no remembered position has '" at the start
  -- too, and is left alone.
  local NO_RESTORE = { gitcommit = true, gitrebase = true, help = true, qf = true, ["neo-tree"] = true }
  vim.api.nvim_create_autocmd("BufReadPost", {
    group = habits,
    callback = function(ev)
      vim.schedule(function()
        if not vim.api.nvim_buf_is_valid(ev.buf) or vim.bo[ev.buf].buftype ~= "" then return end
        if NO_RESTORE[vim.bo[ev.buf].filetype] then return end
        if vim.api.nvim_get_current_buf() ~= ev.buf then return end
        -- The '"' mark is where the cursor was when the buffer was last left;
        -- Neovim keeps it across sessions in its shada file.
        local cur = vim.api.nvim_win_get_cursor(0)
        if cur[1] ~= 1 or cur[2] ~= 0 then return end
        local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
        if (mark[1] > 1 or mark[2] > 0) and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
          pcall(vim.api.nvim_win_set_cursor, 0, mark)
        end
      end)
    end,
  })

  -- Briefly highlight what was just yanked.
  vim.api.nvim_create_autocmd("TextYankPost", {
    group = habits,
    callback = function() vim.hl.hl_op({ timeout = 150 }) end,
  })

  -- The parameter being typed, in the signature window that opens after "(":
  -- bold and underlined, in its own syntax colour. blink links it to Search,
  -- whose background that window does not show; what is left is dark text on
  -- a dark background. Set before blink sets its default (blink does not
  -- override a colour already set), and again for every colour scheme.
  local function signature_colour()
    vim.api.nvim_set_hl(0, "BlinkCmpSignatureHelpActiveParameter", { bold = true, underline = true })
  end
  signature_colour()
  vim.api.nvim_create_autocmd("ColorScheme", { group = habits, callback = signature_colour })

  -- Colours of Longhand's own highlights, worked out from the colour scheme
  -- rather than written in, so that they keep its look: one of its colours,
  -- darker (on a dark background) or lighter (on a light one), its hue
  -- unchanged, just far enough to be seen. Far enough is a WCAG contrast
  -- ratio: 1 for the same colour, 21 for black on white; text wants 4.5.
  -- They are worked out again on every ColorScheme.
  local Colour = {}
  -- The colour (a number) of the first { group, "fg" | "bg" } the scheme sets.
  function Colour.of(...)
    for _, s in ipairs({ ... }) do
      local h = vim.api.nvim_get_hl(0, { name = s[1], link = false })
      local key = h.reverse and (s[2] == "fg" and "bg" or "fg") or s[2]
      if h[key] then return h[key] end
    end
  end
  local function channel(c, i) return math.floor(c / 256 ^ (3 - i)) % 256 end
  local function luminance(c)
    local l = 0
    for i, w in ipairs({ 0.2126, 0.7152, 0.0722 }) do
      local v = channel(c, i) / 255
      l = l + w * (v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4)
    end
    return l
  end
  function Colour.contrast(a, b)
    local x, y = luminance(a), luminance(b)
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
  end
  -- The first colour on the way from a to b (1 % steps) that ok accepts; b if none.
  function Colour.first(a, b, ok)
    for step = 0, 100 do
      local c = 0
      for i = 1, 3 do c = c * 256 + math.floor(channel(a, i) + (channel(b, i) - channel(a, i)) * step / 100 + 0.5) end
      if ok(c) then return c end
    end
    return b
  end
  -- A background for whole lines in the hue of `accent`: from black (dark
  -- scheme) or white toward it, the first beyond the editor's background by
  -- `need` and the cursor line's by `cursor`. nil without the colours.
  function Colour.tint(accent, need, cursor)
    local bg, cl = Colour.of({ "Normal", "bg" }), Colour.of({ "CursorLine", "bg" })
    if not (accent and bg) then return nil end
    local dark = vim.o.background == "dark"
    return Colour.first(dark and 0 or 0xffffff, accent, function(c)
      return (luminance(c) > luminance(bg)) == dark and Colour.contrast(c, bg) >= need
        and (not cl or Colour.contrast(c, cl) >= cursor)
    end)
  end
  -- Text on `bg`: of the colours given (nil ones skipped), the one that reads
  -- best; bg moved away from it until they reach `need`. Returns fg, bg.
  function Colour.label(bg, need, ...)
    local fg
    for i = 1, select("#", ...) do
      local c = select(i, ...)
      if c and (not fg or Colour.contrast(c, bg) > Colour.contrast(fg, bg)) then fg = c end
    end
    if not fg then return nil, bg end
    local away = luminance(fg) > luminance(bg) and 0 or 0xffffff
    return fg, Colour.first(bg, away, function(c) return Colour.contrast(fg, c) >= need end)
  end
  -- LonghandMenuSel: the line picked in Longhand's menus (the update menu, the
  -- update-unsafe checklist). Their windows float, and CursorLine has a
  -- float's own background in some schemes; a menu's selection (PmenuSel) is
  -- made for this, with its text made readable if the scheme's is not.
  local function menu_colour()
    local bg = Colour.of({ "PmenuSel", "bg" }, { "Visual", "bg" })
    if not bg then return vim.api.nvim_set_hl(0, "LonghandMenuSel", { link = "PmenuSel" }) end
    local fg, sel = Colour.label(bg, 4.5, Colour.of({ "PmenuSel", "fg" }), Colour.of({ "Normal", "fg" }), Colour.of({ "Normal", "bg" }))
    vim.api.nvim_set_hl(0, "LonghandMenuSel", { fg = fg, bg = sel })
  end
  menu_colour()
  vim.api.nvim_create_autocmd("ColorScheme", { group = habits, callback = menu_colour })

  -- Highlighted lines, for this session: in Normal mode, mm highlights the line
  -- under the cursor, or clears it if it is highlighted; m<Space> clears every
  -- highlighted line in the buffer. A count is ignored. Each is an extmark, so
  -- it follows its line as lines are added or deleted above it; deleting the
  -- line hides it (invalidate), and undoing the deletion brings it back. mm takes
  -- the place of mark m; ma, mb and the other marks are as they were.
  local line_marks = vim.api.nvim_create_namespace("longhand_line_marks")
  local function line_marks_colour()
    -- The scheme's TODO yellow as a background (like a changed line in a
    -- diff): plain to see, and not the cursor line's colour.
    local bg = Colour.tint(Colour.of({ "Todo", "bg" }, { "Todo", "fg" }, { "DiagnosticWarn", "fg" }), 1.3, 1.2)
    vim.api.nvim_set_hl(0, "LonghandLineMark", bg and { bg = bg } or { link = "Visual" })
  end
  line_marks_colour()
  vim.api.nvim_create_autocmd("ColorScheme", { group = habits, callback = line_marks_colour })
  -- The mark itself draws nothing: it is a point that follows its line (its
  -- hl_group makes Neovim redraw the line when it comes or goes). The line's
  -- colour is drawn each time the line is, below Tree-sitter's and the LSP's. An
  -- extmark's line_hl_group would cover the symbol under the cursor and the
  -- TODO labels, whatever its priority.
  vim.api.nvim_set_decoration_provider(line_marks, {
    on_win = function(_, _, buf)   -- false: nothing to draw in this window
      return #vim.api.nvim_buf_get_extmarks(buf, line_marks, 0, -1, { limit = 1 }) > 0
    end,
    on_line = function(_, _, buf, row)
      for _, m in ipairs(vim.api.nvim_buf_get_extmarks(buf, line_marks, { row, 0 }, { row, -1 }, { details = true })) do
        if not m[4].invalid then
          vim.api.nvim_buf_set_extmark(buf, line_marks, row, 0, { end_row = row + 1, end_col = 0, strict = false,
            hl_group = "LonghandLineMark", hl_eol = true, ephemeral = true, priority = vim.hl.priorities.treesitter - 1 })
          return
        end
      end
    end,
  })
  Keys.bind("bookmark.toggle", function()
    local row = vim.api.nvim_win_get_cursor(0)[1] - 1
    local cleared = false
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, line_marks, { row, 0 }, { row, -1 }, { details = true })) do
      -- A hidden one (its line was deleted) is not a highlight: drop it.
      if not m[4].invalid then cleared = true end
      vim.api.nvim_buf_del_extmark(0, line_marks, m[1])
    end
    if not cleared then
      vim.api.nvim_buf_set_extmark(0, line_marks, row, 0, {
        hl_group = "LonghandLineMark", invalidate = true, undo_restore = true,
      })
    end
  end)
  Keys.bind("bookmark.clear", function()
    vim.api.nvim_buf_clear_namespace(0, line_marks, 0, -1)
  end)

  -- The highlighted lines' numbers (1-based, in order), leaving out hidden ones.
  local function marked_lines()
    local rows = {}
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, line_marks, 0, -1, { details = true })) do
      if not m[4].invalid then rows[#rows + 1] = m[2] + 1 end
    end
    return rows
  end

  -- m] / m[: the next / previous highlighted line; past the last it goes round
  -- to the first, as search does.
  local function to_marked(forward)
    local rows = marked_lines()
    if #rows == 0 then return notify("No highlighted lines in this buffer.") end
    local here, target = vim.fn.line("."), nil
    for i = forward and 1 or #rows, forward and #rows or 1, forward and 1 or -1 do
      if (forward and rows[i] > here) or (not forward and rows[i] < here) then target = rows[i]; break end
    end
    if not target then
      target = rows[forward and 1 or #rows]
      notify(forward and "Wrapped to the first highlighted line." or "Wrapped to the last highlighted line.")
    end
    vim.cmd("normal! m'")   -- so <C-o> comes back
    vim.api.nvim_win_set_cursor(0, { target, 0 })
    vim.cmd("normal! ^")
  end
  Keys.bind("bookmark.next", function() to_marked(true) end)
  Keys.bind("bookmark.prev", function() to_marked(false) end)

  -- m/: the highlighted lines in the location list (<leader>xl closes it).
  Keys.bind("bookmark.list", function()
    local rows = marked_lines()
    if #rows == 0 then return notify("No highlighted lines in this buffer.") end
    local buf, items = vim.api.nvim_get_current_buf(), {}
    for _, row in ipairs(rows) do
      items[#items + 1] = { bufnr = buf, lnum = row, text = vim.fn.getline(row) }
    end
    vim.fn.setloclist(0, {}, " ", { title = "Highlighted lines", items = items })
    vim.cmd.lopen()
  end)

  -- Files another program changes (an AI agent, git, a formatter) show at once.
  -- :checktime compares each loaded file's time on disk with the buffer's; it
  -- runs every second, and also on entering Neovim or a buffer. A timer, not
  -- the system's file watching: that misses changes on some file systems (WSL
  -- on Windows drives, network shares). FileChangedShell decides instead of
  -- Neovim's blocking prompt: an unchanged buffer is reloaded; one with unsaved
  -- edits is kept, with a note on the two ways out. Neovim then records the new
  -- time, so the note comes once per change on disk.
  vim.api.nvim_create_autocmd("FileChangedShell", {
    group = habits,
    callback = function(ev)
      local name = vim.fn.fnamemodify(ev.file, ":~:.")
      if vim.v.fcs_reason == "deleted" then
        vim.v.fcs_choice = ""
        notify(("%s was deleted on disk; the buffer keeps its text (:w writes it back)."):format(name),
          vim.log.levels.WARN)
      elseif vim.bo[ev.buf].modified then
        vim.v.fcs_choice = ""
        notify(("%s changed on disk and you have unsaved edits: :DiffOrig shows both; "
          .. ":e! loads the disk version, :w! keeps yours."):format(name), vim.log.levels.WARN)
      else
        vim.v.fcs_choice = "reload"
      end
    end,
  })
  -- :DiffOrig: the file as it is on disk, read-only, on the left of
  -- the buffer, both in diff mode, each window labelled in its winbar. Merge
  -- with Neovim's own diff keys (]c [c to move, do to take the disk's version
  -- of a change), then :w! (the file on disk is newer than the buffer, so a
  -- plain :w asks first). The left side is a scratch buffer with no file
  -- behind it, so nothing there can reach the disk; closing it ends the diff.
  -- Again, from either side: closes it.
  local function compare_disk()
    local buf, win = vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win()
    if vim.b[buf].longhand_disk then return vim.api.nvim_buf_delete(buf, { force = true }) end
    if vim.b[buf].longhand_compare and vim.api.nvim_buf_is_valid(vim.b[buf].longhand_compare) then
      return vim.api.nvim_buf_delete(vim.b[buf].longhand_compare, { force = true })
    end
    local path = vim.api.nvim_buf_get_name(buf)
    if vim.bo[buf].buftype ~= "" or path == "" or not uv.fs_stat(path) then
      return notify("This buffer has no file on disk to compare with.", vim.log.levels.WARN)
    end
    local name = vim.fn.fnamemodify(path, ":~:.")
    vim.cmd("leftabove vnew")
    local disk, dwin = vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win()
    vim.bo[disk].buftype, vim.bo[disk].bufhidden, vim.bo[disk].swapfile = "nofile", "wipe", false
    vim.api.nvim_buf_set_lines(disk, 0, -1, false, vim.fn.readfile(path))
    vim.bo[disk].filetype, vim.bo[disk].modifiable = vim.bo[buf].filetype, false
    vim.b[disk].longhand_disk = true
    vim.wo[dwin].winbar = "%#DiffDelete# Disk %* " .. name .. " as it is now (read-only)"
    local before = vim.wo[win].winbar
    vim.wo[win].winbar = "%#DiffAdd# Your buffer %* " .. name .. " with your unsaved edits; :w! saves it"
    vim.cmd("diffthis")
    vim.api.nvim_win_call(win, function() vim.cmd("diffthis") end)
    vim.b[buf].longhand_compare = disk
    vim.api.nvim_create_autocmd("BufWipeout", {
      buf = disk, once = true,
      callback = function()
        vim.schedule(function()
          if vim.api.nvim_buf_is_valid(buf) then vim.b[buf].longhand_compare = nil end
          if vim.api.nvim_win_is_valid(win) then
            vim.api.nvim_win_call(win, function() vim.cmd("diffoff") end)
            vim.wo[win].winbar = before
          end
        end)
      end,
    })
    vim.api.nvim_set_current_win(win)
  end

  local function check_disk()
    -- Not while a command line or the command-line window is being typed in.
    if vim.fn.getcmdwintype() ~= "" or vim.api.nvim_get_mode().mode:find("^[cr]") then return end
    pcall(vim.cmd, "silent! checktime")
  end
  vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter" }, { group = habits, callback = check_disk })
  if not HEADLESS then
    uv.new_timer():start(1000, 1000, vim.schedule_wrap(check_disk))
  end
  -- :DiffOrig is Vim's name for this (its defaults.vim has one); Neovim only
  -- shows it in its help. Should Neovim come to define it, its own stays.
  if vim.fn.exists(":DiffOrig") == 0 then
    vim.api.nvim_create_user_command("DiffOrig", compare_disk,
      { desc = "Compare this buffer with the file on disk (again: close)" })
  end
  return { habits = habits, Colour = Colour }
end
local Habits = require("longhand.habits")

-- ============================================================================
-- 7. Global keymaps
-- ============================================================================
package.preload["longhand.keymaps"] = function()
  -- bind(id, rhs, opts) maps the keys of an action of KEYS (sections 1a, 5a);
  -- map, vim.keymap.set itself, is left for the keys of Longhand's own windows
  -- (a report's q, the start screen's menu letters, which come from KEYS too).
  local map = vim.keymap.set

  -- Window navigation, with arrow fallbacks for terminals that mangle <C-h> or
  -- swallow <C-l>. <BS> is deliberately left alone: in Normal mode it keeps
  -- Vim's own meaning, one character back without touching the text.
  Keys.bind("window.left", "<C-w>h")
  Keys.bind("window.down", "<C-w>j")
  Keys.bind("window.up", "<C-w>k")
  Keys.bind("window.right", "<C-w>l")
  Keys.bind("window.left_alt", "<C-w>h")
  Keys.bind("window.right_alt", "<C-w>l")

  -- <leader>bo: close the other buffers, except what closing could lose or
  -- disturb: a buffer with unsaved changes, one on screen in any window of any
  -- tab, and anything that is not a plain file (a terminal, the agent's).
  Keys.bind("buffer.close_others", function()
    local cur, shown = vim.api.nvim_get_current_buf(), {}
    for _, win in ipairs(vim.api.nvim_list_wins()) do shown[vim.api.nvim_win_get_buf(win)] = true end
    local closed, unsaved, onscreen = 0, {}, {}
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if b ~= cur and vim.bo[b].buflisted and vim.bo[b].buftype == "" then
        local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(b), ":t")
        if name == "" then name = "[No Name]" end
        if vim.bo[b].modified then
          unsaved[#unsaved + 1] = name
        elseif shown[b] then
          onscreen[#onscreen + 1] = name
        elseif pcall(vim.cmd.bdelete, b) then
          closed = closed + 1
        end
      end
    end
    local kept = {}
    if #unsaved > 0 then kept[#kept + 1] = "unsaved: " .. table.concat(unsaved, ", ") end
    if #onscreen > 0 then kept[#kept + 1] = "on screen: " .. table.concat(onscreen, ", ") end
    if closed == 0 and #kept == 0 then return notify("No other buffers to close.") end
    local msg = ("Closed %d buffer%s"):format(closed, closed == 1 and "" or "s")
    if #kept > 0 then
      msg = msg .. ("; kept %d (%s)"):format(#unsaved + #onscreen, table.concat(kept, "; "))
    end
    notify(msg .. ".")
  end)

  -- <leader>xq / <leader>xl: open or close the quickfix list (search results,
  -- compiler errors) or this window's location list (m/ fills one).
  Keys.bind("list.quickfix", function()
    if vim.fn.getqflist({ winid = 0 }).winid ~= 0 then return vim.cmd.cclose() end
    if #vim.fn.getqflist() == 0 then return notify("The quickfix list is empty.") end
    vim.cmd.copen()
  end)
  Keys.bind("list.location", function()
    if vim.fn.getloclist(0, { winid = 0 }).winid ~= 0 then return vim.cmd.lclose() end
    if #vim.fn.getloclist(0) == 0 then return notify("This window has no location list.") end
    vim.cmd.lopen()
  end)

  -- <leader>cw: remove trailing whitespace, in the whole buffer or (Visual
  -- mode) the selected lines. One u brings it all back; the cursor and the
  -- last search stay as they were. Never automatic: in someone else's file,
  -- that would bury the real change under whitespace in the diff.
  local function trim_trailing(first, last)
    local n = 0
    for _, line in ipairs(vim.api.nvim_buf_get_lines(0, first - 1, last, false)) do
      if line:find("[ \t]$") then n = n + 1 end
    end
    if n == 0 then return notify("No trailing whitespace.") end
    if not vim.bo.modifiable then return notify("This buffer cannot be changed.", vim.log.levels.WARN) end
    local view = vim.fn.winsaveview()
    vim.cmd(("keepjumps keeppatterns %d,%ds/\\s\\+$//e"):format(first, last))
    vim.fn.winrestview(view)
    notify(("Trailing whitespace removed from %d line%s."):format(n, n == 1 and "" or "s"))
  end
  Keys.bind("code.trim", function() trim_trailing(1, vim.fn.line("$")) end)
  Keys.bind("code.trim_selection", function()
    local a, b = vim.fn.line("v"), vim.fn.line(".")
    vim.cmd("normal! \27")   -- leave Visual mode
    trim_trailing(math.min(a, b), math.max(a, b))
  end)

  -- The config itself, and a quiet search highlight.
  Keys.bind("config.edit", "<cmd>edit $MYVIMRC<CR>")
  Keys.bind("search.clear", "<cmd>nohlsearch<CR>")

  -- Terminal mode: <Esc> returns to Normal mode — except inside the fuzzy
  -- finder, where <Esc> must keep its job of closing the picker.
  -- <C-\><C-n> is the key sequence that leaves Terminal mode.
  Keys.bind("terminal.normal", function()
    return vim.bo.filetype == "fzf" and "<Esc>" or [[<C-\><C-n>]]
  end, { expr = true })

  -- <C-]> is Neovim's own: the language server's definition where one is
  -- attached (its 'tagfunc'), else a ctags tags file. So are the gr… keys:
  -- grn rename, gra code action, grx code lens; grr, gri, grt and gO are
  -- set again in section 10 to show their lists in the fuzzy finder.
  return { map = map }
end
local Keymaps = require("longhand.keymaps")

-- ============================================================================
-- 8. Language registry
-- ============================================================================
package.preload["longhand.languages"] = function()
  -- One row per language. Adding a language means adding a row — nothing else.
  --
  --   ft       filetypes this row answers for
  --   ts       Tree-sitter parsers to install (highlighting, indent, rainbow)
  --   lsp      language-server configs to enable (names from nvim-lspconfig)
  --   tools    executables to provide:
  --              bin    = executable name looked up on PATH
  --              mason  = Mason package that provides it when PATH does not
  --              server = the LSP config this binary powers (enabled once present)
  --              needs  = runtime the installer needs: node | python | go | cargo | php
  --              probe  = optional function proving the binary truly works
  --              apt    = Debian package to offer when Mason has no build for this machine
  --   format   conform.nvim formatters per filetype (first match wins with stop = true)
  --   dap      debug adapter key (see section 11)
  --   indent   { width = n, tabs = bool }  — defaults to 2 spaces
  --   jdk      true when the language server needs a JDK 21+ runtime
  local NODE, PY, GO, CARGO, PHP = "node", "python", "go", "cargo", "php"

  local PRETTIER = { bin = "prettier", mason = "prettier", needs = NODE }

  local LANGS = {
    c = {
      label = "C/C++", ft = { "c", "cpp", "objc", "objcpp", "cuda" }, ts = { "c", "cpp", "cuda" },
      lsp = { "clangd" },
      tools = {
        { bin = "clangd", mason = "clangd", server = "clangd", apt = "clangd" },
        { bin = "clang-format", mason = "clang-format", needs = PY, apt = "clang-format" },
      },
      format = { c = { "clang_format" }, cpp = { "clang_format" }, cuda = { "clang_format" } },
      dap = "codelldb", indent = { width = 2 },
    },
    python = {
      label = "Python", ft = { "python" }, ts = { "python" },
      lsp = { "basedpyright" },
      tools = {
        { bin = "basedpyright-langserver", mason = "basedpyright", server = "basedpyright", needs = PY },
        { bin = "ruff", mason = "ruff" },
      },
      format = { python = { "ruff_fix", "ruff_format" } },
      dap = "debugpy", indent = { width = 4 },
    },
    rust = {
      label = "Rust", ft = { "rust" }, ts = { "rust" },
      lsp = { "rust_analyzer" },
      tools = {
        -- rustup installs a proxy named rust-analyzer even when the component
        -- is absent, so existence alone proves nothing: ask it for a version.
        { bin = "rust-analyzer", mason = "rust-analyzer", server = "rust_analyzer",
          probe = function() return Proc.run({ "rust-analyzer", "--version" }).code == 0 end },
      },
      format = { rust = { "rustfmt" } },   -- ships with rustup (`rustup component add rustfmt`)
      dap = "codelldb", indent = { width = 4 },
    },
    go = {
      label = "Go", ft = { "go", "gomod", "gowork", "gotmpl" }, ts = { "go", "gomod", "gowork", "gosum" },
      lsp = { "gopls" },
      tools = {
        { bin = "gopls", mason = "gopls", server = "gopls", needs = GO },
        { bin = "goimports", mason = "goimports", needs = GO },
      },
      format = { go = { "goimports", "gofmt", stop = true } },
      dap = "delve", indent = { width = 4, tabs = true },
    },
    java = {
      label = "Java", ft = { "java" }, ts = { "java" },
      lsp = { "jdtls" }, jdk = true,
      tools = { { bin = "jdtls", mason = "jdtls", server = "jdtls", needs = PY } },
      format = {},                         -- jdtls formats through the LSP fallback
      indent = { width = 4 },
    },
    web = {
      label = "JavaScript/TypeScript",
      ft = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
      ts = { "javascript", "typescript", "tsx", "jsdoc" },
      lsp = { "vtsls", "eslint" },
      tools = {
        { bin = "vtsls", mason = "vtsls", server = "vtsls", needs = NODE },
        { bin = "vscode-eslint-language-server", mason = "eslint-lsp", server = "eslint", needs = NODE },
        PRETTIER,
      },
      format = {
        javascript = { "prettier" }, javascriptreact = { "prettier" },
        typescript = { "prettier" }, typescriptreact = { "prettier" },
      },
      indent = { width = 2 },
    },
    html = {
      label = "HTML/JSP", ft = { "html", "jsp" }, ts = { "html" },
      lsp = { "html", "emmet_language_server" },
      tools = {
        { bin = "vscode-html-language-server", mason = "html-lsp", server = "html", needs = NODE },
        { bin = "emmet-language-server", mason = "emmet-language-server", server = "emmet_language_server", needs = NODE },
        PRETTIER,
      },
      format = { html = { "prettier" } },
      indent = { width = 2 },
    },
    css = {
      label = "CSS/SCSS/Less", ft = { "css", "scss", "less" }, ts = { "css", "scss" },
      lsp = { "cssls" },
      tools = {
        { bin = "vscode-css-language-server", mason = "css-lsp", server = "cssls", needs = NODE },
        PRETTIER,
      },
      format = { css = { "prettier" }, scss = { "prettier" }, less = { "prettier" } },
      indent = { width = 2 },
    },
    php = {
      label = "PHP", ft = { "php" }, ts = { "php", "phpdoc" },
      lsp = { "intelephense" },
      tools = {
        { bin = "intelephense", mason = "intelephense", server = "intelephense", needs = NODE },
        { bin = "php-cs-fixer", mason = "php-cs-fixer", needs = PHP },
      },
      format = { php = { "php_cs_fixer" } },
      indent = { width = 4 },
    },
    asm = {
      label = "Assembly", ft = { "asm", "nasm", "vmasm" }, ts = { "asm", "nasm" },
      lsp = { "asm_lsp" },
      tools = { { bin = "asm-lsp", mason = "asm-lsp", server = "asm_lsp", needs = CARGO } },
      format = {},
      indent = { width = 2 },
    },
    lua = {
      label = "Lua", ft = { "lua" }, ts = { "lua", "luadoc" },
      lsp = { "lua_ls" },
      tools = {
        { bin = "lua-language-server", mason = "lua-language-server", server = "lua_ls" },
        { bin = "stylua", mason = "stylua" },
      },
      format = { lua = { "stylua" } },
      indent = { width = 2 },
    },
    shell = {
      label = "Shell", ft = { "sh", "bash", "zsh" }, ts = { "bash" },
      lsp = { "bashls" },
      tools = {
        { bin = "bash-language-server", mason = "bash-language-server", server = "bashls", needs = NODE },
        { bin = "shellcheck", mason = "shellcheck" },   -- bashls lints through it
        { bin = "shfmt", mason = "shfmt" },
      },
      format = { sh = { "shfmt" }, bash = { "shfmt" } },
      indent = { width = 2 },
    },
    json = {
      label = "JSON", ft = { "json", "jsonc", "json5" }, ts = { "json", "json5" },
      lsp = { "jsonls" },
      tools = {
        { bin = "vscode-json-language-server", mason = "json-lsp", server = "jsonls", needs = NODE },
        PRETTIER,
      },
      format = { json = { "prettier" }, jsonc = { "prettier" } },
      indent = { width = 2 },
    },
    yaml = {
      label = "YAML", ft = { "yaml" }, ts = { "yaml" },
      lsp = { "yamlls" },
      tools = {
        { bin = "yaml-language-server", mason = "yaml-language-server", server = "yamlls", needs = NODE },
        PRETTIER,
      },
      format = { yaml = { "prettier" } },
      indent = { width = 2 },
    },
    toml = {
      label = "TOML", ft = { "toml" }, ts = { "toml" },
      lsp = { "taplo" },
      tools = { { bin = "taplo", mason = "taplo", server = "taplo" } },
      format = { toml = { "taplo" } },
      indent = { width = 2 },
    },
    markdown = {
      label = "Markdown", ft = { "markdown" }, ts = { "markdown", "markdown_inline" },
      lsp = { "marksman" },
      tools = {
        { bin = "marksman", mason = "marksman", server = "marksman" },
        PRETTIER,
      },
      format = { markdown = { "prettier" } },
      indent = { width = 2 },
    },
    cmake = {
      label = "CMake", ft = { "cmake" }, ts = { "cmake" },
      lsp = { "neocmake" },
      tools = { { bin = "neocmakelsp", mason = "neocmakelsp", server = "neocmake" } },
      format = {},
      indent = { width = 2 },
    },
    docker = {
      label = "Dockerfile", ft = { "dockerfile" }, ts = { "dockerfile" },
      lsp = { "dockerls" },
      tools = { { bin = "docker-langserver", mason = "dockerfile-language-server", server = "dockerls", needs = NODE } },
      format = {},
      indent = { width = 2 },
    },
    xml = {
      label = "XML", ft = { "xml", "xsd", "xsl", "xslt", "svg" }, ts = { "xml" },
      lsp = { "lemminx" },
      tools = { { bin = "lemminx", mason = "lemminx", server = "lemminx" } },
      format = {},
      indent = { width = 2 },
    },
    sql = {
      label = "SQL", ft = { "sql", "mysql", "plsql" }, ts = { "sql" },
      lsp = {},
      tools = { { bin = "sql-formatter", mason = "sql-formatter", needs = NODE } },
      format = { sql = { "sql_formatter" }, mysql = { "sql_formatter" } },
      indent = { width = 2 },
    },
    -- slang-server knows the code (go to definition across files, completion,
    -- undeclared names) without a file list; Verible, which needs one and
    -- completes nothing, only formats.
    verilog = {
      label = "Verilog/SystemVerilog", ft = { "verilog", "systemverilog" }, ts = { "systemverilog" },
      lsp = { "slang_server" },
      tools = {
        { bin = "slang-server", mason = "slang-server", server = "slang_server" },
        { bin = "verible-verilog-format", mason = "verible" },
      },
      format = { verilog = { "verible" }, systemverilog = { "verible" } },
      indent = { width = 2 },
    },
    vhdl = {
      label = "VHDL", ft = { "vhdl" }, ts = { "vhdl" },
      lsp = { "vhdl_ls" },   -- only in a project with a vhdl_ls.toml (section 10)
      tools = {
        { bin = "vhdl_ls", mason = "rust_hdl", server = "vhdl_ls" },
        { bin = "vsg", mason = "vsg", needs = PY },
      },
      format = { vhdl = { "vsg" } },
      indent = { width = 2 },
    },
    make = {
      label = "Make", ft = { "make" }, ts = { "make" },
      lsp = {}, tools = {}, format = {},
      indent = { width = 8, tabs = true },   -- recipes demand real <Tab> characters
    },
    vim = {
      label = "Vim script", ft = { "vim", "help" }, ts = { "vim", "vimdoc" },
      lsp = {}, tools = {}, format = {},
      indent = { width = 2 },
    },
  }

  -- filetype -> language id
  local FT_LANG = {}
  for id, L in pairs(LANGS) do
    L.id = id
    for _, ft in ipairs(L.ft) do FT_LANG[ft] = id end
  end
  local function lang_of(ft) return LANGS[FT_LANG[ft or ""] or ""] end

  -- TODO, FIXME and the like in comments: every language's injections hand
  -- its comments to the comment parser, so installing it is all it takes. Off,
  -- its highlights are emptied too, in case it was installed while on.
  -- The colours are Longhand's: NeoSolarized leaves these groups to Neovim's
  -- links (to diagnostics), which it draws as a bare undercurl, or not at all.
  -- Each kind gets TODO's look: one of the scheme's colours behind the word,
  -- the text in its foreground or background colour, whichever reads better.
  if SETTINGS.todo then
    for _, L in pairs(LANGS) do table.insert(L.ts, "comment") end
    local function todo_colours()
      local C = Habits.Colour
      local fg, bg = C.of({ "Normal", "fg" }), C.of({ "Normal", "bg" })
      for kind, accent in pairs({
        todo = C.of({ "Todo", "bg" }, { "Todo", "fg" }),
        note = C.of({ "Identifier", "fg" }, { "Title", "fg" }),
        warning = C.of({ "IncSearch", "bg" }, { "WarningMsg", "fg" }),
        error = C.of({ "ErrorMsg", "fg" }, { "Error", "fg" }),
      }) do
        local text, behind = C.label(accent or 0, 4.5, fg, bg)
        vim.api.nvim_set_hl(0, "@comment." .. kind, accent and { fg = text, bg = behind } or { link = "Todo" })
      end
    end
    todo_colours()
    vim.api.nvim_create_autocmd("ColorScheme", { group = Habits.habits, callback = todo_colours })
  else
    vim.treesitter.query.set("comment", "highlights", "")
  end

  -- Indentation per language, applied after ftplugins (hence the schedule) and
  -- only when the project has not spoken through .editorconfig.
  vim.api.nvim_create_autocmd("FileType", {
    group = Habits.habits,
    callback = function(ev)
      vim.schedule(function()
        local buf = ev.buf
        if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then return end
        -- Neovim's built-in .editorconfig support leaves what it applied in
        -- the buffer variable b:editorconfig.
        local ec = vim.b[buf].editorconfig
        if type(ec) == "table" and (ec.indent_style or ec.indent_size or ec.tab_width) then return end
        local L = lang_of(vim.bo[buf].filetype)
        local ind = L and L.indent or { width = 2 }
        vim.bo[buf].expandtab = not ind.tabs
        vim.bo[buf].tabstop = ind.width
        vim.bo[buf].shiftwidth = ind.width
        vim.bo[buf].softtabstop = ind.tabs and 0 or ind.width
      end)
    end,
  })
  return { FT_LANG = FT_LANG, GO = GO, LANGS = LANGS, NODE = NODE, PY = PY, lang_of = lang_of }
end
local Languages = require("longhand.languages")

-- ============================================================================
-- 9. Provisioning — fetch what a language needs, the first time it is needed
-- ============================================================================
package.preload["longhand.provision"] = function()
  local P = {
    busy   = {},   -- label -> true while something is being fetched (shown in the statusline)
    -- language id -> { state = "running" | "ready" | "partial", problems = {…} }
    -- for this session; no entry: not started. "partial" lists, in problems,
    -- what is missing and why (:Longhand doctor shows them).
    lang   = {},
    offered = {},  -- system dependency -> true once offered this session
  }

  local function busy(label, on)
    P.busy[label] = on or nil
    -- busy() may be called from a fast callback: redraw the statusline later.
    vim.schedule(function() pcall(vim.cmd.redrawstatus) end)
  end

  -- Run `work(done)` once per key, however many callers ask at the same time;
  -- every caller's callback receives the same result.
  local inflight = {}
  local function once(key, work, cb)
    if inflight[key] then
      table.insert(inflight[key], cb)
      return
    end
    inflight[key] = { cb }
    work(function(...)
      local waiters = inflight[key]
      inflight[key] = nil
      -- pack_len/unpack_len keep the arguments exactly, nil holes included
      -- (a plain {...} would lose a trailing nil).
      local args = vim.F.pack_len(...)
      for _, f in ipairs(waiters) do
        vim.schedule(function() f(vim.F.unpack_len(args)) end)
      end
    end)
  end

  -- Callbacks from vim.system and friends arrive in a "fast" context where most
  -- of the editor API is off limits; this hops back onto the main loop.
  local function main(fn) return vim.schedule_wrap(fn) end

  -- A tiny parallel join: start every job, call `done(results)` when all finish.
  local function all(jobs, done)
    local n, results = #jobs, {}
    if n == 0 then return done(results) end
    for i, job in ipairs(jobs) do
      job(function(ok, why)
        results[i] = { ok = ok, why = why }
        n = n - 1
        if n == 0 then done(results) end
      end)
    end
  end

  -- ---------------------------------------------------------------------------
  -- 9a. System dependencies — the only things we cannot fetch ourselves
  -- ---------------------------------------------------------------------------
  local function python_cmd() return exe("python3") and "python3" or (exe("python") and "python") or nil end

  local SYSDEPS = {
    cc = {
      what = "a C compiler (Tree-sitter builds its parsers with it)",
      ok = function()
        if IS_WIN and not exe("gcc") then path_add(Platform.winlibs_bin()) end   -- installed just now
        return Platform.have_cc()
      end,
      apt = "build-essential", mac = "xcode-select --install",
      win = Platform.ARCH == "x64" and "winget install -e --id " .. Platform.WINLIBS or nil,
    },
    git = {
      what = "git", ok = function() return exe("git") end,
      apt = "git", mac = "xcode-select --install", win = "winget install -e --id Git.Git",
    },
    curl = { what = "curl", ok = function() return exe("curl") end, apt = "curl" },
    unzip = { what = "unzip (Mason unpacks .zip releases)", ok = function() return IS_WIN or exe("unzip") end, apt = "unzip" },
    venv = {
      what = "python3-venv (Mason installs Python tools into private venvs)",
      ok = function(self)
        if self.cached then return true end
        local py = python_cmd()
        self.cached = py ~= nil and Proc.run({ py, "-c", "import ensurepip, venv" }).code == 0
        return self.cached
      end,
      apt = "python3-venv",
    },
  }

  local function sysdep_command(dep)
    if OS == "linux" then
      if dep.apt and exe("apt-get") then return "sudo apt-get install -y " .. dep.apt end
      return nil
    end
    return OS == "mac" and dep.mac or dep.win
  end

  -- Open a floating terminal running `cmd`; `on_exit(code)` fires when it ends.
  -- A line it returns (and a log level) is for the user: shown once the window
  -- is closed, since while you are in it "-- TERMINAL --" covers the command line.
  -- hint: what Ctrl+C does; the title then shows it with the time so far, and
  -- Ctrl+C reaches the program from Normal mode too.
  local function float_term(cmd, title, on_exit, job_opts, hint)
    -- nvim_create_buf(listed, scratch): not in the buffer list, never saved.
    local buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "wipe"   -- closing the window also frees the buffer
    local w = math.min(110, math.floor(vim.o.columns * 0.85))
    local h = math.min(30, math.floor(vim.o.lines * 0.6))
    -- nvim_open_win(buf, enter, config): relative = "editor" makes a floating
    -- window, placed by row/col; enter = true moves the cursor into it.
    local win = vim.api.nvim_open_win(buf, true, {
      relative = "editor", width = w, height = h,
      row = math.floor((vim.o.lines - h) / 2), col = math.floor((vim.o.columns - w) / 2),
      border = "rounded", title = " " .. title .. " ", title_pos = "center",
    })
    -- When the terminal's buffer goes away (the key Neovim closes an ended
    -- terminal with), the float must go too. Neovim keeps a window open if the
    -- buffer was the last one in the buffer list (the start screen and this
    -- float are both unlisted) and gives it a new empty buffer instead; that
    -- window is closed here and the empty buffer dropped.
    vim.api.nvim_create_autocmd("BufWipeout", { buf = buf, once = true, callback = function()
      vim.schedule(function()
        if not vim.api.nvim_win_is_valid(win) then return end
        local left = vim.api.nvim_win_get_buf(win)
        pcall(vim.api.nvim_win_close, win, true)
        if left ~= buf and vim.api.nvim_buf_is_valid(left) and vim.api.nvim_buf_get_name(left) == ""
          and not vim.bo[left].modified and vim.api.nvim_buf_line_count(left) == 1
          and vim.api.nvim_buf_get_lines(left, 0, 1, false)[1] == "" and #vim.fn.win_findbuf(left) == 0 then
          pcall(vim.api.nvim_buf_delete, left, { force = true })
        end
      end)
    end })
    local job
    local clock = hint and uv.new_timer()
    local began = uv.now()
    local function show_title(state)
      if not vim.api.nvim_win_is_valid(win) then return end
      local secs = math.floor((uv.now() - began) / 1000)
      vim.api.nvim_win_set_config(win, { title_pos = "center",
        title = (" %s · %d:%02d · %s "):format(title, math.floor(secs / 60), secs % 60, state) })
    end
    if clock then
      for _, mode in ipairs({ "n", "t" }) do
        vim.keymap.set(mode, "<C-c>", function()
          hint = "cancelling, please wait"
          vim.fn.chansend(job, "\3")
        end, { buf = buf, nowait = true, desc = "Cancel" })
      end
      clock:start(0, 1000, vim.schedule_wrap(function() if not clock:is_closing() then show_title(hint) end end))
    end
    -- jobstart with term = true runs cmd in a terminal inside the current
    -- buffer (the float), so prompts such as sudo's password work there.
    job = vim.fn.jobstart(cmd, vim.tbl_extend("force", job_opts or {}, {
      term = true,
      on_exit = function(_, code)
        vim.schedule(function()
          if clock then
            clock:close()
            show_title("ended, q closes")
          end
          -- Neovim closes an ended terminal on any key, but only in Terminal
          -- mode; <Esc> or a mouse click leaves it. So once the program has
          -- ended, q or <Esc> in Normal mode closes the window too, and so does
          -- moving to another window. While it runs nothing closes it: i
          -- returns to the program.
          if vim.api.nvim_buf_is_valid(buf) then
            local function close()
              if vim.api.nvim_win_is_valid(win) then pcall(vim.api.nvim_win_close, win, true) end
            end
            for _, key in ipairs({ "q", "<Esc>" }) do
              vim.keymap.set("n", key, close, { buf = buf, nowait = true, desc = "Close this window" })
            end
            if clock then for _, mode in ipairs({ "n", "t" }) do vim.keymap.del(mode, "<C-c>", { buf = buf }) end end
            vim.api.nvim_create_autocmd("WinLeave", { buf = buf, once = true,
              callback = function() vim.schedule(close) end })
          end
          local line, level = on_exit(code)
          if not line then return end
          if vim.api.nvim_get_current_win() ~= win then return notify(line, level) end   -- you are elsewhere
          vim.api.nvim_create_autocmd("WinClosed", { pattern = tostring(win), once = true,
            callback = function() vim.schedule(function() notify(line, level) end) end })
        end)
      end,
    }))
    vim.cmd.startinsert()   -- Terminal mode: keys go to the program
  end

  -- Offer to install a missing system dependency. Nothing runs without consent;
  -- in headless mode we can only print the command.
  local function offer_sysdep(key, cb)
    local dep = SYSDEPS[key]
    if dep:ok() then return cb(true) end
    once("sysdep:" .. key, function(done)
      local cmd = sysdep_command(dep)
      if P.offered[key] or HEADLESS or not cmd then
        if not P.offered[key] then
          notify(("Missing %s.%s"):format(dep.what, cmd and ("\nInstall with:  " .. cmd) or
            "\nInstall it with your system package manager, then run :Longhand install."), vim.log.levels.WARN)
        end
        P.offered[key] = true
        return done(false, "missing " .. dep.what)
      end
      P.offered[key] = true
      -- vim.ui.select(items, opts, on_choice) shows a menu (Neovim's own: a
      -- numbered list); on_choice(item, index) gets nil when it is dismissed.
      vim.ui.select({ "Install now (opens a terminal)", "Show me the command", "Not now" }, {
        prompt = "Longhand needs " .. dep.what .. ":",
      }, function(_, idx)
        if idx == 1 then
          float_term(cmd, "Installing " .. key, function(code)
            if code == 0 and dep:ok() then
              Platform.record("system-packages.tsv", OS, IS_WIN and cmd:match("%S+$") or dep.apt or key, cmd)
              done(true)
              return "Installed " .. dep.what .. "."
            else
              done(false, "installing " .. dep.what .. " failed")
            end
          end)
        else
          if idx == 2 then notify("Run this yourself, then :Longhand install\n  " .. cmd) end
          done(false, "missing " .. dep.what)
        end
      end)
    end, cb)
  end

  -- ---------------------------------------------------------------------------
  -- 9b. Downloads — plain curl + tar, available on all three platforms
  --     (Windows 10+ ships both, and its tar unpacks .zip as well).
  -- ---------------------------------------------------------------------------
  local function download_and_extract(url, dest, opts, cb)
    opts = opts or {}
    local file = joinpath(DIR.dl, opts.name or url:match("[^/?]+$") or "download")
    vim.fn.delete(dest, "rf")
    vim.fn.mkdir(dest, "p")
    -- Asynchronous: Proc.start returns at once and calls back on the main loop
    -- when curl ends; then tar runs the same way.
    Proc.start(Proc.curl("-o", file, url), {}, function(r)
      if r.code ~= 0 then return cb(false, "download failed: " .. url) end
      local args = { "tar", "-xf", file, "-C", dest }
      if opts.strip then table.insert(args, "--strip-components=" .. opts.strip) end
      Proc.start(args, {}, function(t)
        os.remove(file)
        if t.code == 0 then return cb(true) end
        cb(false, "extracting failed: " .. (t.stderr or ""))
      end)
    end)
  end

  -- Resolve the newest release tag of a GitHub repository through the
  -- /releases/latest redirect: no API token, no rate limit.
  local function github_latest(repo, cb)
    Proc.start(Proc.curl("-I", "-o", Proc.NULL_DEV, "-w", "%{url_effective}",
      SETTINGS.github .. "/" .. repo .. "/releases/latest"), { text = true }, function(r)
      cb(r.code == 0 and r.stdout:match("/releases/tag/([^/%s]+)%s*$") or nil)
    end)
  end

  -- ---------------------------------------------------------------------------
  -- 9c. Portable command-line tools (fuzzy finding and grepping)
  -- ---------------------------------------------------------------------------
  local PLATFORM = OS .. "_" .. Platform.ARCH
  local PORTABLE = {
    rg = {
      repo = "BurntSushi/ripgrep", pin = "14.1.1", tag = function(v) return v end,
      asset = function(v)
        local t = ({ linux_x64 = "x86_64-unknown-linux-musl", linux_arm64 = "aarch64-unknown-linux-gnu",
          mac_x64 = "x86_64-apple-darwin", mac_arm64 = "aarch64-apple-darwin", win_x64 = "x86_64-pc-windows-msvc" })[PLATFORM]
        return t and ("ripgrep-%s-%s.%s"):format(v, t, IS_WIN and "zip" or "tar.gz")
      end,
    },
    fd = {
      repo = "sharkdp/fd", pin = "10.2.0", tag = function(v) return "v" .. v end,
      asset = function(v)
        local t = ({ linux_x64 = "x86_64-unknown-linux-musl", linux_arm64 = "aarch64-unknown-linux-musl",
          mac_x64 = "x86_64-apple-darwin", mac_arm64 = "aarch64-apple-darwin", win_x64 = "x86_64-pc-windows-msvc" })[PLATFORM]
        return t and ("fd-v%s-%s.%s"):format(v, t, IS_WIN and "zip" or "tar.gz")
      end,
    },
    fzf = {
      repo = "junegunn/fzf", pin = "0.65.2", tag = function(v) return "v" .. v end,
      asset = function(v)
        local t = ({ linux_x64 = "linux_amd64", linux_arm64 = "linux_arm64", mac_x64 = "darwin_amd64",
          mac_arm64 = "darwin_arm64", win_x64 = "windows_amd64" })[PLATFORM]
        return t and ("fzf-%s-%s.%s"):format(v, t, IS_WIN and "zip" or "tar.gz")
      end,
    },
  }

  local function ensure_portable(name, cb)
    if exe(name) then return cb(true) end
    local spec = PORTABLE[name]
    once("portable:" .. name, function(done)
      busy(name, true)
      local function fetch(version, fallback)
        local asset = spec.asset(version)
        if not asset then busy(name, false); return done(false, name .. ": no build for " .. PLATFORM) end
        local url = ("%s/%s/releases/download/%s/%s"):format(SETTINGS.github, spec.repo, spec.tag(version), asset)
        local tmp = joinpath(DIR.dl, name .. "-unpack")
        download_and_extract(url, tmp, {}, function(ok, why)
          if not ok then
            if fallback then return fetch(fallback) end
            busy(name, false)
            return done(false, why)
          end
          local found = vim.fs.find(name .. Platform.EXE, { path = tmp, type = "file", limit = 1 })[1]
          if found then
            local target = joinpath(DIR.bin, name .. Platform.EXE)
            os.remove(target)
            uv.fs_rename(found, target)
            uv.fs_chmod(target, 493)   -- 0755
          end
          vim.fn.delete(tmp, "rf")
          busy(name, false)
          done(found ~= nil, not found and (name .. ": binary not found in archive") or nil)
        end)
      end
      github_latest(spec.repo, function(tag)
        local latest = tag and tag:gsub("^v", "")
        if latest and latest ~= spec.pin then fetch(latest, spec.pin) else fetch(spec.pin) end
      end)
    end, cb)
  end

  -- ---------------------------------------------------------------------------
  -- 9d. Runtimes that tooling needs but your projects may not
  -- ---------------------------------------------------------------------------
  local function cmd_major_version(cmd, pattern)
    if not exe(cmd[1]) then return nil end
    local r = Proc.run(cmd, { text = true })
    local out = (r.stdout or "") .. (r.stderr or "")
    return tonumber(out:match(pattern) or "")
  end

  -- Node.js — powers most web-flavoured language servers. A system Node of
  -- version 18 or newer is used as is; otherwise a portable LTS build is
  -- unpacked into the sandbox and put on PATH for this Neovim only.
  local NODE_DIR = joinpath(DIR.runtimes, "node")
  local NODE_BIN = IS_WIN and NODE_DIR or joinpath(NODE_DIR, "bin")
  if vim.fn.executable(joinpath(NODE_BIN, "node" .. Platform.EXE)) == 1 then path_add(NODE_BIN, true) end

  local function ensure_node(cb)
    local major = cmd_major_version({ "node", "--version" }, "^v(%d+)")
    if major and major >= 18 and exe("npm") then return cb(true) end
    once("runtime:node", function(done)
      busy("node", true)
      Proc.start(Proc.curl(SETTINGS.node_dist .. "/index.json"), { text = true }, function(r)
        local ok, index = pcall(vim.json.decode, r.stdout or "")
        local version
        if ok and type(index) == "table" then
          for _, rel in ipairs(index) do
            if rel.lts then version = rel.version; break end
          end
        end
        local plat = ({ linux_x64 = "linux-x64", linux_arm64 = "linux-arm64", mac_x64 = "darwin-x64",
          mac_arm64 = "darwin-arm64", win_x64 = "win-x64" })[PLATFORM]
        if not version or not plat then
          busy("node", false)
          return done(false, "cannot reach " .. SETTINGS.node_dist .. " to fetch Node.js")
        end
        local url = ("%s/%s/node-%s-%s.%s"):format(SETTINGS.node_dist, version, version, plat, IS_WIN and "zip" or "tar.gz")
        download_and_extract(url, NODE_DIR, { strip = 1 }, function(okx, why)
          busy("node", false)
          if okx then path_add(NODE_BIN, true) end
          done(okx, why)
        end)
      end)
    end, cb)
  end

  -- JDK 21+ — jdtls refuses anything older. Your projects may still build with
  -- Java 8 or 17: this JDK is handed to jdtls alone (via JAVA_HOME in its
  -- environment) and never appears on your PATH.
  local JDK_DIR = joinpath(DIR.runtimes, "jdk21")
  local function jdk_home_from(dir)
    local home = OS == "mac" and joinpath(dir, "Contents", "Home") or dir
    return vim.fn.executable(joinpath(home, "bin", "java" .. Platform.EXE)) == 1 and home or nil
  end
  local function java_major(java)
    return cmd_major_version({ java, "-version" }, 'version "1%.(%d+)') -- 1.8 style
      or cmd_major_version({ java, "-version" }, 'version "(%d+)')
  end

  -- Find a usable JDK 21+ without downloading anything.
  -- Returns found (boolean) and the JAVA_HOME to hand to jdtls (nil = PATH's java).
  local function jdk21_local()
    local jh = vim.env.JAVA_HOME
    if jh and (java_major(joinpath(jh, "bin", "java" .. Platform.EXE)) or 0) >= 21 then return true, jh end
    local home = jdk_home_from(JDK_DIR)
    if home then return true, home end
    if (java_major("java") or 0) >= 21 then return true, nil end
    return false, nil
  end

  -- cb(ok, err, java_home)
  local function ensure_jdk21(cb)
    local found, home = jdk21_local()
    if found then return cb(true, nil, home) end
    once("runtime:jdk21", function(done)
      busy("jdk21", true)
      local os_name = ({ linux = "linux", mac = "mac", win = "windows" })[OS]
      local url = ("%s/v3/binary/latest/21/ga/%s/%s/jdk/hotspot/normal/eclipse"):format(
        SETTINGS.adoptium_api, os_name, Platform.ARCH == "arm64" and "aarch64" or "x64")
      download_and_extract(url, JDK_DIR, { strip = 1, name = IS_WIN and "jdk21.zip" or "jdk21.tar.gz" }, function(ok, why)
        busy("jdk21", false)
        local h = ok and jdk_home_from(JDK_DIR) or nil
        if h then return done(true, nil, h) end
        done(false, why or "JDK 21 unpacked but no java binary inside")
      end)
    end, cb)
  end

  local function jdtls_env(java_home)
    if not java_home then return {} end
    return { cmd_env = {
      JAVA_HOME = java_home,
      PATH = joinpath(java_home, "bin") .. Platform.PATH_SEP .. (vim.env.PATH or ""),
    } }
  end

  -- Runtimes an installer needs. Toolchains you write code with (Go, Cargo,
  -- PHP, Python) are yours to install; we only check for them.
  local function ensure_runtime(need, cb)
    if not need then return cb(true) end
    if need == Languages.NODE then return ensure_node(cb) end
    if need == Languages.PY then
      if not python_cmd() then return cb(false, "Python 3 is not installed") end
      if OS == "linux" then return offer_sysdep("venv", cb) end
      return cb(true)
    end
    local bin = ({ go = "go", cargo = "cargo", php = "php" })[need]
    if exe(bin) then return cb(true) end
    cb(false, ("the %s toolchain is not installed"):format(bin))
  end

  -- ---------------------------------------------------------------------------
  -- 9e. Mason — language servers, formatters and debug adapters
  -- ---------------------------------------------------------------------------
  local mason_refreshed, mason_offline = false, false
  local function mason_registry(cb)
    local ok, reg = pcall(require, "mason-registry")
    if not ok then return cb(nil) end
    if mason_refreshed then return cb(reg) end
    once("mason:refresh", function(done)
      -- mason-registry is Mason's catalogue of packages; refresh() downloads
      -- the current one (from api.github.com) and calls back.
      reg.refresh(main(function(success)
        mason_refreshed = true
        mason_offline = not success
        done(reg)
      end))
    end, cb)
  end

  local function mason_install(name, cb)
    mason_registry(function(reg)
      if not reg then return cb(false, "mason.nvim is not available") end
      local ok, pkg = pcall(reg.get_package, name)
      if not ok then
        return cb(false, mason_offline
          and ("the Mason registry could not be downloaded (network or proxy?) — needed for " .. name)
          or ("unknown Mason package " .. name))
      end
      -- Language tools are not part of a generation: whatever is installed
      -- stays, and a missing one is installed at Mason's latest version.
      if pkg:is_installed() then return cb(true) end
      once("mason:" .. name, function(done)
        busy(name, true)
        local function finish(success, err)
          busy(name, false)
          done(success, not success and (name .. ": " .. tostring(err)) or nil)
        end
        -- A Mason package is an object: pkg:install(opts, cb) installs it,
        -- pkg:once(event, fn) waits for one that is already being installed.
        if pkg:is_installing() then
          pkg:once("install:success", main(function() finish(true) end))
          pkg:once("install:failed", main(function(e) finish(false, e) end))
        else
          pkg:install({}, main(function(success, result) finish(success, result) end))
        end
      end, cb)
    end)
  end

  local function tool_ok(t)
    if not exe(t.bin) then return false end
    return not t.probe or t.probe()
  end

  local function ensure_tool(t, cb)
    if tool_ok(t) then return cb(true) end
    ensure_runtime(t.needs, function(ok, why)
      if not ok then return cb(false, t.bin .. ": " .. why) end
      mason_install(t.mason, function(installed, err)
        if installed then return cb(true) end
        -- Some Mason packages have no build for this machine (clangd on Linux
        -- arm64, for example): the system package manager is the fallback.
        if t.apt and OS == "linux" then
          SYSDEPS["pkg:" .. t.bin] = SYSDEPS["pkg:" .. t.bin] or
            { what = t.bin, ok = function() return exe(t.bin) end, apt = t.apt }
          return offer_sysdep("pkg:" .. t.bin, function(sys_ok) cb(sys_ok, not sys_ok and err or nil) end)
        end
        cb(false, err)
      end)
    end)
  end

  -- ---------------------------------------------------------------------------
  -- 9f. Tree-sitter parsers
  -- ---------------------------------------------------------------------------
  local function ts_installed()
    local ok, nts = pcall(require, "nvim-treesitter")
    if not ok then return {} end
    local set = {}
    for _, l in ipairs(nts.get_installed("parsers")) do set[l] = true end
    return set
  end

  -- Start Tree-sitter highlighting (and its experimental indent, when the
  -- language has an indent query) for a buffer, if a parser is available.
  local function ts_start(buf)
    if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then return end
    local ft = vim.bo[buf].filetype
    local lang = vim.treesitter.language.get_lang(ft) or ft
    -- vim.treesitter.start(buf, lang): highlight this buffer from the parser's
    -- syntax tree (fails, harmlessly, when the parser is not installed).
    if not pcall(vim.treesitter.start, buf, lang) then return end
    if vim.treesitter.query.get(lang, "indents") and package.loaded["nvim-treesitter"] then
      -- 'indentexpr' is evaluated as Vimscript; v:lua.<expr> calls Lua from there.
      vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
    -- Folds that follow the syntax (zM closes them all, zo opens one, zR all),
    -- open to start with. Set for this buffer in each window showing it
    -- (vim.wo[0][0]), never globally: a diff window folds by itself and is left
    -- alone. The folded line keeps Neovim's "+-- 12 lines: …": with foldtext ""
    -- (the line in its colours) a window later put in diff mode would show its
    -- folds unlike the other side's, as no event tells when diff mode begins.
    if SETTINGS.fold then
      for _, win in ipairs(vim.fn.win_findbuf(buf)) do
        vim.api.nvim_win_call(win, function()
          if vim.wo.diff then return end
          local wo = vim.wo[0][0]
          wo.foldmethod, wo.foldexpr, wo.foldlevel = "expr", "v:lua.vim.treesitter.foldexpr()", 99
        end)
      end
    end
  end

  -- Parsers from `langs` that nvim-treesitter offers but are not installed yet.
  local ts_available
  local function ts_missing(langs)
    local ok, nts = pcall(require, "nvim-treesitter")
    if not ok then return {} end
    if not ts_available then
      ts_available = {}
      for _, l in ipairs(nts.get_available()) do ts_available[l] = true end
    end
    local have, missing = ts_installed(), {}
    for _, l in ipairs(langs or {}) do
      if ts_available[l] and not have[l] then table.insert(missing, l) end
    end
    return missing
  end

  local function ensure_parsers(langs, cb)
    local ok, nts = pcall(require, "nvim-treesitter")
    if not ok then return cb(false, "nvim-treesitter is not available") end
    local missing = ts_missing(langs)
    if #missing == 0 then return cb(true) end
    offer_sysdep("cc", function(cc_ok, why)
      if not cc_ok then return cb(false, "parsers: " .. why) end
      ensure_tool({ bin = "tree-sitter", mason = "tree-sitter-cli" }, function(cli_ok, cli_why)
        if not cli_ok then return cb(false, "parsers: " .. tostring(cli_why)) end
        once("parsers:" .. table.concat(missing, ","), function(done)
          busy("parsers", true)
          local restore_env = Platform.parser_env()
          nts.install(missing):await(main(function(err, success)
            restore_env()
            busy("parsers", false)
            if not err and success ~= false then return done(true) end
            done(false, "parsers: " .. (err and tostring(err) or "download or build failed (details in :messages)"))
          end))
        end, cb)
      end)
    end)
  end

  -- ---------------------------------------------------------------------------
  -- 9g. Bringing a language to life
  -- ---------------------------------------------------------------------------
  local lsp_extra = {}   -- per-server config set at provisioning time (e.g. jdtls JAVA_HOME)

  local function enable_servers(L)
    local enabled_any = false
    for _, server in ipairs(L.lsp) do
      local ready = true
      for _, t in ipairs(L.tools) do
        if t.server == server and not exe(t.bin) then ready = false end
      end
      -- vim.lsp.config(name, cfg) merges settings into a server's definition
      -- (nvim-lspconfig ships the defaults as lsp/<name>.lua); vim.lsp.enable(name)
      -- starts it automatically for every buffer of its filetypes.
      if ready and not vim.lsp.is_enabled(server) then
        if lsp_extra[server] then vim.lsp.config(server, lsp_extra[server]) end
        vim.lsp.enable(server)
        enabled_any = true
      end
    end
    if not enabled_any then return end
    -- vim.lsp.enable() attaches to already-open buffers only once startup is
    -- over; we may be called earlier, so knock on those buffers ourselves.
    local fts = {}
    for _, ft in ipairs(L.ft) do fts[ft] = true end
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) and fts[vim.bo[buf].filetype] then
        -- nvim_exec_autocmds fires an event by hand: here FileType, only for
        -- the autocmds vim.lsp.enable registered (group "nvim.lsp.enable").
        pcall(vim.api.nvim_exec_autocmds, "FileType", { group = "nvim.lsp.enable", buf = buf })
      end
    end
  end

  local function restart_highlighting(L)
    local fts = {}
    for _, ft in ipairs(L.ft) do fts[ft] = true end
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) and fts[vim.bo[buf].filetype] then ts_start(buf) end
    end
  end

  -- Provision one language: parsers, tools, runtimes, then enable its servers.
  -- Safe to call repeatedly; after the first success it is (nearly) free.
  local function ensure_lang(id, opts)
    opts = opts or {}
    local L = Languages.LANGS[id]
    local st = P.lang[id]
    if not L or (st and st.state ~= "running" and not opts.force) then return end
    if not SETTINGS.auto_install and not opts.force then
      enable_servers(L)
      return
    end
    once("lang:" .. id, function(done)
      -- Fast path: everything already present (the common case after day one).
      local missing_tools = {}
      for _, t in ipairs(L.tools) do
        if not tool_ok(t) then table.insert(missing_tools, t) end
      end
      local missing_ts = #ts_missing(L.ts) > 0
      local need_jdk = false
      if L.jdk and not lsp_extra.jdtls then
        local found, home = jdk21_local()
        if found then lsp_extra.jdtls = jdtls_env(home) else need_jdk = true end
      end

      if #missing_tools == 0 and not missing_ts and not need_jdk then
        enable_servers(L)
        P.lang[id] = { state = "ready" }
        return done(true)
      end

      P.lang[id] = { state = "running" }

      notify(("Preparing %s tooling… (first use only)"):format(L.label))
      -- The same on the statusline until the end: other plugins' progress
      -- messages soon replace the line above, but nothing overwrites ours.
      local mark = ("Preparing %s…"):format(L.label)
      busy(mark, true)
      -- Two independent tracks: the language server starts the moment its
      -- tools are in place, without waiting for parsers to download and build.
      local jobs = {}
      for _, t in ipairs(missing_tools) do
        table.insert(jobs, function(cb) ensure_tool(t, cb) end)
      end
      if need_jdk then
        table.insert(jobs, function(cb)
          ensure_jdk21(function(ok, err, home)
            if ok then
              lsp_extra.jdtls = jdtls_env(home)
              return cb(true)
            end
            cb(false, "JDK 21: " .. tostring(err))
          end)
        end)
      end

      local tracks = {
        function(cb)
          all(jobs, function(results) vim.schedule(function() enable_servers(L); cb(true, results) end) end)
        end,
        function(cb)
          if not missing_ts then return cb(true, {}) end
          ensure_parsers(L.ts, function(ok, why)
            vim.schedule(function() restart_highlighting(L); cb(true, { { ok = ok, why = why } }) end)
          end)
        end,
      }

      -- `all` hands each track's second value back as `why`: here, its results.
      all(tracks, function(track_results)
        vim.schedule(function()
          local problems = {}
          for _, tr in ipairs(track_results) do
            for _, r in ipairs(tr.why or {}) do
              if not r.ok and r.why then table.insert(problems, r.why) end
            end
          end
          busy(mark, false)
          P.lang[id] = #problems == 0 and { state = "ready" } or { state = "partial", problems = problems }
          if #problems == 0 then
            notify(("%s is ready."):format(L.label))
          else
            -- One line only: a multi-line notice would trigger the hit-enter prompt.
            notify(("%s is partly ready (%d issue%s) — :Longhand doctor explains."):format(
              L.label, #problems, #problems > 1 and "s" or ""), vim.log.levels.WARN)
          end
          done(#problems == 0)
        end)
      end)
    end, opts.cb or function() end)
  end

  -- Every buffer that gets a filetype gets highlighting at once (when a parser
  -- is already there) and, in the background, whatever else its language needs.
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("longhand_provision", { clear = true }),
    callback = function(ev)   -- ev.buf: the buffer; ev.match: its new filetype
      if vim.bo[ev.buf].buftype ~= "" then return end   -- "" = a normal file buffer
      local id = Languages.FT_LANG[ev.match]
      -- Scheduled so that ftplugin/indent scripts, which run after us, cannot
      -- overwrite the Tree-sitter indentexpr.
      vim.schedule(function()
        ts_start(ev.buf)
        if id then ensure_lang(id) end
      end)
    end,
  })

  -- fzf-lua drives the external program fzf. Normally :Longhand sync has fetched
  -- it, but it can still be missing: a download that failed, or an init.lua
  -- copied into place by hand, whose first start fetches it in the background
  -- (just below). fzf-lua would then stop with a stack trace, so every
  -- fuzzy-finder key goes through with_fzf: with fzf present it simply runs;
  -- otherwise it says why in one line, starts or joins the download, and
  -- reports once when that ends.
  local fzf_waiting = false   -- a "ready / failed" report is already queued
  local function with_fzf(fn)
    if exe("fzf") then return fn() end
    local running = inflight["portable:fzf"] ~= nil   -- see once(): keys of running jobs
    notify(running and "fzf is still downloading; try again in a moment."
      or "fzf is missing; downloading it now …", vim.log.levels.WARN)
    if fzf_waiting then return end
    fzf_waiting = true
    ensure_portable("fzf", function(ok)
      fzf_waiting = false
      if ok then notify("fzf is ready.")
      -- Kept to one line (no "Press ENTER" prompt); the cause is almost always
      -- the network, and the next press of the key simply tries again.
      else notify("fzf could not be downloaded; press the key again to retry.", vim.log.levels.ERROR) end
    end)
  end
  -- A key's right-hand side: run ":FzfLua <sub>" through the guard above.
  local function fzf_cmd(sub)
    return function() with_fzf(function() vim.cmd("FzfLua " .. sub) end) end
  end

  -- Opening a file from the finder. fzf-lua switches to the buffer through an
  -- API call, where Neovim cannot ask the E325 question of an existing swap
  -- file: the prompt shows one line and the file does not open. So a file that
  -- has a swap file is opened with :edit instead, once the finder is gone,
  -- where the full question appears; everything else is fzf-lua's own action.
  local function has_swap(path)
    -- Already open here: no question to ask. Compared by the exact name, as
    -- bufnr() matches parts of names and fzf-lua's preview buffers carry the
    -- file's path in theirs.
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(b) and vim.api.nvim_buf_get_name(b) == path then return false end
    end
    -- Where Neovim would put this file's swap file ('directory'): a name
    -- ending in // holds the full path with / turned into %; "." is the
    -- file's own directory, as .name.swp. (swapfilelist() gets the paths of
    -- a // directory wrong in 0.12, so they are built here.)
    for _, dir in ipairs(vim.split(vim.o.directory, ",", { trimempty = true })) do
      local pattern
      if dir == "." then
        pattern = vim.fs.dirname(path) .. "/." .. vim.fs.basename(path) .. ".sw?"
      elseif dir:sub(-2) == "//" then
        pattern = vim.fn.expand(dir:sub(1, -3)) .. "/" .. path:gsub("/", "%%") .. ".sw?"
      else
        pattern = vim.fn.expand(dir) .. "/" .. vim.fs.basename(path) .. ".sw?"
      end
      for _, sw in ipairs(vim.fn.glob(pattern, true, true)) do
        if not vim.fn.swapinfo(sw).error then return true end
      end
    end
    return false
  end
  local function finder_open(selected, opts)
    local actions = require("fzf-lua.actions")
    if #selected == 1 then
      local entry = require("fzf-lua.path").entry_to_file(selected[1], opts)
      local path = entry.path and not entry.uri and vim.fn.fnamemodify(entry.path, ":p")
      if path and has_swap(path) then
        vim.schedule(function()
          -- The E325 message counts as an error even when the file opens, so
          -- success is judged by the buffer shown afterwards.
          pcall(vim.cmd.edit, vim.fn.fnameescape(path))
          if vim.api.nvim_buf_get_name(0) == path and (entry.line or 0) > 0 then
            pcall(vim.api.nvim_win_set_cursor, 0, { entry.line, math.max(0, (entry.col or 1) - 1) })
          end
        end)
        return
      end
    end
    return actions.file_edit_or_qf(selected, opts)
  end

  -- Core command-line tools are fetched quietly shortly after startup.
  vim.api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
      if not SETTINGS.auto_install or HEADLESS then return end
      vim.defer_fn(function()
        for name in pairs(PORTABLE) do ensure_portable(name, function() end) end
      end, 1500)
    end,
  })

  -- Rebuild every installed parser: they are compiled against one Neovim.
  local function rebuild_parsers(cb)
    local ok, nts = pcall(require, "nvim-treesitter")
    if not ok then return cb(false, "nvim-treesitter is not available") end
    local list = nts.get_installed("parsers")
    if #list == 0 then return cb(true) end
    offer_sysdep("cc", function(cc_ok, why)
      if not cc_ok then return cb(false, why) end
      once("parsers:rebuild", function(done)
        busy("parsers", true)
        local restore_env = Platform.parser_env()
        nts.install(list, { force = true }):await(main(function(err)
          restore_env()
          busy("parsers", false)
          done(not err, err and tostring(err) or nil)
        end))
      end, cb)
    end)
  end

  -- A switch to another Neovim left the parsers to be rebuilt by the new one.
  -- VimEnter fires once start-up is complete (plugins loaded, UI ready);
  -- the work waits a further 800 ms (defer_fn) so the editor appears first.
  -- After a change of release or of Neovim, the Longhand that made it brought
  -- the plugins to the new LOCK with :Longhand sync in the new Neovim; an older
  -- Longhand passed that Neovim its own runtime (see LC.nvim_env) and the sync
  -- failed. This file's code runs here, so it says so (LC.sync_due).
  vim.api.nvim_create_autocmd("VimEnter", {
    once = true,
    callback = function()
      if HEADLESS then return end
      local cand = LC.candidate()
      local changed = cand and cand.scope == "release" or not cand and LC.pending().parsers
      if not (changed or LC.pending().parsers) then return end
      vim.defer_fn(function()
        local moved = LC.sync_due()
        if moved > 0 then   -- the sync also rebuilds the parsers, with the LOCK's nvim-treesitter
          return notify(("%d plugin(s) differ from the LOCK: run :Longhand sync"):format(moved), vim.log.levels.WARN)
        end
        if not LC.pending().parsers then return end
        notify("Rebuilding Tree-sitter parsers for Neovim " .. LC.running_tag() .. " …")
        rebuild_parsers(function(ok, why)
          if ok then LC.clear_pending("parsers"); notify("Parsers rebuilt.")
          else notify("Parser rebuild failed: " .. tostring(why) .. " — :Longhand sync retries.", vim.log.levels.WARN) end
        end)
      end, 800)
    end,
  })
  return { python_cmd = python_cmd, ensure_runtime = ensure_runtime, mason_install = mason_install, with_fzf = with_fzf, P = P, finder_open = finder_open, fzf_cmd = fzf_cmd, inflight = inflight, ensure_lang = ensure_lang, ensure_portable = ensure_portable, PORTABLE = PORTABLE, offer_sysdep = offer_sysdep, once = once, busy = busy, main = main, all = all, float_term = float_term, SYSDEPS = SYSDEPS, sysdep_command = sysdep_command, cmd_major_version = cmd_major_version, jdk_home_from = jdk_home_from, JDK_DIR = JDK_DIR, java_major = java_major, ts_installed = ts_installed, rebuild_parsers = rebuild_parsers }
end
local Provision = require("longhand.provision")

-- ============================================================================
-- 10. LSP — native vim.lsp.config / vim.lsp.enable on nvim-lspconfig's data
-- ============================================================================
package.preload["longhand.lsp"] = function()
  -- nvim-lspconfig contributes only its lsp/*.lua definitions (commands, root
  -- markers, settings). We override the few things that are a matter of taste.

  -- How errors and warnings from language servers are shown (:help vim.diagnostic.config).
  vim.diagnostic.config({
    severity_sort = true,
    virtual_text = { spacing = 2, source = "if_many" },
    float = { border = "rounded", source = "if_many" },
  })

  -- clangd keeps its project index in <root>/.cache/clangd. We redirect that
  -- directory into the sandbox with a symlink (a junction on Windows) and hide
  -- it from git through .git/info/exclude, which is never committed. Every
  -- change is recorded so :Longhand uninstall can put things back exactly.
  local function git_exclude(root, rel_pattern)
    local top = vim.fs.root(root, ".git")
    if not top then return end
    local gitpath = joinpath(top, ".git")
    local st = uv.fs_stat(gitpath)
    if st and st.type == "file" then   -- worktree or submodule: ".git" points elsewhere
      local f = io.open(gitpath)
      local line = f and f:read("*l") or ""
      if f then f:close() end
      local dir = line:match("^gitdir:%s*(.-)%s*$")
      if not dir then return end
      if not dir:match("^/") and not dir:match("^%a:[/\\]") then dir = joinpath(top, dir) end
      gitpath = dir
    end
    local exclude = joinpath(gitpath, "info", "exclude")
    local sub = vim.fs.normalize(root):sub(#vim.fs.normalize(top) + 2)
    local pattern = "/" .. (sub ~= "" and (sub .. "/") or "") .. rel_pattern
    local f = io.open(exclude, "r")
    local content = f and f:read("*a") or ""
    if f then f:close() end
    for line in vim.gsplit(content, "\n", { plain = true }) do
      if line == pattern then return end
    end
    vim.fn.mkdir(vim.fs.dirname(exclude), "p")
    f = io.open(exclude, "a")
    if not f then return end
    f:write((content ~= "" and not content:match("\n$")) and "\n" or "", pattern, "\n")
    f:close()
    Platform.record("git-excludes.tsv", exclude, pattern)
  end

  local function clangd_link_cache(root)
    if not root or root == "" then return end
    root = vim.fs.normalize(root)
    local home = vim.fs.normalize(uv.os_homedir() or "")
    if root == home or root == "/" or root:match("^%a:/?$") then return end
    local link = joinpath(root, ".cache")
    -- fs_lstat looks at the link itself; fs_stat would follow it to its target.
    local st = uv.fs_lstat(link)
    if st then
      if st.type ~= "link" then git_exclude(root, ".cache/clangd/") end
      return   -- a real .cache already exists (or our link does): leave it be
    end
    local target = joinpath(DIR.clangd, vim.fn.sha256(root):sub(1, 16))
    vim.fn.mkdir(target, "p")
    -- dir/junction only matter on Windows, where a junction needs no admin rights.
    if uv.fs_symlink(target, link, { dir = true, junction = true }) then
      Platform.record("clangd-links.tsv", link, target)
      git_exclude(root, ".cache")   -- no trailing slash: to git a symlink is a file
    end
  end

  vim.lsp.config("clangd", {
    cmd = { "clangd", "--background-index", "--clang-tidy",
      "--completion-style=detailed", "--header-insertion=iwyu" },
    -- nvim-lspconfig's list without c.doxygen and cpp.doxygen: Neovim never sets
    -- those filetypes, and :checkhealth vim.lsp warns about them.
    filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
    -- clangd stores the index of system headers under $XDG_CACHE_HOME.
    cmd_env = { XDG_CACHE_HOME = DIR.xdg },
    before_init = function(params, config)
      clangd_link_cache(config.root_dir)
      -- For files no compile_commands.json covers. On Windows clangd looks for
      -- Visual Studio's headers; without it, point it at those of the gcc on PATH.
      if IS_WIN and not Platform.has_msvc() and Platform.mingw_gcc() then
        params.initializationOptions = vim.tbl_extend("keep", params.initializationOptions or {},
          { fallbackFlags = { "--target=" .. Platform.MINGW .. "mingw32" } })
      end
    end,
  })

  vim.lsp.config("basedpyright", {
    settings = { basedpyright = { analysis = { typeCheckingMode = "standard" } } },
  })

  vim.lsp.config("lua_ls", {
    settings = { Lua = {
      runtime = { version = "LuaJIT" },
      diagnostics = { globals = { "vim" } },
      workspace = { checkThirdParty = false },
    } },
  })

  -- vhdl_ls learns the libraries from the project's vhdl_ls.toml; without one,
  -- nvim-lspconfig does not start it (:Longhand doctor says so). Its filetypes
  -- there name "vhd" too, which Neovim never sets.
  vim.lsp.config("vhdl_ls", { filetypes = { "vhdl" } })

  vim.lsp.config("html", { filetypes = { "html", "jsp" } })
  vim.lsp.config("emmet_language_server", {
    filetypes = { "html", "jsp", "css", "scss", "less", "javascriptreact", "typescriptreact" },
  })

  -- clangd before 20 gets things wrong that matter: clangd 18 offers
  -- #include <complex.h> for EXIT_SUCCESS, 19 <cstdlib> in a C file. A clangd
  -- on PATH is used as found (yours takes precedence over Mason's), so this is
  -- only pointed out: once a session when it attaches, and in :Longhand doctor.
  local CLANGD = { min = 20, warned = false }
  function CLANGD.too_old(version_text)
    local major = tonumber((version_text or ""):match("clangd version (%d+)"))
    return major and major < CLANGD.min and major or nil
  end

  -- A language server that cannot find a header, module or package usually
  -- means the project is not set up yet (compile_commands.json, dependencies,
  -- a Python environment), not that the code is wrong. Said once a session per
  -- server. The servers' error codes tell, not the project's files: every build
  -- tool and package manager lays those out its own way.
  local NOT_FOUND = {
    pp_file_not_found = { "clangd", "a header", "clangd may lack compile_commands.json" },
    [2307] = { "TypeScript", "a module", "the dependencies may not be installed" },
    reportMissingImports = { "basedpyright", "a package", "the Python it uses may not have it installed" },
    reportMissingModuleSource = { "basedpyright", "a package", "the Python it uses may not have it installed" },
  }
  if SETTINGS.project_hint then
    local told = {}
    vim.api.nvim_create_autocmd("DiagnosticChanged", {
      group = vim.api.nvim_create_augroup("longhand_hint", { clear = true }),
      callback = function(ev)
        for _, d in ipairs(ev.data.diagnostics or {}) do
          local hit = NOT_FOUND[d.code]
          if hit and not told[hit[1]] then
            told[hit[1]] = true
            notify(("%s cannot find %s. If it is part of your project, %s: see \"When the language server cannot find your code\" in the manual.")
              :format(hit[1], hit[2], hit[3]))
          end
        end
      end,
    })
  end

  -- Keymaps that only make sense with a language server attached.
  local function first_supporting(bufnr, method)
    return #vim.lsp.get_clients({ bufnr = bufnr, method = method }) > 0
  end

  local function picker(name, fallback)
    return function()
      -- fzf-lua's list when it and the fzf program are both here, else Neovim's own.
      local ok, fzf = pcall(require, "fzf-lua")
      if ok and exe("fzf") then fzf[name]({ jump1 = true }) else fallback() end
    end
  end

  -- LspAttach fires each time a language server attaches to a buffer;
  -- ev.data.client_id says which server. Mappings made with buf = buf exist
  -- in that buffer only, so they never shadow anything elsewhere.
  -- The symbol under the cursor, highlighted where else this file uses it: the
  -- server's answer (the same variable, not the same word), places that change
  -- it in another colour than places that read it. After the cursor rests
  -- (CursorHold), cleared as it moves; not in Insert mode. The colours are the
  -- scheme's blue (identifiers) and orange (the current search match), made
  -- backgrounds as the highlighted lines' yellow is (Habits.Colour).
  local symbols = { on = SETTINGS.symbol_highlight }   -- group: its autocmds, when enabled
  if SETTINGS.symbol_highlight then
    symbols.group = vim.api.nvim_create_augroup("longhand_symbols", { clear = true })
    local function symbol_colours()
      local C = Habits.Colour
      local read = C.tint(C.of({ "Identifier", "fg" }, { "Function", "fg" }), 2, 1.6)
      local write = C.tint(C.of({ "IncSearch", "bg" }, { "Statement", "fg" }), 2, 1.6)
      vim.api.nvim_set_hl(0, "LspReferenceText", read and { bg = read } or { link = "Visual" })
      vim.api.nvim_set_hl(0, "LspReferenceRead", { link = "LspReferenceText" })
      vim.api.nvim_set_hl(0, "LspReferenceWrite", write and { bg = write } or { link = "Visual" })
    end
    symbol_colours()
    vim.api.nvim_create_autocmd("ColorScheme", { group = symbols.group, callback = symbol_colours })
    Keys.bind("toggle.symbol_highlight", function()
      symbols.on = not symbols.on
      if not symbols.on then
        for _, b in ipairs(vim.api.nvim_list_bufs()) do vim.lsp.util.buf_clear_references(b) end
      end
      notify("Symbol highlight: " .. (symbols.on and "ON" or "OFF"))
    end)
  end

  -- Inlay hints (parameter names, inferred types) for every buffer whose
  -- server has them; SETTINGS.inlay_hints is only how they start.
  if SETTINGS.inlay_hints then vim.lsp.inlay_hint.enable(true) end
  Keys.bind("toggle.inlay_hints", function()
    local on = not vim.lsp.inlay_hint.is_enabled()
    vim.lsp.inlay_hint.enable(on)
    notify("Inlay hints: " .. (on and "ON" or "OFF"))
  end)

  vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("longhand_lsp", { clear = true }),
    callback = function(ev)
      local buf = ev.buf
      local function bmap(id, rhs) Keys.bind(id, rhs, { buf = buf }) end

      -- Neovim's own gr… keys, shown in the fuzzy finder as kickstart does: a
      -- list with a preview when there are several answers, a jump when one.
      bmap("code.references", picker("lsp_references", vim.lsp.buf.references))
      bmap("code.definitions", picker("lsp_definitions", vim.lsp.buf.definition))
      bmap("code.declaration", picker("lsp_declarations", vim.lsp.buf.declaration))
      -- Where the server cannot answer (clangd has no implementation of a C
      -- function), the definition is the next best place to look.
      bmap("code.implementation", function()
        if first_supporting(buf, "textDocument/implementation") then
          picker("lsp_implementations", vim.lsp.buf.implementation)()
        else
          vim.lsp.buf.definition()
        end
      end)
      bmap("code.type", function()
        if first_supporting(buf, "textDocument/typeDefinition") then
          picker("lsp_typedefs", vim.lsp.buf.type_definition)()
        else
          vim.lsp.buf.definition()
        end
      end)
      bmap("code.document_symbols", picker("lsp_document_symbols", vim.lsp.buf.document_symbol))

      local client = vim.lsp.get_client_by_id(ev.data.client_id)
      if symbols.group and client and client:supports_method("textDocument/documentHighlight")
        and #vim.api.nvim_get_autocmds({ group = symbols.group, buf = buf }) == 0 then
        -- Asked once per resting place: keys that do not move the cursor (a
        -- command, <Esc>) end in another CursorHold, and highlights would pile up.
        vim.api.nvim_create_autocmd("CursorHold", {
          group = symbols.group, buf = buf,
          callback = function()
            local at = table.concat(vim.api.nvim_win_get_cursor(0), ":")
            if not symbols.on or vim.b[buf].lh_symbol_at == at then return end
            vim.b[buf].lh_symbol_at = at
            vim.lsp.buf.document_highlight()
          end,
        })
        vim.api.nvim_create_autocmd({ "CursorMoved", "InsertEnter", "BufLeave" }, {
          group = symbols.group, buf = buf,
          callback = function() vim.b[buf].lh_symbol_at = nil; vim.lsp.buf.clear_references() end,
        })
      end
      if client and client.name == "clangd" then
        local old = not CLANGD.warned and CLANGD.too_old((client.server_info or {}).version)
        if old then
          CLANGD.warned = true
          notify(("clangd %d is older than %d and has known problems (wrong #include fixes, for one): see :Longhand doctor.")
            :format(old, CLANGD.min), vim.log.levels.WARN)
        end
        bmap("code.source_header", function()
          -- client:request(method, params, handler, buf) sends one LSP request;
          -- switchSourceHeader is a clangd extension of the protocol.
          client:request("textDocument/switchSourceHeader", vim.lsp.util.make_text_document_params(buf),
            function(err, result)
              if err or not result then
                notify("clangd: no matching source/header found", vim.log.levels.WARN)
              else
                vim.cmd.edit(vim.uri.to_fname(result))
              end
            end, buf)
        end)
      end
    end,
  })

  -- Code relations, in the code family <leader>c (the letters are cscope's): c
  -- who calls this, d what this calls, p parent classes, s subclasses, i
  -- which files include this one. Not under <C-\>, cscope's own prefix: that
  -- key alone toggles the floating terminal, and would wait for these. Set for
  -- every buffer, not only on LspAttach: where a language server cannot
  -- answer, the key says so, instead of doing nothing.
  local function relation(method, name, fallback, what)
    return function()
      if #vim.lsp.get_clients({ bufnr = 0, method = method }) == 0 then
        -- Two cases, said apart: no server at all, or servers that are there
        -- but cannot answer this (lua_ls has no call hierarchy).
        local names = vim.tbl_map(function(c) return c.name end, vim.lsp.get_clients({ bufnr = 0 }))
        if #names == 0 then
          notify("No language server here can show " .. what .. " (see :Longhand doctor).", vim.log.levels.WARN)
        else
          notify(table.concat(names, ", ") .. " cannot show " .. what .. ".", vim.log.levels.WARN)
        end
        return
      end
      picker(name, fallback)()
    end
  end
  Keys.bind("code.callers", relation("textDocument/prepareCallHierarchy", "lsp_incoming_calls",
    vim.lsp.buf.incoming_calls, "callers"))
  Keys.bind("code.callees", relation("textDocument/prepareCallHierarchy", "lsp_outgoing_calls",
    vim.lsp.buf.outgoing_calls, "callees"))
  Keys.bind("code.parents", relation("textDocument/prepareTypeHierarchy", "lsp_type_super",
    function() vim.lsp.buf.typehierarchy("supertypes") end, "parent classes"))
  Keys.bind("code.children", relation("textDocument/prepareTypeHierarchy", "lsp_type_sub",
    function() vim.lsp.buf.typehierarchy("subtypes") end, "child classes"))
  -- gW, the project's symbols: for every buffer too, saying so where no
  -- language server can answer.
  Keys.bind("code.symbol", relation("workspace/symbol", "lsp_live_workspace_symbols",
    vim.lsp.buf.workspace_symbol, "project symbols"))

  -- <leader>ci: the files with an #include of this one, by searching the working
  -- directory with ripgrep. No language server needed: clangd cannot answer it.
  Keys.bind("code.includers", function()
    local name = vim.fn.expand("%:t")
    if name == "" then return notify("This buffer has no file name.", vim.log.levels.WARN) end
    if not exe("rg") then return notify(Keys.keytext("code.includers") .. " needs ripgrep (rg).", vim.log.levels.WARN) end
    -- #include "util.h", #include <util.h>, #include "lib/util.h" (a Rust regex;
    -- vim.pesc escapes the name with %, which becomes the regex's \).
    local pattern = [[^\s*#\s*include\s*[<"]([^<>"]*/)?]] .. vim.pesc(name):gsub("%%", "\\") .. '[>"]'
    local ok, fzf = pcall(require, "fzf-lua")
    if ok and exe("fzf") then
      fzf.grep({ search = pattern, no_esc = true, prompt = "Includes " .. name .. "> " })
    else
      local hits = vim.fn.systemlist({ "rg", "--vimgrep", "-e", pattern })
      if #hits == 0 then return notify("No file includes " .. name .. ".") end
      vim.fn.setqflist({}, " ", { title = "Files including " .. name, lines = hits, efm = "%f:%l:%c:%m" })
      vim.cmd.copen()
    end
  end)

  -- :LspInfo, a short name for the LSP health report.
  -- A string instead of a function: the command runs that Ex command.
  vim.api.nvim_create_user_command("LspInfo", "checkhealth vim.lsp", { desc = "LSP status" })
  return { CLANGD = CLANGD }
end
local Lsp = require("longhand.lsp")

-- ============================================================================
-- 11. Run & debug
-- ============================================================================
package.preload["longhand.run"] = function()

  -- <C-F5> runs the project around the current file, or the file itself when
  -- there is no recognised build file; <F7> builds it. Both use a floating
  -- terminal; press <Esc> then q to close it after the program ends.
  local function q(s) return vim.fn.shellescape(s) end
  local CD = IS_WIN and "cd /d " or "cd "

  -- only: compile, without running.
  local function compile_and_run(compiler, extra, file, only)
    local dir, name = vim.fs.dirname(file), vim.fs.basename(file)
    local stem = name:gsub("%.[^.]+$", "")
    local out = stem .. (IS_WIN and ".exe" or ".out")
    local cmd = ("%s%s && %s %s %s -o %s"):format(CD, q(dir), compiler, q(name), extra, q(out))
    return only and cmd or cmd .. " && " .. (IS_WIN and q(out) or ("./" .. q(out)))
  end

  local RUN_FILE = {
    c      = function(f, only) return compile_and_run(exe("gcc") and "gcc" or "clang", "-O2 -Wall", f, only) end,
    cpp    = function(f, only) return compile_and_run(exe("g++") and "g++" or "clang++", "-std=c++20 -O2 -Wall", f, only) end,
    python = function(f) return (Provision.python_cmd() or "python3") .. " -u " .. q(f) end,
    rust   = function(f, only) return compile_and_run("rustc", "", f, only) end,
    go     = function(f) return "go run " .. q(f) end,
    java   = function(f) return "java " .. q(f) end,
    javascript = function(f) return "node " .. q(f) end,
    typescript = function(f) return "node " .. q(f) end,   -- Node 23+ strips types natively
    php    = function(f) return "php " .. q(f) end,
    lua    = function(f) return "nvim -l " .. q(f) end,
    sh     = function(f) return "sh " .. q(f) end,
    bash   = function(f) return "bash " .. q(f) end,
  }
  local COMPILED = { c = true, cpp = true, rust = true }   -- what <F7> can build alone

  -- Build systems, most specific first: the file that marks one, and its
  -- commands. run: a command that builds and runs by itself; without one,
  -- <C-F5> builds, then runs the program you pick from those found under
  -- out ({ directory, depth }). Longhand only calls these: what is rebuilt,
  -- and how (Debug or Release), is the project's business.
  local GRADLE = IS_WIN and "gradlew.bat" or "./gradlew"
  local CONFIGURE = "cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON"
  local MAKE = { build = "make", clean = "make clean", out = { { ".", 1 }, { "build", 3 }, { "bin", 3 } } }
  local PROJECT = {
    { "Cargo.toml", build = "cargo build", run = "cargo run", clean = "cargo clean", out = { { "target/debug", 1 } } },
    { "go.mod", build = "go build ./...", run = "go run .", clean = "go clean" },
    { "CMakeLists.txt", build = CONFIGURE .. " && cmake --build build", clean = "cmake --build build --target clean",
      rebuild = CONFIGURE .. " && cmake --build build --clean-first", out = { { "build", 4 } } },
    vim.tbl_extend("force", { "Makefile" }, MAKE),
    vim.tbl_extend("force", { "makefile" }, MAKE),
    vim.tbl_extend("force", { "GNUmakefile" }, MAKE),
    { "package.json", build = "npm run build", run = "npm start" },
    { "pom.xml", build = "mvn -q package", run = "mvn -q package", clean = "mvn -q clean" },
    { "build.gradle", build = GRADLE .. " build", run = GRADLE .. " run", clean = GRADLE .. " clean" },
    { "build.gradle.kts", build = GRADLE .. " build", run = GRADLE .. " run", clean = GRADLE .. " clean" },
  }

  -- The project around the current file: its root and its PROJECT row.
  local function project()
    local file = vim.api.nvim_buf_get_name(0)
    local start = file ~= "" and vim.fs.dirname(file) or uv.cwd()
    local best_root, best
    for _, m in ipairs(PROJECT) do
      local root = vim.fs.root(start, m[1])
      -- Prefer the nearest root; markers earlier in the list win ties.
      if root and (not best_root or #root > #best_root) then best_root, best = root, m end
    end
    return best_root, best
  end

  -- One terminal for builds and runs: a new command replaces the last.
  -- on_exit(code) runs once the command ends.
  local runner
  local function run_in_terminal(cmd, title, on_exit)
    local ok, Terminal = pcall(function() return require("toggleterm.terminal").Terminal end)
    if not ok then
      vim.cmd("botright new")
      return vim.fn.jobstart(cmd, { term = true, on_exit = on_exit and function(_, code) on_exit(code) end })
    end
    if runner then pcall(function() runner:shutdown() end) end
    runner = Terminal:new({
      cmd = cmd, direction = "float", close_on_exit = false, hidden = true, display_name = title,
      -- Once the program ends, `q` in Normal mode closes the window.
      on_open = function(t) Keymaps.map("n", "q", function() t:close() end, { buf = t.bufnr, nowait = true }) end,
      on_exit = on_exit and function(_, _, code) vim.schedule(function() on_exit(code) end) end,
    })
    runner:toggle()
  end

  -- A program the build made, told by its first bytes (ELF, Mach-O, PE), so
  -- scripts are left out, and by its name, so libraries and objects are too.
  local MACHO = { ["\207\250\237\254"] = true, ["\206\250\237\254"] = true, ["\254\237\250\207"] = true,
    ["\254\237\250\206"] = true, ["\202\254\186\190"] = true }
  local function is_program(path)
    local name = vim.fs.basename(path)
    if IS_WIN then
      if not name:lower():match("%.exe$") then return false end
    elseif vim.fn.executable(path) ~= 1 or name:match("%.so$") or name:match("%.so%.") or name:match("%.dylib$")
      or name:match("%.o$") or name:match("%.class$") then
      return false
    end
    local f = io.open(path, "rb")
    if not f then return false end
    local head = f:read(4) or ""
    f:close()
    return head == "\127ELF" or MACHO[head] or (IS_WIN and head:sub(1, 2) == "MZ") or false
  end

  -- Programs under a project's out directories, as paths from its root.
  -- CMakeFiles holds CMake's own test programs; _deps, other projects' ones.
  local SKIP = { CMakeFiles = true, _deps = true, [".git"] = true }
  local function programs(root, out)
    local found = {}
    for _, o in ipairs(out or {}) do
      local dir = vim.fs.normalize(joinpath(root, o[1]))
      if vim.fn.isdirectory(dir) == 1 then
        for name, kind in vim.fs.dir(dir, { depth = o[2], skip = function(d) return not SKIP[vim.fs.basename(d)] end }) do
          if kind == "file" and is_program(joinpath(dir, name)) then
            found[#found + 1] = vim.fs.normalize(joinpath(o[1], name)):gsub("^%./", "")
          end
        end
      end
    end
    table.sort(found)
    return found
  end

  -- The program <C-F5> runs: the one you picked this session, else the only
  -- one found, else you choose. Kept for this session only: a choice
  -- remembered longer could quietly run a program that is out of date.
  local picked = {}   -- project root -> path from the root (or a full path you typed)
  local function full(root, p) return (p:match("^/") or p:match("^%a:[/\\]")) and p or joinpath(root, p) end
  local function pick(root, m, cb, again)
    local known = picked[root]
    if known and not again and uv.fs_stat(full(root, known)) then return cb(known) end
    local function take(p)
      if not p or p == "" then return end
      picked[root] = p
      cb(p)
    end
    local found = programs(root, m.out)
    if #found == 1 and not again then return take(found[1]) end
    if #found == 0 then
      return vim.ui.input({ prompt = "No program found. Program to run: ", default = root .. "/", completion = "file" }, take)
    end
    vim.ui.select(found, { prompt = "Program to run" }, take)
  end

  local function run_program(root, rel)
    local path = vim.fs.normalize(full(root, rel))
    run_in_terminal(CD .. q(root) .. " && " .. q(path), "Run: " .. rel)
  end

  -- Build the project (or compile this file); then(root, m) once it succeeds.
  -- A failed build stays on screen and goes no further.
  local function build(then_, cmd_of)
    local root, m = project()
    if not root then
      local ft = vim.bo.filetype
      local file = vim.api.nvim_buf_get_name(0)
      if file == "" or not COMPILED[ft] then
        return notify(("Nothing to build: %s files run as they are (%s runs this one)."):format(
          ft ~= "" and ft or "these", Keys.keytext("run.start")), vim.log.levels.WARN)
      end
      vim.cmd("silent! write")
      return run_in_terminal(RUN_FILE[ft](file, true), "Build: " .. vim.fs.basename(file))
    end
    local cmd = (cmd_of or function(p) return p.build end)(m)
    vim.cmd("silent! wall")
    run_in_terminal(CD .. q(root) .. " && " .. cmd, "Build: " .. m[1], then_ and function(code)
      if code == 0 then
        -- Close the build, and go on once Neovim has left Terminal mode for it:
        -- a window opened sooner stays in Normal mode, where only q closes it.
        local go = function() vim.schedule(function() then_(root, m) end) end
        local inside = vim.api.nvim_get_mode().mode == "t" and runner and runner.window == vim.api.nvim_get_current_win()
        if runner then pcall(function() runner:shutdown() end) end
        if inside then
          vim.api.nvim_create_autocmd("ModeChanged", { pattern = "t:*", once = true, callback = go })
        else
          go()
        end
      end
    end)
  end

  local function run_file()
    vim.cmd("silent! write")
    local file = vim.api.nvim_buf_get_name(0)
    local cmd = RUN_FILE[vim.bo.filetype]
    if file == "" or not cmd then
      return notify("Don't know how to run filetype '" .. vim.bo.filetype .. "'.", vim.log.levels.WARN)
    end
    run_in_terminal(cmd(file))
  end

  -- Run: a build system that runs by itself does; CMake and Make build, then
  -- the program runs (SETTINGS.build off: they only build, as before).
  local function run_project()
    local root, m = project()
    if not root then return run_file() end
    if m.run or not SETTINGS.build then
      vim.cmd("silent! wall")
      return run_in_terminal(CD .. q(root) .. " && " .. (m.run or m.build))
    end
    build(function() pick(root, m, function(rel) run_program(root, rel) end) end)
  end

  -- :Project clean / rebuild: what the build system calls them.
  local function clean()
    local root, m = project()
    if not root then return notify("Nothing to clean: no build file (CMakeLists.txt, Makefile, Cargo.toml …) here.") end
    if not m.clean then return notify(m[1] .. " has no standard clean command: run yours in a terminal.") end
    run_in_terminal(CD .. q(root) .. " && " .. m.clean, "Clean: " .. m[1])
  end
  local function rebuild()
    local root, m = project()
    if not root then return build() end
    if not (m.rebuild or m.clean) then return notify(m[1] .. " has no standard clean command: run yours in a terminal.") end
    build(nil, function(p) return p.rebuild or p.clean .. " && " .. p.build end)
  end
  -- :Project target: choose again which program <C-F5> runs.
  local function target()
    local root, m = project()
    if not (root and m.out) then
      return notify("Nothing to pick: " .. (root and m[1] .. " runs the program itself." or "no CMake, Make or Cargo project here."))
    end
    pick(root, m, function(rel) notify("Program: " .. rel) end, true)
  end

  -- One run key: the project when there is one, else this file (run_project
  -- falls back to run_file by itself).
  Keys.bind("run.start", run_project)
  if SETTINGS.build then Keys.bind("run.build", function() build() end) end

  -- Debug adapters, fetched on the first <F5> in a language that has one.
  -- adapter: its name in dap.adapters. OWN: Longhand's C, C++ and Rust launch,
  -- which <F5> fills in itself for a CMake, Make or Cargo project.
  local OWN = {}
  local DAP = {
    codelldb = {
      mason = "codelldb", adapter = "codelldb",
      setup = function(dap)
        dap.adapters.codelldb = {
          type = "server", port = "${port}",
          executable = { command = vim.fn.exepath("codelldb"), args = { "--port", "${port}" }, detached = not IS_WIN },
        }
        OWN[1] = {
          name = "Launch executable", type = "codelldb", request = "launch",
          program = function() return vim.fn.input("Executable: ", vim.fn.getcwd() .. "/", "file") end,
          cwd = "${workspaceFolder}", stopOnEntry = false,
        }
        for _, ft in ipairs({ "c", "cpp", "rust" }) do
          dap.configurations[ft] = dap.configurations[ft] or OWN
        end
      end,
    },
    debugpy = {
      mason = "debugpy", adapter = "python", needs = Languages.PY,
      setup = function(dap)
        dap.adapters.python = { type = "executable", command = vim.fn.exepath("debugpy-adapter") }
        dap.configurations.python = dap.configurations.python or { {
          type = "python", request = "launch", name = "Launch file", program = "${file}",
          console = "integratedTerminal",
          pythonPath = function()
            local venv = vim.env.VIRTUAL_ENV or vim.fs.root(0, ".venv") and joinpath(vim.fs.root(0, ".venv"), ".venv")
            local py = venv and joinpath(venv, IS_WIN and "Scripts" or "bin", IS_WIN and "python.exe" or "python")
            return (py and exe(py)) and py or Provision.python_cmd()
          end,
        } }
      end,
    },
    delve = {
      mason = "delve", adapter = "delve", needs = Languages.GO,
      setup = function(dap)
        dap.adapters.delve = {
          type = "server", port = "${port}",
          executable = { command = vim.fn.exepath("dlv"), args = { "dap", "-l", "127.0.0.1:${port}" } },
        }
        dap.configurations.go = dap.configurations.go or {
          { type = "delve", name = "Debug package", request = "launch", program = "${fileDirname}" },
          { type = "delve", name = "Debug test", request = "launch", mode = "test", program = "${fileDirname}" },
        }
      end,
    },
  }
  local dap_ready = {}
  -- home: window -> the buffer it showed when <F5> started a session;
  -- ended: the session ids dap_end has handled (terminated and exited both come).
  local dap_state = { home = {}, ended = {} }

  -- The languages that have a debugger here, for the message below.
  local function debuggable()
    local labels = {}
    for _, L in pairs(Languages.LANGS) do if L.dap then labels[#labels + 1] = L.label end end
    table.sort(labels)
    local last = table.remove(labels)
    return #labels > 0 and table.concat(labels, ", ") .. " or " .. last or last
  end

  local function dap_continue()
    local dap = require("dap")
    local ft = vim.bo.filetype
    local L = Languages.lang_of(ft)
    local id = L and L.dap
    if not dap.session() then
      -- Nothing to start here: say so, rather than nvim-dap's "No configuration
      -- found for ``" (unless you gave this filetype configurations of your own).
      if not id and #(dap.configurations[ft] or {}) == 0 then
        return notify("Nothing to debug here: open a " .. debuggable() .. " file, then press "
          .. Keys.keytext("debug.continue") .. ".", vim.log.levels.WARN)
      end
      dap_state.home = {}
      for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do dap_state.home[win] = vim.api.nvim_win_get_buf(win) end
    end
    -- No session yet, in a CMake, Make or Cargo project, with Longhand's launch:
    -- build first, then debug the program you pick (the same one <C-F5> runs).
    local function start()
      local root, m = project()
      if dap.session() or not (SETTINGS.build and root and m.out and dap.configurations[ft] == OWN) then
        return dap.continue()
      end
      build(function()
        pick(root, m, function(rel)
          dap.run(vim.tbl_extend("force", OWN[1], { name = "Debug " .. rel, program = full(root, rel), cwd = root }))
        end)
      end)
    end
    if dap.session() or not id or dap_ready[id] then return start() end
    local spec = DAP[id]
    -- An adapter you set up yourself stays: add only the configurations.
    local yours = dap.adapters[spec.adapter]
    if yours then
      spec.setup(dap)
      dap.adapters[spec.adapter], dap_ready[id] = yours, true
      return start()
    end
    notify("Fetching the " .. id .. " debug adapter… (first use only)")
    Provision.ensure_runtime(spec.needs, function(ok, why)
      if not ok then return notify("Debugging needs more: " .. why, vim.log.levels.WARN) end
      Provision.mason_install(spec.mason, function(installed, err)
        vim.schedule(function()
          if not installed then return notify("Debug adapter: " .. tostring(err), vim.log.levels.ERROR) end
          spec.setup(dap)
          dap_ready[id] = true
          start()
        end)
      end)
    end)
  end

  -- When a session ends: frames without source (codelldb shows the C library's
  -- disassembly once main returns, in buffers named dap-src://…) give their
  -- windows back to the file each showed when <F5> was pressed, and go. Then
  -- breakpoints the debugger could not set are counted: almost always a program
  -- built without debug info, which otherwise just runs to its end unstopped.
  local function dap_end(session)
    if dap_state.ended[session.id] then return end
    dap_state.ended[session.id] = true
    local function is_src(buf) return vim.api.nvim_buf_get_name(buf):find("^dap%-src://") ~= nil end
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if is_src(vim.api.nvim_win_get_buf(win)) then
        local home = dap_state.home[win]
        if not (home and vim.api.nvim_buf_is_valid(home)) then
          home = vim.api.nvim_win_call(win, function() return vim.fn.bufnr("#") end)
        end
        if home > 0 and vim.api.nvim_buf_is_valid(home) and not is_src(home) then vim.api.nvim_win_set_buf(win, home) end
      end
    end
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      -- Only those no window shows any more: deleting a shown buffer closes its window.
      if is_src(buf) and #vim.fn.win_findbuf(buf) == 0 then vim.api.nvim_buf_delete(buf, { force = true }) end
    end
    local rejected = 0
    for _, bps in pairs(require("dap.breakpoints").get()) do
      for _, bp in ipairs(bps) do
        if bp.state and bp.state.verified == false then rejected = rejected + 1 end
      end
    end
    if rejected > 0 then
      notify(("%d breakpoint%s not set: the program may have no debug info (CMake: -DCMAKE_BUILD_TYPE=Debug)."):format(
        rejected, rejected == 1 and " was" or "s were"), vim.log.levels.WARN)
    end
  end
  return { dap_continue = dap_continue, dap_end = dap_end, build = build, clean = clean, rebuild = rebuild,
    target = target, project = project, pick = pick }
end
local Run = require("longhand.run")

-- ----------------------------------------------------------------------------
-- 11a. Sending code to an AI agent
-- ----------------------------------------------------------------------------
package.preload["longhand.agent"] = function()
  -- An agent (Claude Code, Codex, …) runs in a terminal of its own. <leader>as
  -- pastes a reference to the code you are looking at into its prompt, and
  -- nothing more: no Enter, so you finish the request in your own words.
  -- Inside tmux the agent lives in another pane; outside tmux, in a terminal
  -- window here (<leader>aa).
  local choose_agent   -- the agent menu; also :Longhand agent
  if SETTINGS.agent then
    -- What to send, taken when the key is pressed: the file and lines, and with
    -- agent_send = "code" the lines themselves, for an agent that should not
    -- have to open the file. Without a selection: the file alone.
    local function agent_request(l1, l2)
      local name = vim.api.nvim_buf_get_name(0)
      local req = { file = (vim.bo.buftype == "" and name ~= "") and name or nil, ft = vim.bo.filetype,
                    modified = vim.bo.modified }
      if not l1 then
        if not req.file then return nil, "This buffer has no file to point the agent at." end
        return req
      end
      if l1 > l2 then l1, l2 = l2, l1 end
      req.l1, req.l2 = l1, l2
      if SETTINGS.agent_send == "code" then
        req.lines = vim.api.nvim_buf_get_lines(0, l1 - 1, l2, false)
      elseif not req.file then
        return nil, "This buffer has no file; set agent_send = \"code\" to send the code itself."
      end
      return req
    end

    -- Where a git working tree starts, and the repository behind it
    -- (shared by all worktrees of one repository); nil outside git.
    local function git_tree(dir)
      local r = Proc.run({ "git", "-C", dir, "rev-parse", "--path-format=absolute",
        "--git-common-dir", "--show-toplevel" }, { text = true })
      local common, top = (r.stdout or ""):match("^(.-)\n(.-)\n")
      if r.code == 0 and common then return common, top end
    end

    -- The text itself, once the agent's directory is known: a path relative to
    -- it ("src/main.c:L3-L9 "), so it is the path the agent would write; the
    -- full path for a file outside it. Both sides resolved first, so a link in
    -- either path does not hide that one is inside the other. An agent working
    -- in another worktree of the same repository is pointed at its own copy of
    -- the file: the same path from the top of its worktree.
    local function agent_text(req, dir)
      local where
      if req.file then
        local file = uv.fs_realpath(req.file) or vim.fn.fnamemodify(req.file, ":p")
        local base = dir and dir ~= "" and (uv.fs_realpath(dir) or dir) or nil
        where = base and vim.fs.relpath(base, file)
        if base and not where then
          local mine_repo, mine_top = git_tree(vim.fs.dirname(file))
          local its_repo, its_top = git_tree(base)
          if mine_repo and mine_repo == its_repo and mine_top ~= its_top then
            file = vim.fs.joinpath(its_top, vim.fs.relpath(mine_top, file))
            where = vim.fs.relpath(base, file)
          end
        end
        where = where or file
        if req.l1 then where = where .. ":L" .. req.l1 .. (req.l2 > req.l1 and ("-L" .. req.l2) or "") end
      end
      if not req.lines then return where .. " " end
      local fence = "```"
      for _, l in ipairs(req.lines) do
        while l:find(fence, 1, true) do fence = fence .. "`" end   -- code that holds ``` itself
      end
      return (("%s\n%s%s\n%s\n%s\n"):format(where or "", fence, req.ft,
        table.concat(req.lines, "\n"), fence):gsub("^\n", ""))
    end

    -- One message for the result; a note when the buffer has unsaved edits,
    -- since the agent reads the file as it is on disk.
    local function report(msg, req)
      local chunks = { { msg } }
      if req and req.modified and req.file then
        chunks[2] = { " (unsaved edits: the agent reads the file on disk)", "WarningMsg" }
      end
      vim.api.nvim_echo(chunks, false, {})
    end

    -- tmux --------------------------------------------------------------------
    -- The chosen pane is kept as an option of our own pane (@longhand_target),
    -- so it lasts as long as this pane and needs no file.
    local function tmux(args, stdin)
      local r = Proc.run(vim.list_extend({ "tmux" }, args), { text = true, stdin = stdin, timeout = 3000 })
      return r.code == 0, vim.trim(r.stdout or ""), vim.trim(r.stderr or "")
    end
    local SELF = vim.env.TMUX_PANE
    local function target()
      local ok, id = tmux({ "show", "-pqv", "-t", SELF, "@longhand_target" })
      if not ok or id == "" or id == SELF then return nil end
      -- Closed since? (tmux answers for a missing pane too, with another one.)
      local _, still = tmux({ "display", "-p", "-t", id, "#{pane_id}" })
      if still ~= id then return nil end
      return id
    end

    -- Paste into pane id, the path written relative to that pane's directory.
    -- -p: as a bracketed paste, so the agent sees one paste, not typing.
    local function paste_tmux(req, id)
      local _, info = tmux({ "display", "-p", "-t", id,
        "#{pane_current_path}\t#{window_index}.#{pane_index} #{pane_current_command}" })
      local dir, name = info:match("^(.-)\t(.*)$")
      if not tmux({ "load-buffer", "-b", "longhand", "-" }, agent_text(req, dir))
        or not tmux({ "paste-buffer", "-p", "-d", "-b", "longhand", "-t", id }) then
        return notify("Could not paste into tmux pane " .. id .. ".", vim.log.levels.ERROR)
      end
      report("Sent to " .. (name or id), req)
    end

    -- tmux's own pane picker, the one prefix-q shows: big numbers on every pane
    -- of this window; a digit or a mouse click on a pane chooses it, Esc gives
    -- up. The command tmux runs for the chosen pane (%1 is its ID; %% would be
    -- replaced only once) only notes the choice on this pane. Without -b the
    -- tmux command returns when the numbers go away, chosen or not; Neovim then
    -- reads the note and does the rest itself, so it always knows the outcome.
    local picking = false
    local function pick_and_paste(req)
      if picking then return end
      picking = true
      tmux({ "set", "-pu", "-t", SELF, "@longhand_picked" })
      vim.api.nvim_echo({ { "Choose the agent's pane: press its number (Esc cancels)." } }, false, {})
      Proc.start({ "tmux", "display-panes", "-d", "0", "set -p @longhand_picked '%1'" }, {}, function()
        vim.schedule(function()
          picking = false
          local _, id = tmux({ "show", "-pqv", "-t", SELF, "@longhand_picked" })
          tmux({ "set", "-pu", "-t", SELF, "@longhand_picked" })
          if id == "" then return report("Cancelled; nothing sent.") end
          if id == SELF then return report("Not sent: that is this pane.") end
          tmux({ "set", "-p", "-t", SELF, "@longhand_target", id })
          paste_tmux(req, id)
        end)
      end)
    end

    local function send_tmux(req)
      local id = target()
      if id then paste_tmux(req, id) else pick_and_paste(req) end
    end

    -- Every pane but this one, from all windows: for an agent in a window not
    -- on screen, or to change the pane chosen before.
    local function choose_tmux()
      local ok, out = tmux({ "list-panes", "-a", "-F",
        "#{pane_id}\t#{session_name}:#{window_index}.#{pane_index}\t#{pane_current_command}\t#{pane_current_path}" })
      if not ok then return notify("tmux did not list its panes.", vim.log.levels.ERROR) end
      local panes = {}
      for line in out:gmatch("[^\n]+") do
        local p = vim.split(line, "\t", { plain = true })
        if p[1] ~= SELF then panes[#panes + 1] = p end
      end
      if #panes == 0 then return notify("No other tmux pane: open one and start the agent there.", vim.log.levels.WARN) end
      local cur = target()
      vim.ui.select(panes, {
        prompt = "Send to which pane?",
        format_item = function(p)
          return ("%s  %-10s %s%s"):format(p[2], p[3], vim.fn.fnamemodify(p[4], ":~"), p[1] == cur and "   (current)" or "")
        end,
      }, function(p)
        vim.cmd.redraw()   -- clear the list, or the next message waits for Enter
        if not p then return end
        tmux({ "set", "-p", "-t", SELF, "@longhand_target", p[1] })
        report(Keys.keytext("agent.send") .. " now sends to " .. p[2] .. " " .. p[3])
      end)
    end

    -- Outside tmux: the agent in a terminal window on the right ---------------
    -- Which agent: SETTINGS.agent_cmd when it is set; otherwise the one chosen
    -- from the menu below, kept by name in the global LONGHAND_AGENT. Neovim
    -- saves global variables with all-capital names in its ShaDa file (the "!"
    -- in the default 'shada'), so the choice lasts across sessions without a
    -- file of our own.
    --
    -- The menu: a few widely used terminal agents, then SETTINGS.agents (an
    -- entry with the same name replaces the built-in one). Each is a name, the
    -- command (split at spaces) and where its installation is described.
    -- DeepSeek Harness's own command, dsh, starts a profile; its terminal
    -- interface is a plugin the user installs into the "tui" profile (dsh plugin
    -- --profile tui add <plugin>). Should that change, an entry
    -- { "DeepSeek Harness (dsh)", "<new command>" } in SETTINGS.agents replaces
    -- this one.
    local AGENTS = {
      { "DeepSeek Harness (dsh)", "dsh --profile tui", "https://github.com/deepseek-ai/deepseek-harness" },
      { "Codex",                  "codex",             "https://github.com/openai/codex" },
      { "Claude Code",            "claude",            "https://github.com/anthropics/claude-code" },
      { "Gemini CLI",             "gemini",            "https://github.com/google-gemini/gemini-cli" },
    }
    local function agent_list()
      local list = vim.deepcopy(AGENTS)
      for _, mine in ipairs(SETTINGS.agents or {}) do
        local at = #list + 1
        for i, a in ipairs(list) do
          if a[1] == mine[1] then at = i end
        end
        list[at] = mine
      end
      return list
    end
    local function argv(cmd) return vim.split(cmd or "", " ", { trimempty = true }) end
    local function installed(cmd) local prog = argv(cmd)[1]; return prog ~= nil and exe(prog) end
    -- The agent to run: { name, command }, or nil when none is chosen yet.
    local function agent_wanted()
      if SETTINGS.agent_cmd and SETTINGS.agent_cmd ~= "" then
        return { argv(SETTINGS.agent_cmd)[1], SETTINGS.agent_cmd }
      end
      for _, a in ipairs(agent_list()) do
        if a[1] == vim.g.LONGHAND_AGENT then return a end
      end
    end

    local agent = { buf = nil, win = nil, dir = nil, name = nil }
    local function agent_alive()
      return agent.buf and vim.api.nvim_buf_is_valid(agent.buf)
        and vim.fn.jobwait({ vim.bo[agent.buf].channel }, 0)[1] == -1
    end
    local function agent_stop()
      if agent.buf and vim.api.nvim_buf_is_valid(agent.buf) then
        pcall(vim.fn.jobstop, vim.bo[agent.buf].channel)
        vim.api.nvim_buf_delete(agent.buf, { force = true })   -- closes its window too
      end
      agent.buf, agent.win = nil, nil
    end
    -- In the agent's terminal every Esc belongs to the agent: agents use it to
    -- interrupt, and Codex reads Esc Esc as "edit the previous message". So
    -- Esc goes through unchanged, and Ctrl+Q leaves Terminal mode instead (as
    -- in sidekick.nvim; none of the listed agents uses Ctrl+Q). Neovim's own
    -- Ctrl+\ Ctrl+N works as well.
    local function agent_keys(buf)
      Keys.bind("agent.esc", "<Esc>", { buf = buf })
      Keys.bind("agent.leave", [[<C-\><C-n>]], { buf = buf })
    end
    -- Show the agent's window, starting the agent first when none is running.
    -- Paths sent to it are relative to the directory it was started in.
    local function agent_show(focus, wanted)
      if agent.win and vim.api.nvim_win_is_valid(agent.win) then
        if focus then vim.api.nvim_set_current_win(agent.win); vim.cmd.startinsert() end
        return
      end
      local from = vim.api.nvim_get_current_win()
      vim.cmd("botright vsplit")
      vim.cmd("vertical resize " .. math.max(60, math.floor(vim.o.columns * 0.4)))
      agent.win = vim.api.nvim_get_current_win()
      if agent_alive() then
        vim.api.nvim_win_set_buf(agent.win, agent.buf)
      else
        agent.buf, agent.dir, agent.name = vim.api.nvim_create_buf(false, true), vim.fn.getcwd(), wanted[1]
        vim.api.nvim_win_set_buf(agent.win, agent.buf)
        vim.fn.jobstart(argv(wanted[2]), { term = true, cwd = agent.dir })
        vim.bo[agent.buf].bufhidden = "hide"
        agent_keys(agent.buf)
      end
      vim.wo[agent.win].number, vim.wo[agent.win].relativenumber = false, false
      if focus then vim.cmd.startinsert() else vim.api.nvim_set_current_win(from) end
    end

    -- The menu. then(a) runs with the agent chosen, once it is installed and
    -- saved. Choosing another agent while one runs here asks before ending it.
    local function agent_choose(then_)
      if SETTINGS.agent_cmd and SETTINGS.agent_cmd ~= "" then
        return notify(("agent_cmd in SETTINGS decides the agent (%s); set it to \"\" to choose from the menu.")
          :format(SETTINGS.agent_cmd), vim.log.levels.INFO)
      end
      vim.ui.select(agent_list(), {
        prompt = "Which agent should " .. Keys.keytext("agent.terminal") .. " run?",
        format_item = function(a)
          local mark = a[1] == vim.g.LONGHAND_AGENT and "   (current)" or ""
          return ("%-24s %-20s%s%s"):format(a[1], a[2], installed(a[2]) and "" or "   not installed", mark)
        end,
      }, function(a)
        vim.cmd.redraw()   -- clear the list, or the next message waits for Enter
        if not a then return end
        if not installed(a[2]) then
          return notify(("%s is not installed (%s not found on PATH)%s"):format(a[1], argv(a[2])[1] or a[2],
            a[3] and ("; how to install it: " .. a[3]) or "."), vim.log.levels.WARN)
        end
        if agent_alive() and agent.name ~= a[1] then
          local ok = vim.fn.confirm(("End %s, which is running here, and use %s?"):format(agent.name, a[1]),
            "&End it\n&Keep it", 2) == 1
          vim.cmd.redraw()   -- clear the question, or the next message waits for Enter
          if not ok then return notify(agent.name .. " keeps running; nothing changed.", vim.log.levels.INFO) end
          agent_stop()
        end
        vim.g.LONGHAND_AGENT = a[1]
        if then_ then then_(a) else
          vim.api.nvim_echo({ { a[1] .. " is the agent now" .. (SELF and (" for " .. Keys.keytext("agent.terminal") .. " outside tmux.") or
            ("; " .. Keys.keytext("agent.terminal") .. " starts it.")) } }, false, {})
        end
      end)
    end
    choose_agent = agent_choose

    local function agent_toggle()
      if agent.win and vim.api.nvim_win_is_valid(agent.win) then
        return vim.api.nvim_win_close(agent.win, false)
      end
      if agent_alive() then return agent_show(true) end
      local wanted = agent_wanted()
      if not wanted then return agent_choose(function(a) agent_show(true, a) end) end
      if not installed(wanted[2]) then
        return notify(("%s is not installed (or not on PATH).%s"):format(argv(wanted[2])[1] or wanted[2],
          wanted[3] and (" How to install it: " .. wanted[3]) or ""), vim.log.levels.ERROR)
      end
      agent_show(true, wanted)
    end
    local function send_builtin(req)
      if not agent_alive() then
        return notify(("No agent running here: %s starts it, then %s sends."):format(Keys.keytext("agent.terminal"), Keys.keytext("agent.send")),
          vim.log.levels.WARN)
      end
      agent_show(false)
      -- Put into the terminal buffer: Neovim passes it to the agent as a paste
      -- (bracketed when the agent asked for it), as tmux's paste-buffer -p does.
      local text = agent_text(req, agent.dir)
      vim.api.nvim_buf_call(agent.buf, function()
        vim.api.nvim_put(vim.split(text, "\n", { plain = true }), "c", false, true)
      end)
      report("Sent to " .. agent.name, req)
    end

    -- Keys --------------------------------------------------------------------
    local function send(l1, l2)
      local req, why = agent_request(l1, l2)
      if not req then return notify(why, vim.log.levels.WARN) end
      if SELF then send_tmux(req) else send_builtin(req) end
    end
    Keys.bind("agent.send", function() send() end)
    Keys.bind("agent.send_selection", function()
      local l1, l2 = vim.fn.line("v"), vim.fn.line(".")
      vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
      send(l1, l2)
    end)
    -- "Where sends go": the pane inside tmux, the agent program outside.
    Keys.bind("agent.choose", function()
      if SELF then choose_tmux() else agent_choose() end
    end)
    Keys.bind("agent.terminal", function()
      if SELF then
        return notify(("Inside tmux the agent runs in a pane of its own; %s sends to it."):format(Keys.keytext("agent.send")),
          vim.log.levels.INFO)
      end
      agent_toggle()
    end)
  end
  return { choose_agent = choose_agent }
end
local Agent = require("longhand.agent")

-- ----------------------------------------------------------------------------
-- 11b. Snippets and doc comments of your own
-- ----------------------------------------------------------------------------
package.preload["longhand.snippets"] = function()
  -- Longhand's file header, filehdr: Doxygen, so doxygen and clangd's hover both
  -- read it. NASM and MASM take ; comments (in GNU as, ; separates statements).
  -- ${LH_AUTHOR} is git's user.name, else $USER; the other variables are
  -- LuaSnip's own (the VS Code ones).
  local BUILTIN_SNIPPETS
  do
    local fields = { "@file      ${TM_FILENAME}", "@brief     ${1:what this file does}",
      "@author    ${2:${LH_AUTHOR}}", "@version   ${3:0.1}",
      "@date      ${CURRENT_YEAR}-${CURRENT_MONTH}-${CURRENT_DATE}", "@copyright ${4:LICENSE}" }
    local function header(open, mid, close)
      local lines = { open }
      for _, l in ipairs(fields) do lines[#lines + 1] = mid .. l end
      vim.list_extend(lines, { close, "", "$0" })
      return lines
    end
    local slash_star, semicolon = header("/**", " * ", " */"), header(";", "; ", ";")
    BUILTIN_SNIPPETS = {
      c = { filehdr = slash_star }, cpp = { filehdr = slash_star }, asm = { filehdr = slash_star },
      nasm = { filehdr = semicolon }, masm = { filehdr = semicolon },
    }
  end
  local file_headers = {}   -- filetype -> its parsed filehdr, for <leader>nf

  -- SETTINGS.snippets on top of the built-in ones: a key may name several
  -- filetypes ("c,cpp"); a key naming one filetype wins over one naming several,
  -- and yours win over Longhand's. A snippet that is not text is reported (at
  -- startup) and left out; the rest still load.
  local by_ft = vim.deepcopy(BUILTIN_SNIPPETS)
  do
    local function fts(key) return select(2, key:gsub(",", "")) + 1 end
    local keys = vim.tbl_keys(SETTINGS.snippets)
    table.sort(keys, function(a, b) return fts(a) > fts(b) end)   -- "c,cpp" first, then "c" over it
    for _, key in ipairs(keys) do
      for ft in key:gmatch("[^,%s]+") do
        by_ft[ft] = by_ft[ft] or {}
        for trig, body in pairs(SETTINGS.snippets[key]) do by_ft[ft][trig] = body end
      end
    end
    for ft, snippets in pairs(by_ft) do
      for trig, body in pairs(snippets) do
        -- A list of lines, or one string.
        local text = type(body) == "string" and body
          or type(body) == "table" and vim.iter(body):all(function(l) return type(l) == "string" end)
          and table.concat(body, "\n")
        snippets[trig] = text or nil
        if not text then
          Platform.settings_problem(("SETTINGS.snippets: %s snippet %q is not a list of lines or a string; left out."):format(ft, trig))
        end
      end
    end
  end

  local function add_snippets(ls)
    ls.env_namespace("LH", { vars = { AUTHOR = function()
      local name = vim.trim(vim.fn.system({ "git", "config", "user.name" }))
      return vim.v.shell_error == 0 and name ~= "" and name or (vim.env.USER or vim.env.USERNAME or "")
    end } })
    for ft, snippets in pairs(by_ft) do
      local list = {}
      for trig, text in pairs(snippets) do
        local ok, snip = pcall(ls.parser.parse_snippet, trig, text)
        if ok then
          list[#list + 1] = snip
          if trig == "filehdr" then file_headers[ft] = { snip = snip, last = text:match("[^\n]*$") } end
        else
          Platform.settings_problem(("SETTINGS.snippets: %s snippet %q could not be read; left out."):format(ft, trig))
        end
      end
      ls.add_snippets(ft, list)
    end
  end

  -- LuaSnip is set up the first time a snippet can be needed (Insert mode,
  -- <leader>nf), not at startup: with the VS Code snippets it costs about 10 ms.
  local ls
  local function ready()
    if ls then return ls end
    ls = require("luasnip")
    if SETTINGS.snippet_tab then
      -- <Tab> jumps while a snippet is active and no menu is open, so a
      -- snippet must end once the cursor leaves it: otherwise <Tab> elsewhere
      -- would pull the cursor back into its fields. Deleted snippets are dropped too.
      ls.setup({ region_check_events = "CursorMoved,CursorMovedI,InsertEnter", delete_check_events = "TextChanged,InsertLeave" })
      -- Leaving Insert (or Select) mode for Normal mode ends it as well, even
      -- with the cursor still inside it. LuaSnip passes through Normal mode
      -- for a moment when it selects a field, within the same keys; so the
      -- check waits until those keys are done and ends the snippet only if
      -- Normal mode is where they left the editor.
      vim.api.nvim_create_autocmd("ModeChanged", {
        pattern = "[is]:n",
        callback = function()
          vim.schedule(function()
            if vim.api.nvim_get_mode().mode == "n" and (ls.jumpable(1) or ls.jumpable(-1)) then
              ls.unlink_current()
            end
          end)
        end,
      })
    end
    require("luasnip.loaders.from_vscode").lazy_load()
    -- LuaSnip loads lazily loaded snippets when a buffer is shown or gets a
    -- filetype; buffers that did so before it was loaded are caught up here.
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) then require("luasnip.loaders").load_lazy_loaded(buf) end
    end
    add_snippets(ls)
    return ls
  end

  -- <leader>nf: the file header at the top of the file, filehdr where the
  -- filetype has one (C, C++, assembly), else neogen's.
  local function file_header()
    ready()
    local h = file_headers[vim.bo.filetype]
    if not h then return require("neogen").generate({ type = "file" }) end
    -- A header that ends on its own $0 line (Longhand's does) leaves the file's
    -- first line there; any other gets an empty line of its own to expand into.
    if not h.last:match("^%$%{?0%}?$") then vim.api.nvim_buf_set_lines(0, 0, 0, false, { "" }) end
    ls.snip_expand(h.snip, { pos = { 0, 0 } })
  end

  -- <leader>p: what you yanked and deleted, newest first, in the finder; Enter
  -- pastes the chosen one after the cursor, as p would (and [y / ]y then work).
  local function yank_history()
    local history = require("yanky.history").all()
    if #history == 0 then return notify("Nothing yanked yet.") end
    local lines = {}
    for i, entry in ipairs(history) do lines[i] = i .. "\t" .. (entry.regcontents:gsub("\n", "↵")) end
    Provision.with_fzf(function()
      require("fzf-lua").fzf_exec(lines, {
        prompt = "Yank history> ",
        fzf_opts = { ["--delimiter"] = "\t", ["--with-nth"] = "2.." },
        actions = { ["default"] = function(selected)
          local entry = selected[1] and history[tonumber(selected[1]:match("^%d+"))]
          if entry then require("yanky.picker").actions.put("p", false)(entry) end
        end },
      })
    end)
  end

  -- SETTINGS.doc_templates as neogen annotations. Each line is { item, text }:
  -- item nil is a fixed line, else a neogen item by its lower-case name
  -- ("parameter", "return", "tparam", …), its text repeated for each one found.
  -- As with neogen's doxygen: no parameters, no parameter lines; nothing at all
  -- to list, the fixed lines alone. Only functions use it: classes and types keep
  -- neogen's default.
  local function neogen_languages()
    local function doc_annotation(ft, lines)
      local items = {}
      for name, value in pairs(require("neogen.types.template").item) do items[name:lower()] = value end
      local func, bare = { type = { "func" } }, { no_results = true, type = { "func" } }
      local out = {}
      for _, l in ipairs(lines) do
        local item = l[1] and items[l[1]]
        if l[1] and not item then
          notify(("SETTINGS.doc_templates: %s: no item %q (left out)"):format(ft, l[1]), vim.log.levels.WARN)
        elseif item then
          out[#out + 1] = { item, l[2], func }
        else
          out[#out + 1] = { nil, l[2], func }
          out[#out + 1] = { nil, l[2], bare }
        end
      end
      -- neogen's default lines for the other kinds of node (class, type, file),
      -- with functions taken out of the kinds each applies to.
      local default = require("neogen.configurations." .. ft).template
      for _, l in ipairs(default[default.annotation_convention] or {}) do
        local opts = vim.deepcopy(l[3] or {})
        opts.type = vim.tbl_filter(function(k) return k ~= "func" end, opts.type or { "class", "type", "file" })
        if #opts.type > 0 then out[#out + 1] = { l[1], l[2], opts } end
      end
      return out
    end
    local languages = {}
    for key, lines in pairs(SETTINGS.doc_templates) do
      for ft in key:gmatch("[^,%s]+") do
        if pcall(require, "neogen.configurations." .. ft) then
          languages[ft] = { template = { annotation_convention = "longhand", longhand = doc_annotation(ft, lines) } }
        else
          notify(("SETTINGS.doc_templates: neogen has no %s"):format(ft), vim.log.levels.WARN)
        end
      end
    end
    return languages
  end
  return { ready = ready, file_header = file_header, yank_history = yank_history, neogen_languages = neogen_languages }
end
local Snippets = require("longhand.snippets")

-- ============================================================================
-- 12. Plugins
-- ============================================================================
package.preload["longhand.plugins"] = function()
  local lazypath = joinpath(DIR.data, "lazy", "lazy.nvim")

  -- lazy.nvim manages every plugin but itself: it is cloned here and held at
  -- the LOCK's commit by hand (it will not move its own checkout while running).
  local function pin_lazy_self()
    local want = (LOCK.plugins["lazy.nvim"] or {}).commit
    if not want then return end
    local head = Proc.run({ "git", "-C", lazypath, "rev-parse", "HEAD" }, { text = true })
    if vim.trim(head.stdout or "") == want then return end
    if Proc.run({ "git", "-C", lazypath, "checkout", "-q", want }).code ~= 0 then
      Proc.run({ "git", "-C", lazypath, "fetch", "-q", "origin" })
      Proc.run({ "git", "-C", lazypath, "checkout", "-q", want })
    end
  end

  if not uv.fs_stat(lazypath) then
    local r = Proc.run({ "git", "clone", "--filter=blob:none",
      SETTINGS.github .. "/folke/lazy.nvim.git", lazypath })
    if r.code ~= 0 then
      vim.api.nvim_echo({ { "Longhand: cloning lazy.nvim failed — is git installed and GitHub reachable?\n"
        .. (r.stderr or ""), "ErrorMsg" } }, true, {})
      return
    end
    pin_lazy_self()
  end
  -- 'runtimepath' (rtp) is the list of directories Neovim loads plugins and
  -- Lua modules from; lazy.nvim must be on it before require("lazy") works.
  vim.opt.rtp:prepend(lazypath)

  -- Statusline component: what is being fetched right now.
  local function provisioning_status()
    local names = vim.tbl_keys(Provision.P.busy)
    if #names == 0 then return "" end
    table.sort(names)
    return "⟳ " .. table.concat(names, " ")
  end

  -- Each entry is a lazy.nvim "spec": a table describing one plugin.
  --   [1] "owner/repo"  the GitHub repository (url = "..." for anywhere else)
  --   lazy = false      load at start-up; most plugins load on first need instead:
  --   event = "..."     ... when that autocmd event fires (VeryLazy: just after start-up)
  --   cmd / ft / keys   ... when the command runs, the filetype opens, the key is pressed
  --                         (keys entries are also mappings: { lhs, rhs, desc = ... })
  --   dependencies      plugins loaded before this one
  --   opts = { ... }    lazy.nvim calls require("<main module>").setup(opts)
  --   config = fn       or call setup yourself, for anything opts cannot say
  --   enabled = bool    false: declared but not installed or loaded
  --   priority          load order among start-up plugins (colour schemes first)
  -- Versions are not written here: the LOCK pins each plugin's commit.
  -- <leader>gl / <leader>gL (diffview) and <leader>gg (vim-flog), below: the
  -- history tab they opened, so that the same key closes it again and another
  -- of them replaces it. Neither command toggles by itself: each opens a new
  -- tab every time. Outside a git repository (judged from the current file's
  -- directory, or Neovim's when there is no file) only a one-line note is
  -- shown; if the plugin still refuses, its own reason, without the trace.
  -- Only a tab that appeared is kept.
  local HISTORY = {
    repo  = { open = "DiffviewFileHistory",   close = "DiffviewClose" },
    file  = { open = "DiffviewFileHistory %", close = "DiffviewClose" },
    graph = { open = "Flog",                  close = "tabclose" },
  }
  -- The history view open: its tab, its kind and the tab it was opened from
  -- (tab nil: none open).
  local history = { tab = nil, kind = nil, origin = nil }
  -- The review <leader>gD opened: its tab and the tab it was opened from.
  local review = { tab = nil, origin = nil }
  -- Run a plugin's command; when it fails, show its own one-line reason (e.g.
  -- git's "fatal: Not a valid object name …") instead of a Lua stack trace.
  local function run_quiet(cmd)
    local ok, err = pcall(vim.cmd, cmd)
    if not ok then
      err = tostring(err)
      notify(err:match("Vim:(.*)$") or err:match("line %d+: (.*)$") or err, vim.log.levels.WARN)
    end
    return ok
  end

  -- The repository a review key works in, found the way diffview finds it:
  -- the current file's, else the current directory's. Returns its top-level
  -- directory; nil and the directory tried first when neither is in one.
  local function repo_root()
    local name = vim.api.nvim_buf_get_name(0)
    local dirs = {}
    if vim.bo.buftype == "" and name ~= "" then dirs[1] = vim.fs.dirname(name) end
    dirs[#dirs + 1] = vim.fn.getcwd()
    for _, dir in ipairs(dirs) do
      local r = Proc.run({ "git", "-C", dir, "rev-parse", "--show-toplevel" }, { text = true })
      if r.code == 0 and vim.trim(r.stdout) ~= "" then return vim.trim(r.stdout) end
    end
    return nil, dirs[1]
  end

  -- Close the view in `tab`, then go back to the tab the key was pressed in,
  -- or, pressed inside the view, to the tab it was opened from: closing a tab
  -- leaves you wherever Neovim chooses, and what opens next must be judged
  -- from the file you were in.
  local function close_view(tab, cmd, from, origin)
    vim.api.nvim_set_current_tabpage(tab)
    run_quiet(cmd)
    local back = from ~= tab and from or origin
    if back and vim.api.nvim_tabpage_is_valid(back) then vim.api.nvim_set_current_tabpage(back) end
  end

  -- One history view at a time, and it belongs to the tab it was opened from.
  -- The same key pressed there, or inside the view, closes it; pressed in any
  -- other tab, it closes the view and opens one for the file there. Another
  -- kind replaces it wherever it is pressed.
  local function history_toggle(kind)
    local from = vim.api.nvim_get_current_tabpage()
    if history.tab and vim.api.nvim_tabpage_is_valid(history.tab) then
      local same = kind == history.kind and (from == history.tab or from == history.origin)
      close_view(history.tab, HISTORY[history.kind].close, from, history.origin)
      history.tab, history.kind, history.origin = nil, nil, nil
      if same then return end
    end
    local root, tried = repo_root()
    if not root then
      return notify("Not in a git repository: " .. vim.fn.fnamemodify(tried, ":~"), vim.log.levels.WARN)
    end
    local before = vim.api.nvim_get_current_tabpage()
    if not run_quiet(HISTORY[kind].open) then return end
    local now = vim.api.nvim_get_current_tabpage()
    if now ~= before then history.tab, history.kind, history.origin = now, kind, before end
  end

  local plugins = {
    -- Look & feel ------------------------------------------------------------
    {
      "Tsuzat/NeoSolarized.nvim", lazy = false, priority = 1000,
      config = function()
        require("NeoSolarized").setup({
          style = "dark", transparent = false, terminal_colors = true, enable_italics = true,
        })
        vim.o.background = "dark"
        vim.cmd.colorscheme("NeoSolarized")
      end,
    },
    { "nvim-tree/nvim-web-devicons", lazy = true },
    {
      "nvim-lualine/lualine.nvim", event = "VeryLazy",
      opts = {
        options = { theme = "solarized_dark", globalstatus = true },
        sections = { lualine_x = { provisioning_status, "encoding", "fileformat", "filetype" } },
      },
    },
    {
      "folke/which-key.nvim", event = "VeryLazy",
      opts = function()
        -- The group names of KEYS.prefixes (section 1a); named in Visual mode
        -- too where that mode has keys under them.
        local spec = {}
        for _, g in ipairs(KEYS.prefixes) do
          if g.which_key ~= false then spec[#spec + 1] = { g[1], group = g[2], mode = g[3] } end
        end
        return { spec = spec }
      end,
    },
    -- The enclosing function, loop or class stays at the top of the window as
    -- you scroll through it: at most three lines, the outermost dropped first.
    {
      "nvim-treesitter/nvim-treesitter-context", enabled = SETTINGS.context, event = { "BufReadPost", "BufNewFile" },
      opts = { max_lines = 3, multiline_threshold = 1, trim_scope = "outer" },
      keys = Keys.lazy_keys({ { "toggle.context", function()
        local tc = require("treesitter-context")
        tc.toggle()
        notify("Context at the top: " .. (tc.enabled() and "ON" or "OFF"))
      end } }),
    },
    -- What you yank and delete is kept (across sessions, in ShaDa): right after a
    -- paste, [y / ]y put the older / newer one in its place; <leader>p picks
    -- one. The yank flash stays Longhand's own (TextYankPost); a paste flashes too.
    {
      "gbprod/yanky.nvim", enabled = SETTINGS.yank_history, event = "VeryLazy",
      opts = { highlight = { on_yank = false, on_put = true, timer = 150 } },
      keys = Keys.lazy_keys({
        { "edit.paste_after", "<Plug>(YankyPutAfter)", remap = true },
        { "edit.paste_before", "<Plug>(YankyPutBefore)", remap = true },
        { "edit.yank_older", "<Plug>(YankyCycleForward)", remap = true },
        { "edit.yank_newer", "<Plug>(YankyCycleBackward)", remap = true },
        { "edit.yank_history", Snippets.yank_history },
      }),
    },
    {
      "lukas-reineke/indent-blankline.nvim", main = "ibl", event = { "BufReadPost", "BufNewFile" },
      opts = {
        indent = { char = "│", tab_char = "│" },
        scope = { enabled = true, show_start = false, show_end = false },
        exclude = { filetypes = { "help", "longhand", "neo-tree", "lazy", "mason", "toggleterm", "fzf" } },
      },
      config = function(_, opts)
        -- Borrow existing colours rather than hard-coding any.
        vim.api.nvim_set_hl(0, "IblIndent", { link = "Comment" })
        vim.api.nvim_set_hl(0, "IblScope", { link = "Function" })
        require("ibl").setup(opts)
      end,
      keys = Keys.lazy_keys({ { "toggle.indent_guides", "<cmd>IBLToggle<CR>" } }),
    },
    {
      "HiPhish/rainbow-delimiters.nvim", event = { "BufReadPost", "BufNewFile" },
      submodules = false,   -- its only submodule is a test harness hosted off GitHub
      config = function()
        local function link()
          for from, to in pairs({
            RainbowDelimiterRed = "Identifier", RainbowDelimiterYellow = "Function",
            RainbowDelimiterBlue = "Type", RainbowDelimiterOrange = "Statement",
            RainbowDelimiterGreen = "Constant", RainbowDelimiterViolet = "PreProc",
            RainbowDelimiterCyan = "Special",
          }) do vim.api.nvim_set_hl(0, from, { link = to }) end
        end
        link()
        vim.api.nvim_create_autocmd("ColorScheme", { callback = link })
      end,
    },

    -- Finding & exploring -----------------------------------------------------
    {
      "ibhagwan/fzf-lua", cmd = "FzfLua",
      opts = function()
        -- Patch debris never belongs in a file list.
        local skip_fd = " --exclude '*.patch' --exclude '*.diff' --exclude '*.rej' --exclude '*.orig'"
        local skip_rg = " -g '!*.patch' -g '!*.diff' -g '!*.rej' -g '!*.orig'"
        return {
          -- Enter on a file: finder_open (section 9), for files with a swap file.
          actions = { files = { true, ["enter"] = Provision.finder_open } },
          files = {
            fd_opts = "--color=never --type f --type l --hidden --follow --exclude .git" .. skip_fd,
            rg_opts = "--color=never --files --hidden --follow -g '!.git'" .. skip_rg,
          },
        }
      end,
      -- fzf_cmd (section 9): runs :FzfLua only once the fzf program is here.
      keys = Keys.lazy_keys({
        { "file.find", Provision.fzf_cmd("files") },
        { "file.recent", Provision.fzf_cmd("oldfiles") },
        { "buffer.list", Provision.fzf_cmd("buffers") },
        { "search.grep", Provision.fzf_cmd("live_grep") },
        -- One key, two modes: the word under the cursor, or in Visual mode the
        -- selected text (mode() still says Visual while the key runs).
        { "search.word", function()
          Provision.with_fzf(function()
            local visual = vim.fn.mode():find("^[vV\22]") ~= nil
            require("fzf-lua")[visual and "grep_visual" or "grep_cword"]()
          end)
        end },
        { "search.in_buffer", Provision.fzf_cmd("blines") },
        { "search.open_files", Provision.fzf_cmd("lines") },
        { "search.diagnostics", Provision.fzf_cmd("diagnostics_workspace") },
        -- The same words as the comment parser marks, bar the ones code
        -- often uses for other things (ERROR, TEST, INFO, FIX…).
        { "search.todo", function()
          Provision.with_fzf(function()
            require("fzf-lua").grep({ regex = [[\b(TODO|FIXME|XXX|HACK|BUG|NOTE|WIP)\b]], prompt = "TODO> " })
          end)
        end },
        { "search.resume", Provision.fzf_cmd("resume") },
        { "config.help", Provision.fzf_cmd("helptags") },
        { "config.keymaps", Provision.fzf_cmd("keymaps") },
        { "config.commands", Provision.fzf_cmd("commands") },
        { "config.pickers", Provision.fzf_cmd("builtin") },
      }),
    },
    {
      "nvim-neo-tree/neo-tree.nvim", branch = "v3.x", cmd = "Neotree",
      dependencies = { "nvim-lua/plenary.nvim", "nvim-tree/nvim-web-devicons", "MunifTanjim/nui.nvim" },
      opts = {
        close_if_last_window = true,
        -- The NERDTreeQuitOnOpen habit: the tree steps aside once a file is chosen.
        event_handlers = { {
          event = "file_opened",
          handler = function() require("neo-tree.command").execute({ action = "close" }) end,
        } },
        filesystem = { follow_current_file = { enabled = true }, use_libuv_file_watcher = true },
        window = { width = 34 },
      },
      keys = Keys.lazy_keys({ { "file.tree", "<cmd>Neotree toggle<CR>" } }),
    },
    {
      "stevearc/oil.nvim", lazy = false,   -- lazy=false so `nvim some/dir` opens Oil
      opts = {},
      keys = Keys.lazy_keys({ { "file.oil", "<cmd>Oil<CR>" } }),
    },
    {
      "hedyhli/outline.nvim", cmd = "Outline", opts = {},
      keys = Keys.lazy_keys({ { "code.outline", "<cmd>Outline<CR>" } }),
    },

    -- Language intelligence ---------------------------------------------------
    { "neovim/nvim-lspconfig", lazy = false },   -- provides lsp/*.lua definitions only
    {
      "mason-org/mason.nvim", lazy = false,
      opts = {
        PATH = "append",   -- a tool you installed yourself always takes precedence
        ui = { border = "rounded" },
        github = { download_url_template = SETTINGS.github .. "/%s/releases/download/%s/%s" },
      },
    },
    { "nvim-treesitter/nvim-treesitter", branch = "main", lazy = false, build = ":TSUpdate" },
    -- Loaded by the first require("luasnip") (Snippets.ready, or blink.cmp's
    -- snippet source), not at startup: its plugin file loads every snippet
    -- loader at the first buffer.
    { "L3MON4D3/LuaSnip", version = "v2.*", lazy = true },
    {
      "saghen/blink.cmp", version = "1.*", lazy = false,   -- loaded early: it registers LSP capabilities
      dependencies = { "rafamadriz/friendly-snippets" },
      config = function()
        vim.api.nvim_create_autocmd("InsertEnter", { once = true, callback = Snippets.ready })
        local blink = require("blink.cmp")
        -- In a snippet's field (snippet_tab): the menu, if open, comes first,
        -- then the fields. nil passes the key on to the next command.
        local kind = vim.lsp.protocol.CompletionItemKind
        local expands = { [kind.Method] = true, [kind.Function] = true, [kind.Constructor] = true, [kind.Snippet] = true }
        local function already_typed(item)   -- accepting it would change nothing
          local text = item.textEdit and item.textEdit.newText or item.insertText or item.label
          return not expands[item.kind] and vim.endswith(vim.api.nvim_get_current_line():sub(1, vim.fn.col(".") - 1), text)
        end
        local function next_in_field()
          if not (blink.snippet_active() and blink.is_menu_visible()) then return end
          if blink.get_selected_item() or not already_typed(blink.get_items()[1]) then return blink.select_next() end
        end
        local function prev_in_field()
          if blink.snippet_active() and blink.is_menu_visible() and blink.get_selected_item() then return blink.select_prev() end
        end
        -- Is the cursor in a comment or a string? Asks Tree-sitter, or Vim's
        -- syntax highlighting for a file without a parser (assembly, say).
        local function in_prose()
          local row, col = unpack(vim.api.nvim_win_get_cursor(0))   -- col: of the character before the cursor, from 1
          local names = {}   -- innermost first
          local parser = vim.treesitter.get_parser(0, nil, { error = false })
          if parser then
            parser:parse()
            local node = vim.treesitter.get_node({ pos = { row - 1, math.max(col - 1, 0) } })
            while node do names[#names + 1], node = node:type(), node:parent() end
          else
            for _, id in ipairs(vim.fn.synstack(row, math.max(col, 1))) do
              table.insert(names, 1, vim.fn.synIDattr(id, "name"):lower())
            end
          end
          for _, name in ipairs(names) do
            if name:find("interpolation") or name:find("substitution") then return false end   -- f"{here}", `${here}`
            if name:find("comment") or name:find("string") then return true end
          end
          return false
        end
        -- In a field, prose opens no menu by itself (file paths still do), so
        -- <Tab> goes on to the next field. Nor does a word that has ended: the
        -- menu for it can come late, when characters arrive together.
        local function menu_opens(ctx, items)
          if not blink.snippet_active() then return true end
          if ctx.trigger.kind == "keyword" and ctx.get_keyword() == "" then return false end
          for _, item in ipairs(items) do
            if item.source_id == "path" then return true end
          end
          return not in_prose()
        end
        -- Vim's own completion (<C-x><C-f>, say) keeps <C-n> / <C-p> while its menu is open.
        local function show_unless_native()
          if vim.fn.pumvisible() == 0 then return blink.show() end   -- nil when blink's menu is open already
        end
        blink.setup({
          snippets = { preset = "luasnip" },
          -- Completion keys: <Tab>/<S-Tab> and the arrows select an item; <CR>
          -- accepts only an item selected that way. Nothing is preselected, so
          -- <CR> with no selection is a plain newline: a word is never inserted
          -- unseen. In a snippet (a function's arguments, say) they move between
          -- its fields when the menu is not open; see next_in_field.
          keymap = Keys.blink_keys({
            ["complete.accept"]    = { "accept", "fallback" },
            ["complete.next"]      = SETTINGS.snippet_tab and { next_in_field, "snippet_forward", "select_next", "fallback" }
                                       or { "select_next", "snippet_forward", "fallback" },
            ["complete.prev"]      = SETTINGS.snippet_tab and { prev_in_field, "snippet_backward", "select_prev", "fallback" }
                                       or { "select_prev", "snippet_backward", "fallback" },
            ["complete.down"]      = { "select_next", "fallback" },
            ["complete.up"]        = { "select_prev", "fallback" },
            ["complete.show"]      = { "show", "show_documentation", "hide_documentation" },
            ["complete.show_next"] = { show_unless_native, "select_next", "fallback" },
            ["complete.show_prev"] = { show_unless_native, "select_prev", "fallback" },
            ["complete.cancel"]    = { "cancel", "fallback" },
            ["complete.doc_up"]    = { "scroll_documentation_up", "fallback" },
            ["complete.doc_down"]  = { "scroll_documentation_down", "fallback" },
            ["complete.signature"] = { "show_signature", "hide_signature", "fallback" },
          }),
          completion = {
            list = { selection = { preselect = false, auto_insert = false } },
            documentation = { auto_show = true, auto_show_delay_ms = 300 },
            menu = { auto_show = not SETTINGS.snippet_tab or menu_opens },
          },
          -- The command line (: / ?) has blink's own settings, which preselect
          -- the first item. With the menu already open (typing on after a
          -- <Tab>), that item is only highlighted, not inserted, and <Tab>
          -- moves past it to the second. Nothing preselected, as above: <Tab>
          -- starts at the first. <Esc> / <C-c> leave the command line, <C-e>
          -- closes the menu and keeps what was typed.
          cmdline = { completion = { list = { selection = { preselect = false } } } },
          signature = { enabled = true },
          sources = { default = { "lsp", "path", "snippets", "buffer" } },
          -- Without git, blink.cmp cannot check its prebuilt matcher's version and
          -- reports an error before falling back to Lua: go to Lua at once.
          fuzzy = { implementation = exe("git") and "prefer_rust_with_warning" or "lua" },
        })
      end,
    },
    {
      "stevearc/conform.nvim", event = "BufWritePre", cmd = "ConformInfo",
      opts = function()
        local by_ft = {}
        for _, L in pairs(Languages.LANGS) do
          for ft, list in pairs(L.format) do
            local entry = { unpack(list) }
            if list.stop then entry.stop_after_first = true end
            by_ft[ft] = entry
          end
        end
        -- The default, unless the switch was already set: conform loads on the
        -- first write, which must not undo an earlier <leader>tf or a setting
        -- from elsewhere.
        if vim.g.format_on_save == nil then vim.g.format_on_save = SETTINGS.format_on_save end

        -- Format on save only in a style the project has adopted. A formatter
        -- with no config rewrites the whole file in its own default style (tabs,
        -- line breaks), so one saved edit in a project that never used it turns
        -- into a diff of every line. On save, a formatter therefore runs only
        -- when its own config file is found from the file's folder upward:
        --   true      always: the language has one style (gofmt, rustfmt)
        --   { … }     names: config file names; probe: name -> check of a
        --             shared file (pyproject.toml, package.json) for the tool's
        --             section; paths: files at a fixed place in a project folder
        --   absent    never on save (shfmt: .editorconfig alone proves nothing)
        -- Language servers format on save only where `lsp` says so (Java with
        -- Eclipse formatter settings). <leader>cf formats by hand without limits.
        local function has_key(json_key)
          return function(path)
            local ok, data = pcall(vim.json.decode, Fs.read_file(path) or "")
            return ok and type(data) == "table" and data[json_key] ~= nil
          end
        end
        local function has_section(section)
          return function(path) return (Fs.read_file(path) or ""):find(section, 1, true) ~= nil end
        end
        local RUFF = { names = { "ruff.toml", ".ruff.toml" }, probe = { ["pyproject.toml"] = has_section("[tool.ruff") } }
        local ON_SAVE = {
          gofmt = true, goimports = true, rustfmt = true,
          stylua = { names = { ".stylua.toml", "stylua.toml" } },
          clang_format = { names = { ".clang-format", "_clang-format" } },
          prettier = {
            names = { ".prettierrc", ".prettierrc.json", ".prettierrc.yml", ".prettierrc.yaml", ".prettierrc.json5",
              ".prettierrc.js", ".prettierrc.cjs", ".prettierrc.mjs", ".prettierrc.ts", ".prettierrc.cts",
              ".prettierrc.mts", ".prettierrc.toml", "prettier.config.js", "prettier.config.cjs",
              "prettier.config.mjs", "prettier.config.ts", "prettier.config.cts", "prettier.config.mts" },
            probe = { ["package.json"] = has_key("prettier") },
          },
          ruff_fix = RUFF, ruff_format = RUFF,
          taplo = { names = { "taplo.toml", ".taplo.toml" } },
          php_cs_fixer = { names = { ".php-cs-fixer.php", ".php-cs-fixer.dist.php" } },
          sql_formatter = { names = { ".sql-formatter.json" } },
          lsp = { java = { paths = { ".settings/org.eclipse.jdt.core.prefs" } } },
        }
        -- Does the folder `dir`, or one above it, hold a file that `rule` accepts?
        local function adopted(rule, dir)
          if rule == true then return true end
          if type(rule) ~= "table" or not dir then return false end
          if rule.paths then
            -- vim.fs.parents(dir) yields the folders above dir, nearest first.
            for _, d in ipairs(vim.list_extend({ dir }, vim.iter(vim.fs.parents(dir)):totable())) do
              for _, rel in ipairs(rule.paths) do
                if Fs.lexists(joinpath(d, rel)) then return true end
              end
            end
          end
          if not (rule.names or rule.probe) then return false end
          -- vim.fs.find with a function tests every file of each folder upward;
          -- limit = 1 stops at the first match.
          return #vim.fs.find(function(name, path)
            if vim.tbl_contains(rule.names or {}, name) then return true end
            local probe = rule.probe and rule.probe[name]
            return probe ~= nil and probe(joinpath(path, name))
          end, { upward = true, path = dir, type = "file", limit = 1 }) > 0
        end

        return {
          formatters_by_ft = by_ft,
          -- vsg ends with 1 when it formatted the file but found rules only you
          -- can satisfy (a process without a label).
          formatters = { vsg = { exit_codes = { 0, 1 } } },
          default_format_opts = { lsp_format = "fallback" },
          -- Called before each write; returning nil skips formatting.
          format_on_save = function(buf)
            if not vim.g.format_on_save then return end
            local file = vim.api.nvim_buf_get_name(buf)
            local dir = file ~= "" and vim.fs.dirname(file) or nil
            local ft = vim.bo[buf].filetype
            local entry = by_ft[ft] or {}
            local names = {}
            for _, name in ipairs(entry) do   -- ipairs: the list, not its stop_after_first key
              if adopted(ON_SAVE[name], dir) then names[#names + 1] = name end
            end
            local lsp = adopted(ON_SAVE.lsp[ft], dir)
            if #names == 0 and not lsp then return end
            -- `formatters` replaces the filetype's list for this run;
            -- stop_after_first keeps "first available wins" (goimports/gofmt).
            return { timeout_ms = 2000, formatters = names, stop_after_first = entry.stop_after_first,
              lsp_format = lsp and "fallback" or "never" }
          end,
        }
      end,
      keys = Keys.lazy_keys({
        { "code.format", function() require("conform").format({ timeout_ms = 20000 }) end },
        { "toggle.format_on_save", function()
          vim.g.format_on_save = not vim.g.format_on_save
          notify("Format on save: " .. (vim.g.format_on_save and "ON" or "OFF"))
        end },
      }),
    },
    {
      "danymat/neogen", cmd = "Neogen",
      opts = function() return { snippet_engine = "luasnip", languages = Snippets.neogen_languages() } end,
      keys = Keys.lazy_keys({
        { "edit.doc_comment", function() require("neogen").generate() end },
        { "edit.file_header", Snippets.file_header },
      }),
    },
    { "windwp/nvim-autopairs", event = "InsertEnter", opts = { check_ts = false, disable_filetype = { "fzf", "vim" } } },
    { "kylechui/nvim-surround", event = "VeryLazy", opts = {} },

    -- Terminal, git, sessions ---------------------------------------------------
    {
      "akinsho/toggleterm.nvim", version = "*", event = "VeryLazy",
      -- open_mapping takes a key or a list of keys; none at all is false.
      opts = { open_mapping = #Keys.keys_of("terminal.toggle") > 0 and Keys.keys_of("terminal.toggle") or false,
        direction = "float", start_in_insert = true, shade_terminals = true },
    },
    { "tpope/vim-fugitive", cmd = { "Git", "G", "Gdiffsplit", "Gvdiffsplit", "Gread", "Gwrite", "Gblame" } },
    {
      -- The commit graph with its branch lines, newest first: <CR> opens the
      -- commit under the cursor, a shows every branch, g? lists the keys.
      "rbong/vim-flog",
      cmd = { "Flog", "Flogsplit", "Floggit" },
      dependencies = { "tpope/vim-fugitive" },
      keys = Keys.lazy_keys({ { "git.graph", function() history_toggle("graph") end } }),
    },
    {
      -- Every changed file in one tab: the list on the left, a side-by-side diff
      -- on the right, editable; - stages a file, R refreshes the list, g? lists
      -- the keys. The maintained fork of sindrets/diffview.nvim (unmaintained
      -- since 2024): the same plugin and commands, kept working on new Neovim.
      "dlyongemallo/diffview.nvim",
      cmd = { "DiffviewOpen", "DiffviewToggle", "DiffviewClose", "DiffviewFileHistory" },
      opts = {
        hooks = {
          -- Diff windows do not wrap long lines. The two sides are aligned line
          -- by line (filler lines stand in for missing ones), so a line wrapped
          -- onto more screen rows on one side than the other shifts everything
          -- below it. Long lines scroll sideways instead, both sides together.
          -- The hook runs with the diff window current, so setlocal touches
          -- only that window.
          diff_buf_win_enter = function() vim.opt_local.wrap = false end,
        },
      },
      keys = Keys.lazy_keys({
        -- What is not committed yet: on top of the last commit, what an agent
        -- (or you) has changed since.
        {
          -- diffview's own toggle: one review per repository. A review this key
          -- (or <leader>gD) opened carries the tab it was opened from in the
          -- tab variable t:longhand_origin, which goes away with the tab;
          -- closing it from inside returns there instead of to whatever tab
          -- Neovim picks. Without that tab, Neovim's choice stands.
          "git.review",
          function()
            local from = vim.api.nvim_get_current_tabpage()
            local origin = vim.t.longhand_origin
            if not run_quiet("DiffviewToggle") then return end
            local now = vim.api.nvim_get_current_tabpage()
            if vim.api.nvim_tabpage_is_valid(from) then
              if now ~= from then vim.api.nvim_tabpage_set_var(now, "longhand_origin", from) end
            elseif origin and vim.api.nvim_tabpage_is_valid(origin) then
              vim.api.nvim_set_current_tabpage(origin)
            end
          end,
        },
        {
          -- A whole branch against its base, e.g. an agent's branch or a pull
          -- request: A...B is everything B has since it left A.
          "git.review_branch",
          function()
            -- Its review still open: as the history keys, pressed in the tab it
            -- was opened from or inside it, it closes; pressed in any other
            -- tab, it closes and asks for a review of the file there. Closed
            -- some other way (<leader>gd, :DiffviewClose), the tab is gone and
            -- the range is asked again.
            local from = vim.api.nvim_get_current_tabpage()
            if review.tab and vim.api.nvim_tabpage_is_valid(review.tab) then
              local same = from == review.tab or from == review.origin
              close_view(review.tab, "DiffviewClose", from, review.origin)
              review.tab, review.origin = nil, nil
              if same then return end
            end
            -- The repository diffview will open: git is asked there.
            local root, tried = repo_root()
            if not root then
              return notify("Not in a git repository: " .. vim.fn.fnamemodify(tried, ":~"), vim.log.levels.WARN)
            end
            local base = "main"
            local r = Proc.run({ "git", "symbolic-ref", "--short", "refs/remotes/origin/HEAD" }, { text = true, cwd = root })
            if r.code == 0 and vim.trim(r.stdout) ~= "" then
              base = vim.trim(r.stdout)
            elseif Proc.run({ "git", "rev-parse", "--verify", "--quiet", "master" }, { cwd = root }).code == 0
              and Proc.run({ "git", "rev-parse", "--verify", "--quiet", "main" }, { cwd = root }).code ~= 0 then
              base = "master"
            end
            vim.ui.input({ prompt = "Review (base...branch): ", default = base .. "...HEAD" }, function(range)
              -- The answered prompt stays on the command line until something
              -- else is shown, and opening the review shows nothing: clear it
              -- once here. Messages that follow still appear.
              vim.api.nvim_echo({}, false, {})
              range = vim.trim(range or "")
              if range == "" then return end
              -- Diffview reports a range git does not know in several lines
              -- (a Press ENTER prompt), then raises; ask git first and say it
              -- in one line. Options such as --cached are left to diffview.
              local rev = range:match("^%S+")
              if not rev:find("^%-") and Proc.run({ "git", "rev-parse", rev }, { cwd = root }).code ~= 0 then
                return notify("Not a revision or range git knows: " .. rev, vim.log.levels.WARN)
              end
              local before = vim.api.nvim_get_current_tabpage()
              if run_quiet("DiffviewOpen " .. range) then
                local now = vim.api.nvim_get_current_tabpage()
                if now ~= before then
                  review.tab, review.origin = now, before
                  vim.api.nvim_tabpage_set_var(now, "longhand_origin", before)   -- for <leader>gd
                end
              end
            end)
          end,
        },
        -- The commit history: commits listed at the bottom, newest first; the
        -- one under the cursor shows its changed files and their diffs above.
        -- :DiffviewFileHistory opens a new tab each time and has no toggle, so
        -- the tab it opened is kept here: the same key again closes it, the
        -- other key replaces it.
        { "git.history", function() history_toggle("repo") end },
        { "git.file_history", function() history_toggle("file") end },
      }),
    },
    {
      -- The sign column marks lines changed since the last commit (more exactly,
      -- against git's index): green ┃ added, blue ┃ changed, _ deleted below.
      -- <leader>hB compares with the remote branch instead, i.e. since the last
      -- push (or fetch).
      "lewis6991/gitsigns.nvim", event = { "BufReadPre", "BufNewFile" },
      opts = function()
        local upstream = false   -- comparing with @{upstream} (all buffers)
        local function toggle_base()
          local gs = require("gitsigns")
          if upstream then
            gs.reset_base(true)   -- true: every buffer, and those opened later
            upstream = false
            return notify("Git changes: since the last commit")
          end
          -- A branch never pushed has no upstream; change_base would raise.
          local dir = vim.fs.dirname(vim.api.nvim_buf_get_name(0))
          local r = Proc.run({ "git", "-C", dir, "rev-parse", "--abbrev-ref", "@{upstream}" }, { text = true })
          if r.code ~= 0 then
            return notify("This branch has no remote branch yet (git push -u sets one).", vim.log.levels.WARN)
          end
          gs.change_base("@{upstream}", true)
          upstream = true
          notify("Git changes: since the last push (" .. vim.trim(r.stdout) .. ")")
        end
        return {
          -- Runs for each buffer gitsigns manages (a file tracked by git), so
          -- these keys exist only there.
          on_attach = function(buf)
            local gs = require("gitsigns")
            local o = { buf = buf }
            -- ]c / [c as kickstart has them: in a diff window Neovim's own
            -- "next / previous difference", elsewhere the next git change.
            local function change(dir, key)
              return function()
                if vim.wo.diff then return vim.cmd.normal({ key, bang = true }) end
                gs.nav_hunk(dir)
              end
            end
            Keys.bind("git.next_change", change("next", "]c"), o)
            Keys.bind("git.prev_change", change("prev", "[c"), o)
            Keys.bind("git.preview", gs.preview_hunk, o)
            Keys.bind("git.discard_change", gs.reset_hunk, o)
            Keys.bind("git.blame", function() gs.blame_line({ full = true }) end, o)
            Keys.bind("git.base", toggle_base, o)
          end,
        }
      end,
    },
    {
      "folke/persistence.nvim", event = "BufReadPre", opts = {},
      keys = Keys.lazy_keys({
        { "session.restore", function() require("persistence").load() end },
        { "session.last", function() require("persistence").load({ last = true }) end },
      }),
    },

    -- Debugging (adapters are fetched on the first <F5>) -------------------------
    {
      "rcarriga/nvim-dap-ui", enabled = SETTINGS.debug,
      dependencies = { "mfussenegger/nvim-dap", "nvim-neotest/nvim-nio" },
      config = function()
        local dap, dapui = require("dap"), require("dapui")
        dapui.setup()
        -- The program's output goes to a terminal in dap-ui's console pane.
        -- dap-ui hands nvim-dap only that buffer, so nvim-dap made the terminal
        -- half the screen tall while the pane is 10 lines, and the output sat
        -- above what the pane shows until you entered it once. Hand over the
        -- pane's window as well, so the terminal takes its size, and keep the
        -- pane on the newest line while you work elsewhere (dap-ui scrolls it
        -- only while the console is the current window).
        local console = dap.defaults.fallback.terminal_win_cmd
        dap.defaults.fallback.terminal_win_cmd = function(config)
          local buf = console(config)
          if not vim.b[buf].longhand_follow then
            vim.b[buf].longhand_follow = true
            vim.api.nvim_buf_attach(buf, false, { on_lines = function()
              vim.schedule(function()
                if not vim.api.nvim_buf_is_valid(buf) then return end
                local last = vim.api.nvim_buf_line_count(buf)
                for _, w in ipairs(vim.fn.win_findbuf(buf)) do
                  if w ~= vim.api.nvim_get_current_win() then
                    vim.api.nvim_win_set_cursor(w, { last, 0 })
                  end
                end
              end)
            end })
          end
          local win = vim.fn.bufwinid(buf)
          return buf, win ~= -1 and win or nil
        end
        -- Close the panes, then run dap_end (section 11). A stop (<S-F5>) closes
        -- the session as soon as the adapter answers, so terminated/exited may
        -- never come: the last session ending (on_session with no new one) does
        -- the same. That can be told from the adapter's exit callback, a fast
        -- event where windows cannot be touched, so both wait for the next tick.
        -- SETTINGS.build: the program's output stays when the panes close (the
        -- variables and the stack mean nothing once it has ended), in a window
        -- of Longhand's own under the code; q there closes it, the next session too.
        local kept
        local function unkeep()
          if kept and vim.api.nvim_win_is_valid(kept.win) then vim.api.nvim_win_close(kept.win, true) end
          if kept then pcall(vim.keymap.del, "n", "q", { buf = kept.buf }) end
          kept = nil
        end
        local function keep_console()
          local buf = require("dapui").elements.console.buffer()
          if vim.bo[buf].buftype ~= "terminal" or #vim.fn.win_findbuf(buf) == 0 then return end
          vim.schedule(function()   -- after dapui.close(): the window is a new one
            if not vim.api.nvim_buf_is_valid(buf) then return end
            kept = { buf = buf, win = vim.api.nvim_open_win(buf, false, { split = "below", win = -1, height = 10 }) }
            -- A terminal keeps the rows of its tallest window once its program has
            -- ended, so the output can sit above rows left blank: end the view on its
            -- last line with text, or with the exit line Neovim puts in an extmark.
            vim.api.nvim_win_call(kept.win, function()
              local mark = vim.api.nvim_buf_get_extmarks(buf, -1, -1, 0, { limit = 1 })[1]
              local last = math.max(vim.fn.prevnonblank("$"), mark and mark[2] + 1 or 0, 1)
              vim.fn.winrestview({ lnum = last, topline = math.max(1, last - vim.api.nvim_win_get_height(0) + 1) })
            end)
            Keymaps.map("n", "q", unkeep, { buf = buf, nowait = true, desc = "Close the program's output" })
          end)
        end
        local kept_for   -- terminated and exited both come: keep it once
        local function finish(session)
          vim.schedule(function()
            if SETTINGS.build and kept_for ~= session.id then
              kept_for = session.id
              keep_console()
            end
            dapui.close()
            Run.dap_end(session)
          end)
        end
        dap.listeners.after.event_initialized.longhand = function()
          unkeep()
          dapui.open()
        end
        dap.listeners.before.event_terminated.longhand = finish
        dap.listeners.before.event_exited.longhand = finish
        dap.listeners.on_session.longhand = function(old, new)
          if old and not new then finish(old) end
        end
      end,
      keys = Keys.lazy_keys({
        { "debug.continue", Run.dap_continue },
        { "debug.stop", function() require("dap").terminate() end },
        { "debug.breakpoint", function() require("dap").toggle_breakpoint() end },
        { "debug.step_over", function() require("dap").step_over() end },
        { "debug.step_into", function() require("dap").step_into() end },
        { "debug.step_out", function() require("dap").step_out() end },
        {
          "debug.condition",
          function()
            local cond = vim.fn.input("Breakpoint condition: ")
            vim.api.nvim_echo({}, false, {})   -- clear the answered prompt, as for <leader>gD
            require("dap").set_breakpoint(cond)
          end,
        },
        { "debug.repl", function() require("dap").repl.toggle() end },
        { "debug.ui", function() require("dapui").toggle() end },
      }),
    },

    -- Your plugins -------------------------------------------------------------
    -- :Longhand add owner/repo writes new specs between the two markers below (keep
    -- them); you may write here by hand as well. A new plugin is installed at its
    -- newest commit and enters the LOCK with the next :Longhand pin.
    -- @@PLUGINS BEGIN
    -- @@PLUGINS END
  }

  -- lazy.nvim reads plugin versions from a lockfile; ours is written from the
  -- LOCK table (installer, :Longhand switch), and lazy keeps it current afterwards.
  if not uv.fs_stat(FILE.lockfile) then Fs.json_write(FILE.lockfile, LOCK.plugins) end

  -- Hand every spec to lazy.nvim: it installs what is missing (at the
  -- lockfile's commits) and loads each plugin at the moment its spec names.
  require("lazy").setup(plugins, {
    lockfile = FILE.lockfile,
    ui = { border = "rounded" },
    git = { url_format = SETTINGS.github .. "/%s.git", timeout = 300 },
    rocks = { enabled = false },   -- no luarocks needed; also silences :checkhealth
    change_detection = { notify = false },
    install = { colorscheme = { "NeoSolarized", "habamax" } },
    performance = { rtp = { disabled_plugins = { "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin" } } },
  })

  -- nvim-treesitter puts its parser directory on 'runtimepath' when set up;
  -- do it now so parsers installed in earlier sessions are found at once.
  pcall(function() require("nvim-treesitter").setup({}) end)

  -- Undo tree: Neovim ships one (since 0.12); no plugin required.
  Keys.bind("edit.undo_tree", function()
    vim.cmd.packadd("nvim.undotree")
    require("undotree").open()
  end)
  return { pin_lazy_self = pin_lazy_self }
end
local Plugins = require("longhand.plugins")

-- ============================================================================
-- 13. Dashboard — a hexagram drawn in plain ASCII, so it survives any terminal
-- ============================================================================
package.preload["longhand.dashboard"] = function()
  -- Two interlocking triangles, generated rather than pasted: the upward one in
  -- one colour, the downward one in another, the title in the hexagon between.
  -- title1 and title2 go on the two widest rows of the hexagon; version, if
  -- given, on the row below them.
  local function hexagram(n, title1, title2, version)
    -- n: rows per triangle (a multiple of 3 keeps the star symmetric)
    local k = n / 3                       -- the downward triangle starts k rows lower
    local c0 = n + 1                      -- apex column of the upward triangle
    local rows, width = n + k, 2 * n + 2
    local grid = {}
    for r = 0, rows - 1 do
      grid[r] = {}
      for c = 0, width - 1 do grid[r][c] = { " ", nil } end
    end
    local function put(r, c, ch, hl)
      if grid[r] and grid[r][c] and grid[r][c][1] == " " then grid[r][c] = { ch, hl } end
    end
    for r = 0, n - 1 do                    -- upward triangle
      put(r, c0 - r, "/", "LonghandUp")
      put(r, c0 + 1 + r, "\\", "LonghandUp")
    end
    for r = k, k + n - 1 do                -- downward triangle
      put(r, (c0 - n + 1) + (r - k), "\\", "LonghandDown")
      put(r, (c0 + n) - (r - k), "/", "LonghandDown")
    end
    for c = c0 - n + 2, c0 + n - 1 do put(n - 1, c, "_", "LonghandUp") end   -- upward base
    for c = c0 - n + 1, c0 + n do put(k - 1, c, "_", "LonghandDown") end     -- downward top
    local mid = math.floor((n - 1 + k) / 2)   -- the widest rows of the hexagon
    -- The texts are written into cells of the finished grid, never spliced into
    -- a line, so the star keeps its shape whatever their length. A text is
    -- drawn only where it and one blank on each side fit between the lines;
    -- one that would not fit (a very long version) is left out.
    local texts = { { title1, "LonghandTitle" }, { title2, "LonghandTitle" }, { version, "LonghandVersion" } }
    for i, t in ipairs(texts) do
      local text, hl, r = t[1], t[2], mid + i - 1
      if text then
        local start = c0 - math.floor((#text - 1) / 2)
        local fits = true
        for c = start - 1, start + #text do
          if not (grid[r][c] and grid[r][c][1] == " ") then fits = false end
        end
        if fits then
          for j = 1, #text do grid[r][start + j - 1] = { text:sub(j, j), hl } end
        end
      end
    end
    local lines, hls = {}, {}
    for r = 0, rows - 1 do
      local chars = {}
      for c = 0, width - 1 do
        chars[#chars + 1] = grid[r][c][1]
        if grid[r][c][2] then table.insert(hls, { r, c, grid[r][c][2] }) end
      end
      lines[#lines + 1] = (table.concat(chars):gsub("%s+$", ""))
    end
    return lines, hls, width
  end

  -- { key, label, command }: the key and the label come from the start.*
  -- actions of KEYS (section 1a); an action without a key is left out.
  local DASH_ITEMS = {}
  for _, item in ipairs({
    { "start.files", "FzfLua files" }, { "start.recent", "FzfLua oldfiles" },
    { "start.grep", "FzfLua live_grep" }, { "start.session", "lua require('persistence').load()" },
    { "start.explorer", "Neotree toggle" }, { "start.config", "edit $MYVIMRC" },
    { "start.doctor", "Longhand doctor" }, { "start.plugins", "Lazy" }, { "start.quit", "qa" },
  }) do
    local key = Keys.keys_of(item[1])[1]
    if key then DASH_ITEMS[#DASH_ITEMS + 1] = { key, Keys.ACTION[item[1]][4], item[2] } end
  end

  -- A namespace groups highlights (extmarks) so they can be cleared together.
  local dash = { buf = nil, ns = vim.api.nvim_create_namespace("longhand_dashboard") }

  local function dash_highlights()
    -- default = true: only if the colour scheme has not defined the group itself.
    vim.api.nvim_set_hl(0, "LonghandUp", { link = "Function", default = true })
    vim.api.nvim_set_hl(0, "LonghandDown", { link = "Statement", default = true })
    vim.api.nvim_set_hl(0, "LonghandTitle", { link = "Title", default = true })
    -- The release under the title: cyan in Solarized (Constant), the one accent
    -- not yet on this screen, and not bold, so it stays below the title.
    vim.api.nvim_set_hl(0, "LonghandVersion", { link = "Constant", default = true })
    vim.api.nvim_set_hl(0, "LonghandKey", { link = "Special", default = true })
    vim.api.nvim_set_hl(0, "LonghandFooter", { link = "Comment", default = true })
  end

  local function dash_render()
    local buf = dash.buf
    if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
    local win = vim.fn.bufwinid(buf)
    if win == -1 then return end
    local W, H = vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win)

    local art, art_hls, art_w = hexagram(12, "Neovim", "Longhand", LOCK.release and ("v" .. LOCK.release))
    -- The menu in as many columns (3, 2 or 1) as the window is wide enough
    -- for, so a narrow window (a tmux pane) gets every item.
    local function menu_in(cols)
      local m = {}
      for i = 1, #DASH_ITEMS, cols do
        local row = {}
        for j = i, math.min(i + cols - 1, #DASH_ITEMS) do
          row[#row + 1] = ("%s  %-15s"):format(DASH_ITEMS[j][1], DASH_ITEMS[j][2])
        end
        m[#m + 1] = (table.concat(row, "  "):gsub("%s+$", ""))
      end
      return m
    end
    local menu
    for _, cols in ipairs({ 3, 2, 1 }) do
      menu = menu_in(cols)
      local widest = 0
      for _, l in ipairs(menu) do widest = math.max(widest, #l) end
      if widest <= W then break end
    end
    -- The line under the menu loses its least useful parts (start-up time,
    -- then the plugin count) until it fits; nothing is shown if even the
    -- Neovim version does not.
    local stats = (function()
      local v = vim.version()
      local parts = { ("Neovim %d.%d.%d"):format(v.major, v.minor, v.patch) }
      local ok, lazy = pcall(require, "lazy")
      if ok then
        local st = lazy.stats()
        parts[2] = ("%d plugins"):format(st.count)
        if st.startuptime and st.startuptime > 0 then
          parts[3] = ("started in %d ms"):format(math.floor(st.startuptime + 0.5))
        end
      end
      for n = #parts, 1, -1 do
        local s = table.concat(parts, " · ", 1, n)
        if vim.fn.strdisplaywidth(s) <= W then return s end
      end
      return ""
    end)()

    local show_art = H >= #art + #menu + 6 and W >= art_w + 2
    local body, kinds = {}, {}
    if show_art then
      for _, l in ipairs(art) do body[#body + 1] = l; kinds[#kinds + 1] = "art" end
      body[#body + 1] = ""; kinds[#kinds + 1] = ""
    end
    for _, l in ipairs(menu) do body[#body + 1] = l; kinds[#kinds + 1] = "menu" end
    body[#body + 1] = ""; kinds[#kinds + 1] = ""
    body[#body + 1] = stats; kinds[#kinds + 1] = "footer"

    local top = math.max(0, math.floor((H - #body) / 2))
    local lines, pads = {}, {}
    for _ = 1, top do lines[#lines + 1] = "" end
    local block_w = 0
    for i, l in ipairs(body) do
      if kinds[i] ~= "footer" then block_w = math.max(block_w, vim.fn.strdisplaywidth(l)) end
    end
    if show_art then block_w = math.max(block_w, art_w) end
    for i, l in ipairs(body) do
      local w = kinds[i] == "art" and art_w or (kinds[i] == "menu" and block_w or vim.fn.strdisplaywidth(l))
      local pad = math.max(0, math.floor((W - w) / 2))
      pads[i] = pad
      lines[#lines + 1] = string.rep(" ", pad) .. l
    end

    vim.bo[buf].modifiable = true
    -- set_lines(buf, start, end, strict, lines): 0..-1 replaces the whole buffer.
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.api.nvim_buf_clear_namespace(buf, dash.ns, 0, -1)
    local function hl(row, col_s, col_e, group)
      -- An extmark colours a span (row, col_s .. end_col) without touching the text.
      vim.api.nvim_buf_set_extmark(buf, dash.ns, row, col_s, { end_col = col_e, hl_group = group })
    end
    for i, kind in ipairs(kinds) do
      local row = top + i - 1
      if kind == "menu" then
        local text = body[i]
        local s = 1
        while true do
          local a, b = text:find("%f[%w]%w%f[%W]  ", s)
          if not a then break end
          hl(row, pads[i] + a - 1, pads[i] + a, "LonghandKey")
          s = b + 1
        end
      elseif kind == "footer" then
        hl(row, pads[i], pads[i] + #body[i], "LonghandFooter")
      end
    end
    if show_art then
      for _, h in ipairs(art_hls) do hl(top + h[1], pads[1] + h[2], pads[1] + h[2] + 1, h[3]) end
    end
  end

  local function dash_open()
    -- Only for a bare `nvim`: no file arguments, no piped input, nothing typed.
    if vim.fn.argc() > 0 or vim.g.longhand_stdin or HEADLESS then return end
    local cur = vim.api.nvim_get_current_buf()
    if vim.api.nvim_buf_get_name(cur) ~= "" or vim.bo[cur].modified
      or vim.api.nvim_buf_line_count(cur) > 1 or #(vim.api.nvim_buf_get_lines(cur, 0, 1, false)[1] or "") > 0 then
      return
    end
    dash_highlights()
    local buf = vim.api.nvim_create_buf(false, true)
    dash.buf = buf
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].filetype = "longhand"
    vim.api.nvim_win_set_buf(0, buf)
    local win = vim.api.nvim_get_current_win()
    -- [0]: options local to this buffer-in-window; the next file gets the defaults back.
    for opt, val in pairs({ number = false, relativenumber = false, cursorline = false, cursorcolumn = false,
      colorcolumn = "", signcolumn = "no", list = false, foldcolumn = "0", spell = false, wrap = false }) do
      vim.wo[win][0][opt] = val
    end
    if vim.api.nvim_buf_is_valid(cur) and cur ~= buf then pcall(vim.api.nvim_buf_delete, cur, {}) end
    for _, item in ipairs(DASH_ITEMS) do
      -- Fuzzy-finder items go through the fzf guard (section 9), like their keys.
      local sub = item[3]:match("^FzfLua (%S+)$")
      Keymaps.map("n", item[1], sub and Provision.fzf_cmd(sub) or ("<cmd>" .. item[3] .. "<CR>"), { buf = buf, nowait = true, desc = item[2] })
    end
    dash_render()
    local g = vim.api.nvim_create_augroup("longhand_dashboard", { clear = true })
    -- The terminal may report its real size only after VimEnter; redraw then too.
    vim.api.nvim_create_autocmd({ "VimResized", "WinResized", "UIEnter" }, { group = g, callback = dash_render })
    vim.defer_fn(dash_render, 50)
    vim.api.nvim_create_autocmd("User", { group = g, pattern = "VeryLazy", callback = dash_render })
    vim.api.nvim_create_autocmd("ColorScheme", { group = g, callback = function() dash_highlights(); dash_render() end })
    vim.api.nvim_create_autocmd("BufWipeout", { group = g, buf = buf, callback = function()
      dash.buf = nil
      pcall(vim.api.nvim_del_augroup_by_id, g)
    end })
  end

  -- `cmd | nvim -` reads stdin: remember it, so the start screen stays away.
  vim.api.nvim_create_autocmd("StdinReadPre", { callback = function() vim.g.longhand_stdin = true end })
  vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = dash_open })
end
require("longhand.dashboard")

-- ============================================================================
-- 14. Commands
-- ============================================================================
package.preload["longhand.commands"] = function()

  -- :Longhand install [lang ...|all] — provision now instead of waiting to meet a file.
  local function lang_ids(args)
    if #args == 0 then
      local id = Languages.FT_LANG[vim.bo.filetype]
      return id and { id } or {}
    end
    if args[1] == "all" then return vim.tbl_keys(Languages.LANGS) end
    local ids = {}
    for _, a in ipairs(args) do
      local id = Languages.LANGS[a] and a or Languages.FT_LANG[a]
      if id then ids[#ids + 1] = id else notify("Unknown language: " .. a, vim.log.levels.WARN) end
    end
    return ids
  end

  -- In headless runs (:Longhand sync from the installer) we wait until everything settles.
  local function wait_until_idle(timeout_ms)
    if not HEADLESS then return end
    -- vim.wait keeps the event loop running (so downloads and callbacks make
    -- progress) until no job is in flight, checking every 500 ms.
    vim.wait(timeout_ms or 20 * 60 * 1000, function()
      return next(Provision.inflight) == nil
    end, 500)
  end

  local function provision(ids)
    Provision.P.offered = {}
    for _, id in ipairs(ids) do
      Provision.P.lang[id] = nil
      Provision.ensure_lang(id, { force = true })
    end
    wait_until_idle()
  end

  -- :Longhand <subcommand> [arguments] is the one command that manages Longhand
  -- itself. sub(name, fn, opts) registers a subcommand; the command (defined at
  -- the end of this section) finds it by its first word and calls fn(cmd) with
  -- what follows: cmd.args (the text) and cmd.fargs (the words, e.g.
  -- { "python", "rust" }). opts:
  --   nargs     0 (default), 1, "?" (zero or one) or "*" (any number)
  --   complete  a function returning the words <Tab> may offer, or a
  --             completion type for getcompletion() such as "dir"
  --   usage     the arguments, shown when they are wrong; desc  one line
  -- into: the table of another command (PROJECT, for :Project) instead of SUB.
  local SUB, PROJECT = {}, {}
  local function sub(name, fn, opts, into)
    opts = opts or {}
    (into or SUB)[name] = { fn = fn, nargs = opts.nargs or 0, complete = opts.complete, usage = opts.usage or "",
      desc = opts.desc or "" }
  end

  sub("install", function(cmd)
    provision(lang_ids(cmd.fargs))
  end, {
    nargs = "*", usage = "<language>… | all", desc = "Provision language tooling now",
    complete = function() return vim.list_extend({ "all" }, vim.tbl_keys(Languages.LANGS)) end,
  })

  -- :Longhand keymap <scheme> — a keymap scheme: a file, owner/repo/name (the
  -- file name.json in that GitHub repository), or default for none. A scheme
  -- is JSON, comments allowed: { "format": 1, "name": …, "keys": { "<action
  -- id>": keys } }. JSON is data only, so nothing in it can run; what goes
  -- into the @@KEYMAP block is Longhand's own rendering of what passed.
  local function keymap(src)
    local function write(body)
      Source.edit_init(function(t)
        return (Source.replace(t, "KEYMAP", body):gsub("(%-%- @@KEYMAP BEGIN\n)\n", "%1", 1))
      end)
    end
    if src == "default" then
      write("")
      return notify("Keymap scheme removed: Longhand's own keys from the next start of Neovim.")
    end
    local text, source
    local path = vim.fs.normalize(vim.fn.fnamemodify(vim.fn.expand(src), ":p"))
    if uv.fs_stat(path) then
      text, source = Fs.read_file(path), path
    else
      local owner, repo, name = src:match("^([%w_.-]+)/([%w_.-]+)/([%w_.-]+)$")
      if not owner then
        return notify("No such file, nor owner/repo/name: " .. src, vim.log.levels.WARN)
      end
      local dir = uv.fs_mkdtemp(joinpath(uv.os_tmpdir(), "longhand-keymap-XXXXXX"))
      local r = Proc.run({ "git", "clone", "--depth", "1", "--quiet",
        ("%s/%s/%s"):format(SETTINGS.github, owner, repo), dir })
      text = r.code == 0 and Fs.read_file(joinpath(dir, name .. ".json")) or nil
      Fs.rm(dir)
      if not text then
        return notify(r.code == 0 and ("%s/%s has no %s.json"):format(owner, repo, name)
          or ("Could not fetch %s/%s: %s"):format(owner, repo, vim.trim(r.stderr or "")), vim.log.levels.WARN)
      end
      source = src
    end
    local ok, scheme = pcall(vim.json.decode, text, { skip_comments = true })
    if not (ok and type(scheme) == "table" and scheme.format == 1 and type(scheme.keys) == "table") then
      return notify(('%s is not a keymap scheme ({ "format": 1, "keys": { … } })%s'):format(source,
        ok and "" or (": " .. tostring(scheme))), vim.log.levels.WARN)
    end
    local keys, n, wrong = {}, 0, {}
    for id, v in pairs(scheme.keys) do
      if type(id) ~= "string" or not Keys.ACTION[id] then
        wrong[#wrong + 1] = ("  not an action of Longhand, left out: %s"):format(tostring(id))
      elseif not Keys.valid_keys(v) then
        wrong[#wrong + 1] = ("  %s: a key, a list of keys, or false — left out"):format(id)
      else
        keys[id], n = v, n + 1
      end
    end
    table.sort(wrong)
    local name = type(scheme.name) == "string" and scheme.name or source
    write("KEYS.scheme = " .. vim.inspect({ name = name, source = source, keys = keys }))
    notify(table.concat(vim.list_extend({ ("Keymap scheme %s (%d keys) is in init.lua: restart Neovim to use it.")
      :format(name, n) }, wrong), "\n"), #wrong > 0 and vim.log.levels.WARN or nil)
  end
  if SETTINGS.keymap then
    sub("keymap", function(cmd) keymap(cmd.args) end,
      { nargs = 1, complete = "file", usage = "<file | owner/repo/name | default>", desc = "Use a keymap scheme" })
  end

  -- :Project build / clean / rebuild / target — what <F7> and its kin do
  -- (section 11). They work on your project, not on Longhand, so they are a
  -- command of their own.
  sub("build", function() Run.build() end, { desc = "Build the project, else compile this file" }, PROJECT)
  sub("clean", Run.clean, { desc = "Clean the build" }, PROJECT)
  sub("rebuild", Run.rebuild, { desc = "Clean, then build" }, PROJECT)
  sub("target", Run.target, { desc = "Pick the program Run starts" }, PROJECT)

  -- :Longhand prewarm [dir] — scan a project and provision every language it contains.
  sub("prewarm", function(cmd)
    local root = vim.fs.normalize(vim.fn.fnamemodify(cmd.args ~= "" and cmd.args or ".", ":p"))
    local seen, count = {}, 0
    local skip = { [".git"] = true, node_modules = true, [".cache"] = true, build = true, target = true, [".venv"] = true }
    -- vim.fs.dir walks a tree: yields (relative name, "file" | "directory" | ...);
    -- skip(dir) returning false keeps it from descending into that directory.
    for name, kind in vim.fs.dir(root, { depth = 6, skip = function(dir) return not skip[vim.fs.basename(dir)] end }) do
      if kind == "file" then
        count = count + 1
        local ft = vim.filetype.match({ filename = joinpath(root, name) })
        local id = ft and Languages.FT_LANG[ft]
        if id then seen[id] = true end
        if count > 20000 then break end
      end
    end
    local ids = vim.tbl_keys(seen)
    table.sort(ids)
    notify(("Prewarming %d language(s) found in %s: %s"):format(#ids, root, table.concat(ids, ", ")))
    if HEADLESS then
      for name in pairs(Provision.PORTABLE) do Provision.ensure_portable(name, function() end) end
    end
    provision(ids)
  end, { nargs = "?", complete = "dir", usage = "[directory]", desc = "Provision every language found in a directory" })
  -- nargs = "?": zero or one argument; complete = "dir": <Tab> completes directories.

  -- ---------------------------------------------------------------------------
  -- 14a. Generations — what is live, and how it compares with the LOCK
  -- ---------------------------------------------------------------------------
  local function installed_tools()   -- Mason package -> installed version
    local ok, reg = pcall(require, "mason-registry")
    if not ok then return nil end
    local t = {}
    for _, pkg in ipairs(reg.get_installed_packages()) do t[pkg.name] = pkg:get_installed_version() or "?" end
    return t
  end

  -- :Longhand sync — make the plugins match the LOCK, fetch the command-line tools,
  -- and rebuild parsers left for the Neovim now in place.
  -- The installer and every switch run it under the new Neovim, headless.
  sub("sync", function()
    local ok_lazy, manage = pcall(require, "lazy.manage")
    if ok_lazy then
      notify("Plugins: installing what is missing …")
      -- lazy rewrites its lockfile from the checkouts after every operation, so
      -- hand it the LOCK afresh before each step rather than trusting the file.
      local lock = require("lazy.manage.lock")
      -- lazy.manage (install / restore / clean) and lazy.manage.lock are
      -- lazy.nvim internals, the same code its :Lazy commands run. lock.lock is
      -- its in-memory copy of the lockfile; _loaded = true stops it re-reading.
      local function from_lock()
        Fs.json_write(FILE.lockfile, LOCK.plugins)
        lock.lock, lock._loaded = vim.deepcopy(LOCK.plugins), true
      end
      from_lock()
      manage.install({ wait = true, show = false, lockfile = true })
      manage.clean({ wait = true, show = false })
      -- Only plugins not already at the LOCK's commit are restored: :Lazy
      -- restore fetches every plugin it is given, even one already in place.
      -- What is checked out comes from git itself; a plugin not installed
      -- (no longer declared, so just cleaned) is skipped.
      local moved = {}
      for name, want in pairs(LOCK.plugins) do
        local dir = joinpath(DIR.data, "lazy", name)
        if want.commit and uv.fs_stat(dir) then
          local head = LC.git_lines(dir, { "rev-parse", "HEAD" })
          if not (head and head[1] == want.commit) then moved[#moved + 1] = name end
        end
      end
      table.sort(moved)
      if #moved > 0 then
        notify(("Plugins: checking out the LOCK's commit for %s"):format(table.concat(moved, ", ")))
        from_lock()
        -- require("lazy").restore = :Lazy restore [plugins]: only the plugins named.
        require("lazy").restore({ plugins = moved, wait = true, show = false })
      end
      Plugins.pin_lazy_self()
      pcall(lock.update)   -- the lockfile now records exactly what is checked out
    end
    -- The command-line tools the editor relies on everywhere: fzf (every
    -- fuzzy-finder key), ripgrep and fd. Fetched here, so they are present the
    -- first time the editor opens, not a few seconds after.
    notify("Command-line tools: " .. table.concat(vim.tbl_keys(Provision.PORTABLE), ", "))
    for name in pairs(Provision.PORTABLE) do
      Provision.ensure_portable(name, function(ok, why)
        if not ok then notify("Tool " .. name .. ": " .. tostring(why), vim.log.levels.WARN) end
      end)
    end
    wait_until_idle()
    if LC.pending().parsers then
      Provision.rebuild_parsers(function(ok, why)
        if ok then LC.clear_pending("parsers") else notify("Parser rebuild: " .. tostring(why), vim.log.levels.WARN) end
      end)
      wait_until_idle()
    end
    notify("Sync finished.")
  end, { desc = "Bring plugins in line with the LOCK; fetch rg, fd and fzf; rebuild pending parsers" })

  -- Switch the live generation, then sync it in a window you can watch.
  local function go_to_generation(name, action)
    local ok, err, aside = pcall(LC.switch, name)
    if not ok then return notify(action .. " failed: " .. tostring(err), vim.log.levels.ERROR) end
    LC.history(action, name)
    local tidied = LC.tidy()
    -- A new process: the Neovim and init.lua just switched to, run headless.
    -- "+cmd" runs an Ex command after start-up; "+qa" quits when it is done.
    local sync = { LC.current_exe(), "--headless", "+Longhand sync", "+qa" }
    local function done(code)
      -- The set-aside line was shown before the window covered it: say it again.
      return ("Now on generation %s%s. Restart Neovim to use it.%s%s"):format(name,
        code == 0 and "" or " (sync reported problems; see :Longhand doctor after the restart)",
        tidied and " " .. tidied or "",
        aside and "\nYour unpinned init.lua was set aside as " .. vim.fn.fnamemodify(aside, ":~") or "")
    end
    -- The Neovim switched to may be another release than this one: see LC.nvim_env.
    local env = { env = LC.nvim_env(), clear_env = true }
    if HEADLESS then return notify(done(Proc.run(sync, env).code)) end
    Provision.float_term(sync, action .. " → " .. name, done, env)
  end

  -- :Longhand update-unsafe [--all | vX.Y.Z] — try upstream's newest as a candidate.
  --   (no argument)  check what is newer, then choose in a checklist
  --   --all          take everything newer, without asking
  --   vX.Y.Z         change only Neovim, to that release
  -- "Unsafe": these versions come straight from each project and nobody has
  -- proven them together, unlike a release of Longhand (:Longhand update, below).
  -- Whatever is taken becomes a candidate: restart, try it (:Longhand diff shows
  -- what changed), then :Longhand pin keeps it or :Longhand rollback drops it.
  local tag_cache
  local function release_tags()
    tag_cache = tag_cache or LC.release_tags()
    return tag_cache
  end

  -- Everything newer (LC.check_updates), against the cached release tags.
  local function check_updates(cb) return LC.check_updates(release_tags(), cb) end

  -- Make the chosen items a candidate (LC.apply_updates) and say how it went.
  local function apply_updates(chosen, scope)
    local ok, err = pcall(LC.apply_updates, chosen, scope, function(problems)
      -- One line (a longer message brings up "Press ENTER").
      notify(#problems == 0 and "Candidate ready. Restart to try it; :Longhand diff, then :Longhand pin or :Longhand rollback."
        or ("Candidate ready with problems: %s"):format(table.concat(problems, "; ")),
        #problems == 0 and vim.log.levels.INFO or vim.log.levels.WARN)
    end)
    if not ok then notify("Update failed: " .. tostring(err), vim.log.levels.ERROR) end
  end

  -- The checklist: one line per item, nothing ticked at first. Ticking a plugin
  -- also ticks the plugins it depends on that have updates too (not the other
  -- way round); a dependency of a ticked plugin says so, even if unticked.
  local function choose_updates(items)
    local on = {}
    local index = {}   -- plugin name -> item number
    for i, it in ipairs(items) do if it.kind == "plugin" then index[it.name] = i end end
    local head = { "Space ticks · a all · n none · Enter updates the ticked items · q cancels", "" }
    local namew = 0
    for _, it in ipairs(items) do namew = math.max(namew, #it.name) end
    local buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "wipe"

    local function render()
      local needed_by = {}   -- dependency -> the ticked plugin needing it
      for i, it in ipairs(items) do
        if on[i] and it.kind == "plugin" then
          for dep in pairs(LC.plugin_deps(it.name)) do needed_by[dep] = needed_by[dep] or it.name end
        end
      end
      local lines = vim.list_extend({}, head)
      for i, it in ipairs(items) do
        local note = it.kind == "plugin" and needed_by[it.name] and ("   (needed by " .. needed_by[it.name] .. ")") or ""
        -- ✓ rather than √: √ is "ambiguous width" in Unicode, drawn two cells
        -- wide by many CJK terminals while Neovim counts one.
        lines[#lines + 1] = ("%s %-" .. namew .. "s   %s%s"):format(on[i] and "[✓]" or "[ ]", it.name, it.detail, note)
      end
      vim.bo[buf].modifiable = true
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
      vim.bo[buf].modifiable = false
    end

    local function current() return vim.api.nvim_win_get_cursor(0)[1] - #head end
    local function toggle()
      local i = current()
      if not items[i] then return end
      on[i] = not on[i]
      if on[i] and items[i].kind == "plugin" then
        for dep in pairs(LC.plugin_deps(items[i].name)) do
          if index[dep] then on[index[dep]] = true end
        end
      end
      render()
    end
    local function set_all(v) for i in ipairs(items) do on[i] = v end; render() end

    render()
    local w = math.min(vim.o.columns - 4, math.max(78, namew + 60))
    local h = math.min(vim.o.lines - 4, #items + #head)
    local win = vim.api.nvim_open_win(buf, true, {
      relative = "editor", width = w, height = h, border = "rounded",
      row = math.floor((vim.o.lines - h) / 2), col = math.floor((vim.o.columns - w) / 2),
      title = " Longhand update-unsafe ", title_pos = "center",
    })
    -- No inherited line numbers; one line per item (no wrapping), the current
    -- one highlighted.
    vim.wo[win].number, vim.wo[win].relativenumber = false, false
    vim.wo[win].wrap, vim.wo[win].cursorline = false, true
    vim.wo[win].winhighlight = "CursorLine:LonghandMenuSel"   -- see Habits
    -- The cursor stays inside the brackets of an item line: column 1 (0-based)
    -- of the lines below the header. Any move (j/k, gg/G, a mouse click) is
    -- put back there.
    vim.api.nvim_win_set_cursor(win, { #head + 1, 1 })
    vim.api.nvim_create_autocmd("CursorMoved", {
      buf = buf,
      callback = function()
        local row = vim.api.nvim_win_get_cursor(0)[1]
        row = math.max(#head + 1, math.min(row, #head + #items))
        vim.api.nvim_win_set_cursor(0, { row, 1 })
      end,
    })
    local o = { buf = buf, nowait = true }
    Keymaps.map("n", "<Space>", toggle, o)
    Keymaps.map("n", "a", function() set_all(true) end, o)
    Keymaps.map("n", "n", function() set_all(false) end, o)
    Keymaps.map("n", "q", "<cmd>close<CR>", o)
    Keymaps.map("n", "<Esc>", "<cmd>close<CR>", o)
    Keymaps.map("n", "<CR>", function()
      local chosen = {}
      for i, it in ipairs(items) do if on[i] then chosen[#chosen + 1] = it end end
      if #chosen == 0 then return notify("Nothing ticked: Space ticks an item, a ticks all.", vim.log.levels.WARN) end
      vim.api.nvim_win_close(win, true)
      apply_updates(chosen, "selected")
    end, o)
  end

  -- cmd.args is the whole argument text ("" when none was given).
  sub("update-unsafe", function(cmd)
    if LC.has_candidate() then
      return notify("A candidate is being tried: :Longhand pin keeps it, :Longhand rollback drops it.", vim.log.levels.WARN)
    end
    local arg = cmd.args ~= "" and cmd.args or nil
    if arg and arg ~= "--all" then
      -- One Neovim release, nothing else.
      local ok, err = pcall(function()
        local tags = release_tags()
        if not vim.tbl_contains(tags, arg) then
          -- An older Neovim needs an older init.lua too: a release of Longhand made for it.
          local v = LC.parse_tag(arg)
          if v and v[1] == 0 and v[2] < 13 then
            return notify(("Neovim %s needs an older Longhand: :Longhand update vX.Y.Z"):format(arg),
              vim.log.levels.WARN)
          end
          LC.fail(arg .. " is not a Neovim release")
        end
        local cur, new = LC.parse_tag(LOCK.neovim), LC.parse_tag(arg)
        if cur and (cur[1] ~= new[1] or cur[2] ~= new[2]) and not LC.ask(
          ("The LOCK's plugins were proven on Neovim %s. Switch to %s anyway?\n(:Longhand switch goes back to a proven generation.)")
            :format(LOCK.neovim, arg), false) then
          return
        end
        apply_updates({ { kind = "neovim", name = "Neovim", tag = arg } }, "neovim")
      end)
      if not ok then notify("Update failed: " .. tostring(err), vim.log.levels.ERROR) end
      return
    end
    if not LC.gen_current() then return notify("No generation stored yet; :Longhand pin first.", vim.log.levels.ERROR) end
    notify("Checking for updates …")
    Provision.busy("update", true)
    local ok, err = pcall(check_updates, function(items, problems)
      Provision.busy("update", false)
      -- The check is over: clear its "Checking for updates …" line. A message
      -- stays on the command line until another replaces it, and the checklist
      -- window does not. Scheduled, so it runs after notify's own scheduled
      -- output; warnings below are scheduled later still, so they stay visible.
      vim.schedule(function() vim.cmd.echo('""') end)
      if #problems > 0 then notify("Some checks failed: " .. table.concat(problems, "; "), vim.log.levels.WARN) end
      if #items == 0 then return notify("Everything is up to date.") end
      if arg == "--all" then return apply_updates(items, "all") end
      if HEADLESS then
        -- No window to choose in: list what is newer, and how to take it.
        for _, it in ipairs(items) do print(("  %-28s %s"):format(it.name, it.detail)) end
        return print(":Longhand update-unsafe --all takes all of these.")
      end
      choose_updates(items)
    end)
    if not ok then Provision.busy("update", false); notify("Update failed: " .. tostring(err), vim.log.levels.ERROR) end
  end, {
    nargs = "?", usage = "[--all | vX.Y.Z]",
    desc = "Try upstream's newest Neovim and plugins (unproven) as a candidate: choose, --all, or one Neovim version",
    -- <Tab> offers only --all: the Neovim releases need the network, and
    -- completion would freeze the editor while asking for them.
    complete = function() return { "--all" } end,
  })

  -- The menu of :Longhand update (SETTINGS.update_menu): "Update to: newest ▾".
  -- It opens at once and never waits. The releases are listed in the
  -- background (LC.ls_remote) while it shows "newest"; Enter needs no list
  -- for that, as the update finds the newest itself. Tab, <Down> or a click
  -- on the line opens the list (newest first); Enter or a click picks one,
  -- Tab or Esc closes the list. q, a click outside, or moving to another
  -- window closes the menu at any time (Esc too, once the list is closed),
  -- back to the window it was opened from, and stops the listing.
  local function update_menu(start)
    local api = vim.api
    local from = api.nvim_get_current_win()
    local have = LOCK.release and ("v" .. LOCK.release)
    local tags, err, chosen = nil, nil, nil   -- tags: newest first, once listed
    local width = math.min(48, vim.o.columns - 4)
    local row, col = math.max(0, math.floor(vim.o.lines / 3) - 2), math.floor((vim.o.columns - width) / 2)
    local closed, stop, group, list_win = false, function() end, nil, nil

    local function scratch(lines)
      local b = api.nvim_create_buf(false, true)
      vim.bo[b].bufhidden = "wipe"
      api.nvim_buf_set_lines(b, 0, -1, false, lines)
      vim.bo[b].modifiable = false
      return b
    end
    local function fill(b, lines)
      vim.bo[b].modifiable = true
      api.nvim_buf_set_lines(b, 0, -1, false, lines)
      vim.bo[b].modifiable = false
    end
    local function label(tag)
      local notes = {}
      if tags and tag == tags[1] then notes[#notes + 1] = "newest" end
      if tag == have then notes[#notes + 1] = "you have" end
      return #notes == 0 and tag or ("%s (%s)"):format(tag, table.concat(notes, ", "))
    end
    -- " Update to: " and a field: the release, then ▾ at the right end. The
    -- field is drawn as a menu's selection, so it reads as one to open.
    local prompt = " Update to: "
    local function head_line()
      local shown = chosen or (tags and tags[1])
      local text = prompt .. (shown and label(shown) or "newest")
      return text .. (" "):rep(math.max(1, width - vim.fn.strdisplaywidth(text) - 2)) .. "▾ "
    end
    local field = api.nvim_create_namespace("longhand_update_menu")
    local function draw_head(b)
      api.nvim_buf_clear_namespace(b, field, 0, -1)
      fill(b, { head_line() })
      api.nvim_buf_set_extmark(b, field, 0, #prompt, { end_row = 0, end_col = #head_line(), hl_group = "LonghandMenuSel" })
    end
    local function list_lines()
      if err then return { " Cannot list the releases:", " " .. LC.cause(err) } end
      if not tags then return { " Looking for releases …" } end
      local lines = {}
      for i, tag in ipairs(tags) do lines[i] = " " .. label(tag) end
      return lines
    end

    local head_buf = scratch({})
    draw_head(head_buf)
    local head = api.nvim_open_win(head_buf, true, {
      relative = "editor", row = row, col = col, width = width, height = 1, style = "minimal",
      border = "rounded", title = " Longhand update ", title_pos = "center",
      footer = " Enter: update · Tab: releases · Esc: cancel ", footer_pos = "center",
    })
    api.nvim_win_set_cursor(head, { 1, #prompt })   -- on the field

    local function close()
      if closed then return end
      closed = true
      stop()
      pcall(api.nvim_del_augroup_by_id, group)
      if list_win and api.nvim_win_is_valid(list_win) then pcall(api.nvim_win_close, list_win, true) end
      if api.nvim_win_is_valid(head) then pcall(api.nvim_win_close, head, true) end
      if api.nvim_win_is_valid(from) then pcall(api.nvim_set_current_win, from) end
    end
    local click   -- below: a click on the list or on the line
    local function list_open() return list_win ~= nil and api.nvim_win_is_valid(list_win) end
    local function close_list(pick)
      if not list_open() then return end
      if pick and tags then chosen = tags[api.nvim_win_get_cursor(list_win)[1]] end
      api.nvim_set_current_win(head)
      pcall(api.nvim_win_close, list_win, true)
      list_win = nil
      draw_head(head_buf)
      api.nvim_win_set_cursor(head, { 1, #prompt })
    end
    local function show_list()
      local lines = list_lines()
      local height = math.max(1, math.min(#lines, 10, vim.o.lines - row - 6))
      if list_open() then
        fill(api.nvim_win_get_buf(list_win), lines)
        api.nvim_win_set_height(list_win, height)
      else
        list_win = api.nvim_open_win(scratch(lines), true, {
          relative = "editor", row = row + 3, col = col, width = width, height = height,
          style = "minimal", border = "rounded",
        })
        vim.wo[list_win].winhighlight = "CursorLine:LonghandMenuSel"   -- see Habits
        for _, o in ipairs({ "wrap", "linebreak", "breakindent" }) do vim.wo[list_win][o] = true end   -- a long error
        local function map(lhs, fn) vim.keymap.set("n", lhs, fn, { buf = api.nvim_win_get_buf(list_win), nowait = true }) end
        map("<CR>", function() close_list(true) end)
        for _, lhs in ipairs({ "<Tab>", "<Esc>" }) do map(lhs, function() close_list(false) end) end
        map("q", close)
        map("<LeftMouse>", click)
      end
      vim.wo[list_win].cursorline = tags ~= nil   -- a line to pick, not an error or a wait
      if err then api.nvim_win_set_height(list_win, math.min(api.nvim_win_text_height(list_win, {}).all, 10)) end
      local at = tags and vim.fn.index(tags, chosen or tags[1]) + 1 or 1
      api.nvim_win_set_cursor(list_win, { math.max(1, at), 0 })
    end
    -- A click: on a release picks it, on the line opens or closes the list,
    -- anywhere else closes the menu.
    function click()
      local m = vim.fn.getmousepos()
      if list_open() and m.winid == list_win then
        if m.line > 0 then api.nvim_win_set_cursor(list_win, { m.line, 0 }) end
        close_list(m.line > 0)
      elseif m.winid == head then
        if list_open() then close_list(false) else show_list() end
      else
        close()
      end
    end

    local function hmap(lhs, fn) vim.keymap.set("n", lhs, fn, { buf = head_buf, nowait = true }) end
    hmap("<CR>", function()
      local tag = chosen
      close()
      start(tag or "")
    end)
    for _, lhs in ipairs({ "<Tab>", "<Down>" }) do hmap(lhs, show_list) end
    for _, lhs in ipairs({ "<Esc>", "q" }) do hmap(lhs, close) end
    hmap("<LeftMouse>", click)
    group = api.nvim_create_augroup("longhand_update_menu", { clear = true })
    -- Moving to another window (Ctrl+W, a command) closes the menu. Checked
    -- after the move: opening the list is a move too, into a window of ours.
    api.nvim_create_autocmd("WinEnter", { group = group, callback = function()
      vim.schedule(function()
        local w = api.nvim_get_current_win()
        if w ~= head and w ~= list_win then close() end
      end)
    end })

    local ok, s = pcall(LC.ls_remote, SETTINGS.github .. "/" .. SETTINGS.repo, function(out, e)
      vim.schedule(function()
        if closed then return end
        if out then
          tags = vim.fn.reverse(LC.version_tags(out))
          if #tags == 0 then tags, err = nil, SETTINGS.repo .. " has not published a release yet" end
        else
          err = e
        end
        draw_head(head_buf)
        if list_open() then show_list() end
      end)
    end)
    if ok then stop = s else err = tostring(s) end
  end

  -- :Longhand update [vX.Y.Z] — move to a published release of Longhand (the newest,
  -- or the one named) as a candidate. A release is one init.lua whose Neovim
  -- and plugins were proven together; your own changes to init.lua are
  -- merged into it. If they cannot be, you are asked before the release
  -- replaces them. Then: restart, try it, :Longhand diff, and :Longhand pin or
  -- :Longhand rollback, as with any candidate.
  -- The work is the terminal command `init.lua update` (LC.update, section 3),
  -- run by Longhand's own Neovim in a floating terminal: it reaches the
  -- network, and there the editor never freezes, every step is shown, Ctrl+C
  -- undoes everything, and the last lines (an error included) stay until a
  -- key is pressed. The command line gets one line at the end. There is no
  -- <Tab> completion: the list of releases needs the network, and completion
  -- would freeze the editor while asking for it. Without a release named,
  -- the menu above comes first (SETTINGS.update_menu) and lists them.
  sub("update", function(cmd)
    local state, why = LC.generation_state()
    if state == "candidate" then
      return notify("A candidate is being tried: :Longhand pin keeps it, :Longhand rollback drops it.", vim.log.levels.WARN)
    elseif state ~= "pinned" then
      -- The merge starts from a pinned state, so that :Longhand rollback can return
      -- to exactly what is running now.
      return notify(("Unpinned changes (%s): :Longhand pin or :Longhand rollback first."):format(table.concat(why, "; ")), vim.log.levels.WARN)
    end
    local function start(version)
      -- --log: the script writes its lines to a file as well, whole (the
      -- terminal wraps long ones). Once its window is closed, the message
      -- repeats from there what it said last.
      local log = vim.fn.tempname()
      local args = { LC.current_exe(), "-l", FILE.init, "update" }
      if version ~= "" then args[#args + 1] = version end
      vim.list_extend(args, { "--log", log })
      local function done(code)
        local last, err   -- the last line it said ("==> ", "!!  "); its error ("xx  " and the lines after it)
        for line in (Fs.read_file(log) or ""):gmatch("[^\n]+") do
          local mark, text = line:sub(1, 4), line:sub(5)
          if mark == "xx  " then err = text
          elseif mark == "==> " or mark == "!!  " then last = text
          elseif err then err = err .. "\n" .. line end
        end
        os.remove(log)
        local cand = LC.candidate()
        if code == 0 and cand and cand.scope == "release" then
          return ("Release %s is ready: restart Neovim to try it, then :Longhand pin."):format(cand.to)   -- fits 80 columns
        elseif code == 0 then
          return "Longhand update: " .. (last or "nothing changed.")   -- "Already on release 2.0.0." or "Nothing changed."
        end
        -- Stopped by an error or Ctrl+C: the undo's verdict, if it had something to put back.
        local undone = last and last:match("^Rolled back.*") or nil
        undone = undone and " " .. undone or ""
        if not err then return "Longhand update cancelled." .. undone, vim.log.levels.WARN end
        -- In one line: a longer message would stop at "Press ENTER".
        local said, cause = "Longhand update failed: ", LC.cause(err)
        local room = vim.v.echospace - vim.fn.strdisplaywidth(said .. undone)
        if not HEADLESS and vim.fn.strdisplaywidth(cause) > room then
          repeat cause = vim.fn.strcharpart(cause, 0, vim.fn.strcharlen(cause) - 1)
          until cause == "" or vim.fn.strdisplaywidth(cause) < room
          cause = cause .. "…"
        end
        return said .. cause .. undone, vim.log.levels.WARN
      end
      if HEADLESS then
        local r = Proc.run(args, { text = true })
        io.stdout:write(r.stdout or "", r.stderr or "")
        return notify(done(r.code))
      end
      Provision.float_term(args, "Longhand update", done, nil, SETTINGS.update_clock and "Ctrl+C: cancel and undo" or nil)
    end
    if cmd.args == "" and SETTINGS.update_menu and not HEADLESS then return update_menu(start) end
    start(cmd.args)
  end, { nargs = "?", usage = "[vX.Y.Z]", desc = "Move to a published release of Longhand (newest, or vX.Y.Z) as a candidate" })

  -- :Longhand pin — the live state is proven: write it into init.lua and store it.
  sub("pin", function()
    local cand = LC.candidate()
    if cand and cand.new and LC.running_tag() ~= cand.new then
      return notify(("Restart Neovim first: the candidate (%s) is not the one running."):format(cand.new), vim.log.levels.WARN)
    end
    -- A release candidate replaced init.lua itself; this session must be one
    -- started from that file (its LOCK.release), or it would pin old specs.
    if cand and cand.scope == "release" and LOCK.release ~= cand.to then
      return notify(("Restart Neovim first: release %s is in place but not yet running."):format(cand.to), vim.log.levels.WARN)
    end
    -- Pinned now, the old release's plugins would go into the new LOCK.
    local due = LC.sync_due()
    if due > 0 then
      return notify(("%d plugin(s) are not at the LOCK yet: :Longhand sync first."):format(due), vim.log.levels.WARN)
    end
    local state = LC.generation_state()
    if state == "pinned" then return notify("Nothing new to pin: the live state is generation " .. LC.gen_current() .. ".") end
    local ok, name, _, tidied = pcall(LC.pin)
    if not ok then return notify("Pin failed: " .. tostring(name), vim.log.levels.ERROR) end
    -- One line in 80 columns: the name carries the Neovim version, and
    -- :Longhand doctor the plugin count.
    notify(("Pinned %s.%s"):format(name, tidied and " " .. tidied or ""))
  end, { desc = "Record the live state as a new generation" })

  -- :Longhand rollback — drop the candidate (or unpinned changes): back to the
  -- generation in effect.
  sub("rollback", function()
    local target, is_candidate = LC.rollback_target()
    if not target then return notify("No generation stored yet.", vim.log.levels.WARN) end
    if not is_candidate and LC.generation_state() == "pinned" then
      return notify("Nothing to roll back: the live state is generation " .. target .. ".")
    end
    go_to_generation(target, "rollback")
  end, { desc = "Return to the generation in effect" })

  -- :Longhand switch <generation> — move to any stored (proven) generation.
  sub("switch", function(cmd)
    local name = cmd.args
    if not vim.tbl_contains(LC.gen_list(), name) then
      return notify("No such generation: " .. name .. " (Tab lists them)", vim.log.levels.WARN)
    end
    go_to_generation(name, "switch")
  end, {
    nargs = 1, usage = "<generation>", desc = "Switch to a stored generation",   -- exactly one argument
    complete = function() return vim.fn.reverse(LC.gen_list()) end,
  })

  -- :Longhand export [dir] [--history] — hand the generation in effect to another
  -- machine. Only pinned states leave: candidates and unpinned edits never do.
  sub("export", function(cmd)
    local with_history, dir = false, nil
    for _, a in ipairs(cmd.fargs) do
      if a == "--history" then with_history = true else dir = a end
    end
    dir = vim.fs.normalize(vim.fn.fnamemodify(dir or vim.fn.getcwd(), ":p"))
    local gen = LC.gen_current()
    if not gen then return notify("Nothing pinned yet: run :Longhand pin first.", vim.log.levels.WARN) end
    local state, why = LC.generation_state()
    if state ~= "pinned" then
      notify(("The live state is %s (%s). Exporting the pinned generation %s; :Longhand pin first to include the changes.")
        :format(state, table.concat(why, "; "), gen), vim.log.levels.WARN)
    end
    local dest = joinpath(dir, "init.lua")
    local existing = Fs.read_file(dest)
    if existing and Fs.norm(existing) ~= LC.gen_text(gen) and not LC.ask(dest .. " exists. Overwrite it?", false) then return end
    local scripts = LC.export(dir, gen, with_history)
    local how = #scripts > 0 and ("sh %s (Windows: install.ps1)"):format(joinpath(dir, "install.sh"))
      or ("nvim -l %s install"):format(dest)
    notify(("Exported generation %s to %s%s. On the other machine: %s"):format(
      gen, dest, with_history and " (with history)" or "", how))
  end, { nargs = "*", complete = "dir", usage = "[directory]", desc = "Export the generation in effect" })

  -- ---------------------------------------------------------------------------
  -- 14b. :Longhand add owner/repo — declare a new plugin without hand-editing
  -- ---------------------------------------------------------------------------
  -- Step by step:
  --   1. checks the name, and that the plugin is not declared already;
  --   2. asks git whether the repository exists (in the background, so the
  --      editor stays usable while the network answers);
  --   3. writes a spec between the @@PLUGINS markers in init.lua (section 12);
  --   4. installs it with a separate headless Neovim, because lazy.nvim reads
  --      its specs once at start-up and cannot add one to a running session;
  --   5. opens init.lua at the new spec, so you can configure it there.
  -- The plugin is NOT locked yet: try it after a restart, then :Longhand pin records
  -- its commit in the LOCK (or :Longhand rollback removes it again). Removing a plugin
  -- needs no command: delete its spec, restart, and :Longhand pin.
  local PLUGINS_END = "-- @@PLUGINS END"

  -- "owner/repo" or a git URL  →  spec source, lazy's plugin name, URL for git.
  local function plugin_source(arg)
    local gh = arg:match("^https?://github%.com/([%w._-]+/[%w._-]+)")   -- a GitHub page URL
    local short = gh or arg:match("^([%w._-]+/[%w._-]+)$")
    if short then
      short = short:gsub("%.git$", "")
      -- lazy.nvim names a plugin after the last part of its source.
      return ('"%s"'):format(short), short:match("[^/]+$"), SETTINGS.github .. "/" .. short .. ".git"
    end
    if arg:match("^%a[%w+.-]*://") or arg:match("^git@") then   -- any other git URL
      local name = arg:gsub("/+$", ""):match("[^/:]+$"):gsub("%.git$", "")
      return ('url = "%s"'):format(arg), name, arg
    end
  end

  -- Run a command; call back on the main loop (headless: wait first). Section 2.
  local run_then = Proc.run_then

  local function add_plugin(arg)
    local source, name, url = plugin_source(arg)
    if not source then
      return notify("Usage: :Longhand add owner/repo   (or a git URL)", vim.log.levels.WARN)
    end
    local ok_cfg, cfg = pcall(require, "lazy.core.config")
    if ok_cfg and (cfg.plugins[name] or cfg.spec.disabled[name]) then
      return notify(name .. " is already declared in init.lua.", vim.log.levels.WARN)
    end
    -- Never overwrite edits you have not saved: bufnr(path) is -1 when the file
    -- is not open; vim.bo[buf].modified is the buffer's 'modified' flag.
    local function unsaved()
      local buf = vim.fn.bufnr(FILE.init)
      return buf ~= -1 and vim.bo[buf].modified
    end
    local UNSAVED = "init.lua has unsaved changes in a buffer: write or discard them first."
    local NO_MARKER = "init.lua has no " .. PLUGINS_END .. " marker (section 12); add the spec by hand."
    -- Checked now, so a mistake shows at once rather than after the network;
    -- checked again below, against the file as it is when it is written.
    if unsaved() then return notify(UNSAVED, vim.log.levels.WARN) end
    if not Source.span(Fs.read_file(FILE.init) or "", "PLUGINS") then
      return notify(NO_MARKER, vim.log.levels.ERROR)
    end

    notify("Checking " .. url .. " …")
    -- ls-remote asks the server for its refs without cloning. GIT_TERMINAL_PROMPT=0:
    -- a private or mistyped repository fails at once instead of asking for a password.
    run_then({ "git", "ls-remote", "--exit-code", url, "HEAD" },
      { text = true, timeout = 30000, env = { GIT_TERMINAL_PROMPT = "0" } }, function(r)
      if r.code ~= 0 then
        return notify(("%s is not a reachable git repository: %s"):format(url, vim.trim(r.stderr or "")), vim.log.levels.ERROR)
      end
      local spec = {
        "",
        ("  -- %s — added by :Longhand add on %s. Try it, then :Longhand pin locks its commit."):format(arg, os.date("%Y-%m-%d")),
        "  {",
        ("    %s,"):format(source),
        "    -- Most Lua plugins need their setup() called: uncomment opts (lazy.nvim",
        "    -- then calls require(\"<main module>\").setup(opts)). Options: its README,",
        ("    -- or :help %s once installed."):format((name:gsub("%.n?vim$", ""):gsub("^n?vim%-", ""))),
        "    -- opts = {},",
        "  },",
      }
      -- init.lua may have changed while ls-remote ran (saved from a buffer,
      -- :Longhand pin): the spec goes into the file as it is now, read again
      -- here, never into the copy read before the wait.
      if unsaved() then return notify(UNSAVED, vim.log.levels.WARN) end
      local line, problem
      local ok, err = pcall(Source.edit_init, function(text)
        local _, at = Source.span(text, "PLUGINS")   -- the newline before the END line
        if not at then problem = NO_MARKER; return end
        if text:find(source, 1, true) then problem = name .. " is already declared in init.lua."; return end
        -- Line of the new spec's "{", for the cursor: count the newlines before it.
        line = select(2, text:sub(1, at):gsub("\n", "")) + 2
        -- Insert before the line holding the end marker (at points at its newline).
        return text:sub(1, at) .. table.concat(spec, "\n"):sub(2) .. "\n" .. text:sub(at + 1)
      end)
      if not ok then return notify("Could not write init.lua: " .. tostring(err), vim.log.levels.ERROR) end
      if problem then return notify(problem, vim.log.levels.WARN) end
      LC.history("add", name)

      -- A fresh headless Neovim reads the new spec; "Lazy! install" (! = wait
      -- until done) clones what is missing. v:progpath is this Neovim's binary.
      local cmd = { vim.v.progpath, "--headless", "+Lazy! install", "+qa" }
      local origin = vim.api.nvim_get_current_win()   -- init.lua opens here, not in the float
      local function done(code)
        if code ~= 0 then
          return "Installing " .. name .. " failed; restart Neovim and lazy.nvim retries.", vim.log.levels.WARN
        end
        if not HEADLESS and vim.api.nvim_win_is_valid(origin) then
          -- bang = true: reload from disk (the buffer, if open, has no unsaved
          -- changes: checked above), then put the cursor on the new spec.
          vim.api.nvim_win_call(origin, function()
            vim.cmd.edit({ args = { vim.fn.fnameescape(FILE.init) }, bang = true })
            pcall(vim.api.nvim_win_set_cursor, 0, { line, 0 })
          end)
        end
        return ("%s installed. Restart Neovim to load it; :Longhand pin locks it, :Longhand rollback removes it."):format(name)
      end
      if HEADLESS then return notify(done(Proc.run(cmd).code)) end
      Provision.float_term(cmd, "Longhand add → " .. name, done)
    end)
  end

  sub("add", function(cmd) add_plugin(cmd.args) end, {
    nargs = 1, usage = "owner/repo | <git URL>", desc = "Declare and install a new plugin (owner/repo or a git URL)",
  })

  -- :Longhand agent — choose the agent <leader>aa runs outside tmux (11a).
  sub("agent", function()
    if not Agent.choose_agent then
      return notify("The agent keys are off (agent = false in SETTINGS).", vim.log.levels.INFO)
    end
    Agent.choose_agent()
  end, { desc = "Choose the AI agent " .. Keys.keytext("agent.terminal") .. " runs outside tmux" })

  -- ---------------------------------------------------------------------------
  -- 14c. :Longhand doctor — what is present, where it came from, and what is missing
  -- ---------------------------------------------------------------------------
  local function source_of(bin)
    local path = vim.fn.exepath(bin)
    if path == "" then return nil end
    path = vim.fs.normalize(path)
    if path:find(vim.fs.normalize(joinpath(DIR.data, "mason")), 1, true) then return "mason" end
    if path:find(vim.fs.normalize(DIR.home), 1, true) then return "sandbox" end
    return "system"
  end

  -- Show a report (a list of lines) in a centred floating window; q closes it.
  -- Without a UI (--headless) the lines are printed instead.
  local function show_report(title, L)
    if HEADLESS then print(table.concat(L, "\n")); return end
    -- A scratch buffer (not listed, never saved); bufhidden = "wipe" deletes it
    -- as soon as its window closes.
    local buf = vim.api.nvim_create_buf(false, true)
    -- An entry may hold several lines (a tool's error output, say), but a
    -- buffer line cannot hold a line break: split them, and drop a final one.
    local lines = {}
    for _, entry in ipairs(L) do
      vim.list_extend(lines, vim.split((entry:gsub("\r?\n$", "")), "\r?\n"))
    end
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.bo[buf].bufhidden = "wipe"
    local w = math.min(vim.o.columns - 4, 120)
    local h = math.min(vim.o.lines - 4, #lines)
    local win = vim.api.nvim_open_win(buf, true, {
      relative = "editor", width = w, height = h, border = "rounded",
      row = math.floor((vim.o.lines - h) / 2), col = math.floor((vim.o.columns - w) / 2),
      title = " " .. title .. " ", title_pos = "center",
    })
    -- A floating window inherits the editor's line numbers; a report has none.
    vim.wo[win].number, vim.wo[win].relativenumber = false, false
    -- q closes the window; buf = buf keeps this mapping inside it, nowait
    -- answers at once even if longer mappings start with q.
    Keymaps.map("n", "q", "<cmd>close<CR>", { buf = buf, nowait = true })
  end

  sub("doctor", function()
    local L = {}
    local function add(s) L[#L + 1] = s end
    local function mark(ok) return ok and "✓" or "✗" end
    add(("Longhand %s doctor — Neovim %s · %s/%s · %s"):format(LOCK.release or "(no release)", LC.running_tag(), OS, Platform.ARCH, vim.v.progpath))
    add("")
    local state, why = LC.generation_state()
    add("Generation")
    add(("  state      %s"):format(({ pinned = "pinned ✓", modified = "unpinned changes", candidate = "candidate" })[state]))
    for _, w in ipairs(why) do add("             · " .. w) end
    if state ~= "pinned" then add("             :Longhand diff lists the changes") end
    add(("  in effect  %s  (:Longhand switch)"):format(LC.gen_current() or "none"))
    local gens, bytes, set_aside = LC.gen_list(), 0, #LC.set_aside()
    for _, name in ipairs(gens) do bytes = bytes + ((uv.fs_stat(LC.gen_path(name)) or {}).size or 0) end
    add(("  stored     %d generations, %.1f MB%s · keep %s"):format(#gens, bytes / 1048576,
      set_aside > 0 and (" · %d set aside"):format(set_aside) or "", LC.KEEP or "all"))
    add(("  LOCK       Neovim %s · %d plugins · pinned %s"):format(
      LOCK.neovim, vim.tbl_count(LOCK.plugins), LOCK.pinned ~= "" and LOCK.pinned or "never"))
    local hist = Platform.read_records("history.tsv")
    if #hist > 0 then
      add("  history")
      for i = math.max(1, #hist - 4), #hist do add(("    %s  %-8s %s"):format(hist[i][1], hist[i][2], hist[i][3] or "")) end
    end
    add("")
    -- Inside tmux, colours reach the terminal only as well as tmux passes them
    -- on: without the RGB feature it reduces them to 256 (Solarized's
    -- background turns grey). Without focus events Neovim cannot tell when
    -- you come back to its pane, and the review view (<leader>gd) is not
    -- refreshed then.
    if vim.env.TMUX then
      local function tmux(...)
        local r = Proc.run({ "tmux", ... }, { text = true, timeout = 2000 })
        return r.code == 0 and vim.trim(r.stdout or "") or nil
      end
      local features = tmux("display", "-p", "#{client_termfeatures}")
      local focus = tmux("show", "-gv", "focus-events")
      add("Terminal (tmux)")
      if features and features:find("RGB", 1, true) then
        add("  colours    24-bit ✓")
      else
        add("  colours    ✗ tmux reduces them to 256. Add to ~/.tmux.conf:")
        add('               set -g default-terminal "tmux-256color"')
        add('               set -as terminal-features ",*:RGB"')
        add("             then restart tmux (tmux kill-server).")
      end
      add(("  focus      %s"):format(focus == "on" and "focus events ✓"
        or ("✗ add `set -g focus-events on` to ~/.tmux.conf (to refresh %s on return)"):format(Keys.keytext("git.review"))))
      add("")
    end
    if SETTINGS.keymap and KEYS.scheme then
      add(("Keymap scheme   %s   (%s)"):format(KEYS.scheme.name, KEYS.scheme.source))
      add("")
    end
    -- Your keys (SETTINGS.keys) and what is wrong with them; shown only when
    -- there is something to show.
    if next(SETTINGS.keys) or #Keys.KEY_PROBLEMS > 0 then
      add("Keys   (SETTINGS.keys)")
      local ids = vim.tbl_keys(SETTINGS.keys)
      table.sort(ids)
      for _, id in ipairs(ids) do
        if Keys.ACTION[id] then
          local now = vim.tbl_map(Keys.typed, Keys.keys_of(id))
          local was = vim.tbl_map(Keys.typed, Keys.as_list(Keys.ACTION[id][3]))
          add(("  %-22s %s   (default %s)"):format(id, #now > 0 and table.concat(now, " ") or "no key",
            table.concat(was, " ")))
        end
      end
      for _, problem in ipairs(Keys.KEY_PROBLEMS) do add("  ! " .. problem) end
      add("")
    end
    add("Where Longhand lives, and what it set aside")
    for _, k in ipairs({ "config", "data", "state", "cache" }) do
      local orig = DIR[k] .. "-orig"
      local kept = (uv.fs_lstat(orig) ~= nil) and ("   previous: " .. orig) or ""
      add(("  %-6s %s%s"):format(k, DIR[k], kept))
    end
    add(("  neovim %s"):format(Fs.lexists(DIR.opt) and joinpath(DIR.opt, "current") or "(not installed by Longhand)"))
    if uv.fs_stat(DIR.config .. "-orig") then add("  Your previous configuration runs with:  NVIM_APPNAME=nvim-orig nvim") end
    add("  Stock Neovim without any configuration:  nvim --clean")
    if uv.fs_stat(DIR.trash) then add("  State kept from an earlier uninstall: " .. DIR.trash) end
    add("")
    add("Core tools")
    for _, key in ipairs({ "git", "curl", "cc", "unzip" }) do
      local d = Provision.SYSDEPS[key]
      local cmd = not d:ok() and Provision.sysdep_command(d)
      add(("  %s %-10s %s"):format(mark(d:ok()), key, cmd and ("→ " .. cmd) or ""))
    end
    for _, b in ipairs({ "rg", "fd", "fzf", "tree-sitter" }) do
      local s = source_of(b)
      add(("  %s %-10s %s"):format(mark(s), b, s or "(fetched automatically when needed)"))
    end
    add("")
    add("Runtimes")
    local node = Provision.cmd_major_version({ "node", "--version" }, "^v(%d+)")
    add(("  %s node       %s"):format(mark(node and node >= 18), node and ("v" .. node .. " · " .. source_of("node"))
      or "(portable LTS fetched on first web/JS file)"))
    local jhome = Provision.jdk_home_from(Provision.JDK_DIR)
    local jsys = Provision.java_major("java")
    add(("  %s jdk 21+    %s"):format(mark(jhome or (jsys or 0) >= 21),
      jhome and ("sandbox · " .. jhome) or (jsys and ("system java " .. jsys) or "(portable JDK fetched on first .java)")))
    local py = Provision.python_cmd()
    add(("  %s python     %s"):format(mark(py), py or "not found — needed by Python, Java and clang-format tooling"))
    for _, b in ipairs({ "go", "cargo", "php" }) do
      add(("  %s %-10s %s"):format(mark(exe(b)), b, exe(b) and source_of(b) or "not found (only needed for that language)"))
    end
    add("")
    -- Language tools are not pinned, so their installed versions are listed
    -- here: what to report when a server or formatter misbehaves.
    add("Languages   (tool: source, version)")
    local ids = vim.tbl_keys(Languages.LANGS)
    table.sort(ids)
    local have_ts = Provision.ts_installed()
    local versions = installed_tools() or {}
    for _, id in ipairs(ids) do
      local lang = Languages.LANGS[id]
      local parts = {}
      local ts_ok = true
      for _, l in ipairs(lang.ts) do if not have_ts[l] then ts_ok = false end end
      parts[#parts + 1] = "parser " .. mark(ts_ok)
      for _, t in ipairs(lang.tools) do
        local s = source_of(t.bin)
        local v = s == "mason" and t.mason and versions[t.mason]
        parts[#parts + 1] = ("%s %s%s"):format(t.bin, mark(s), s and ("(" .. s .. (v and (" " .. v) or "") .. ")") or "")
      end
      if lang.dap then parts[#parts + 1] = "debug:" .. lang.dap end
      add(("  %-22s %s"):format(lang.label, table.concat(parts, "  ")))
      -- A reason can run over several lines (a tool's error output, say):
      -- indent the lines after the first under its text.
      for _, problem in ipairs((Provision.P.lang[id] or {}).problems or {}) do
        add("      ! " .. (problem:gsub("[\r\n]+$", ""):gsub("\r?\n", "\n        ")))
      end
      if id == "vhdl" and Provision.P.lang[id] and exe("vhdl_ls") and #vim.lsp.get_clients({ name = "vhdl_ls" }) == 0 then
        add("      ! vhdl_ls has not started: it needs a vhdl_ls.toml in the project's root folder, naming the")
        add("        libraries and their files. Highlighting and formatting work without it.")
      end
      if id == "c" and exe("clangd") then
        local r = Proc.run({ "clangd", "--version" }, { text = true })
        local major = Lsp.CLANGD.too_old(r.stdout)
        if major then
          add(("      ! clangd %d (%s) is older than %d and has known problems, such as wrong #include fixes.")
            :format(major, source_of("clangd"), Lsp.CLANGD.min))
          add("        Remove it (sudo apt remove clangd, or your system's way) and reopen Nvim: Longhand")
          add("        then installs a current clangd through Mason. Or install clangd 20+ from apt.llvm.org.")
        end
      end
    end
    add("")
    local links = Platform.read_records("clangd-links.tsv")
    add(("clangd index links: %d (each <project>/.cache → %s)"):format(#links, DIR.clangd))
    local pkgs = Platform.read_records("system-packages.tsv")
    if #pkgs > 0 then
      add("System packages installed through Longhand (kept on uninstall):")
      for _, p in ipairs(pkgs) do add("  " .. p[2] .. "   (" .. p[3] .. ")") end
    end
    add("")
    add("Missing pieces install themselves when a file of that language is opened;")
    add(":Longhand install <lang> (or all) does it now.  q closes this window.")
    show_report("Longhand doctor", L)
  end, { desc = "Report what the IDE has, lacks, and where things came from" })

  -- :Longhand diff — what the live state changes against the generation in effect
  -- (its LOCK and its init.lua): the Neovim release, each plugin's commits with
  -- their subjects, and the text of init.lua. It answers "what did this update bring?" before :Longhand pin or
  -- :Longhand rollback, and does the same for unpinned changes made by hand.
  -- Commit subjects come from the plugins' local git history (an update has
  -- already fetched them), so no network is needed.
  sub("diff", function()
    local state = LC.generation_state()   -- also refreshes lazy.nvim's lockfile
    local gen = LC.gen_current()
    local cand = LC.candidate()
    -- Compare with the LOCK of the generation in effect. That is the LOCK this
    -- session loaded, except while a release is tried: then init.lua, LOCK
    -- included, is already the new one. (This local hides the global LOCK
    -- for the rest of the function.)
    local LOCK = gen and LC.lock_from_text(LC.gen_text(gen)) or LOCK
    local L, changes = {}, 0
    local function add(s) L[#L + 1] = s end
    local short = function(c) return c and c:sub(1, 7) or "?" end
    add(("Changes against generation %s  (state: %s)"):format(gen or "none",
      ({ pinned = "pinned", modified = "unpinned changes", candidate = "candidate" })[state]))
    add("")

    if cand and cand.scope == "release" then
      add(("Longhand  release %s → %s"):format(cand.from or "unknown", cand.to))
      add("")
    end

    -- Neovim: the build in place (a candidate's, once an update has run).
    local tag = LC.current_tag() or LC.running_tag()
    if tag ~= LOCK.neovim then
      changes = changes + 1
      add(("Neovim   %s → %s%s"):format(LOCK.neovim, tag, LC.running_tag() ~= tag and "   (restart to run it)" or ""))
      add("")
    end

    -- Plugins: the LOCK's commits against those checked out now.
    local lf = Fs.json_read(FILE.lockfile) or {}
    local names, seen = {}, {}
    for _, t in ipairs({ LOCK.plugins, lf }) do
      for name in pairs(t) do if not seen[name] then seen[name] = true; names[#names + 1] = name end end
    end
    table.sort(names)
    local block, same = {}, 0
    for _, name in ipairs(names) do
      local old = LOCK.plugins[name] and LOCK.plugins[name].commit
      local new = lf[name] and lf[name].commit
      if old == new then
        same = same + 1
      elseif not old then
        block[#block + 1] = ("  %-24s new, at %s"):format(name, short(new))
      elseif not new then
        block[#block + 1] = ("  %-24s removed (was %s)"):format(name, short(old))
      else
        local what, subjects = LC.plugin_moves(name, old, new)
        block[#block + 1] = ("  %-24s %s → %s   %s"):format(name, short(old), short(new), what)
        for _, s in ipairs(subjects) do block[#block + 1] = "      " .. s end
      end
    end
    local moved = #names - same
    changes = changes + moved
    add(("Plugins  %d changed, %d unchanged"):format(moved, same))
    vim.list_extend(L, block)
    add("")

    -- init.lua itself: edits since the generation was stored (settings, specs
    -- added by :Longhand add, …), as a unified diff with two lines of context.
    local stored = gen and LC.gen_text(gen)
    local text = Fs.norm(Fs.read_file(FILE.init) or "")
    if stored and stored ~= text then
      changes = changes + 1
      local diff = vim.split(vim.text.diff(stored, text, { ctxlen = 2 }), "\n", { trimempty = true })
      if cand and cand.scope == "release" then
        -- A release changes init.lua throughout: count, do not list.
        local plus, minus = 0, 0
        for _, line in ipairs(diff) do
          if line:match("^%+") then plus = plus + 1 elseif line:match("^%-") then minus = minus + 1 end
        end
        add(("init.lua  the release's file: %d lines added, %d removed; %s"):format(plus, minus,
          ({ clean = "you had no changes of your own", merged = "your own changes are merged in",
            replace = "your own changes were replaced (they are in generation " .. tostring(gen) .. ")" })[cand.how] or ""))
      else
        add("init.lua  edited since the generation was stored")
        for _, line in ipairs(diff) do add("  " .. line) end
      end
      add("")
    end

    if changes == 0 then
      L = { ("No changes: the live state matches generation %s."):format(gen or "none") }
    else
      add(":Longhand pin keeps these changes as a new generation; :Longhand rollback drops them.  q closes this window.")
    end
    show_report("Longhand diff", L)
  end, { desc = "Show what the live state changes against the generation in effect" })

  -- :Longhand uninstall — hand over to a Neovim running from a temporary copy. It
  -- waits for this one to exit (nothing can remove the directories it is using),
  -- restores your previous configuration from nvim-orig, undoes the changes made
  -- inside projects, and keeps or deletes Longhand's state.
  sub("uninstall", function()
    if not Fs.lexists(FILE.marker) then
      return notify("Longhand was not installed by its installer here; nothing to uninstall.", vim.log.levels.WARN)
    end
    local msg = {
      "Remove Longhand?", "",
      "Your previous configuration (*-orig directories) comes back, the `nvim` command",
      "is handed back, and clangd's links and .git/info/exclude lines are undone.", "",
      "Longhand's own state — plugins, tools, generations, edit history — can be kept in",
      "  " .. DIR.trash,
      "so that a later install restores it instead of downloading everything again.", "",
      "Neovim quits now; the removal finishes in the background a moment later. Its log:",
      "  " .. joinpath(vim.uv.os_tmpdir(), LC.UNINSTALL_PREFIX .. "*", "uninstall.log"),
    }
    -- confirm(msg, choices, default): a dialog; "&K" makes K the shortcut key.
    -- Returns the number of the choice (3, Cancel, is the default; 0 = Esc).
    local choice = vim.fn.confirm(table.concat(msg, "\n"), "&Keep state in trash\n&Delete everything\n&Cancel", 3)
    if choice ~= 1 and choice ~= 2 then return end
    -- Unsaved changes are settled before anything starts: the uninstaller waits
    -- for this Neovim to exit, so a quit that is cancelled half-way would leave
    -- it waiting, and it would uninstall whenever Neovim is closed later.
    -- getbufinfo({ bufmodified = 1 }) lists buffers with unsaved changes. Only
    -- file buffers count ('buftype' "" or "acwrite"): scratch buffers such as
    -- the start screen are "modified" too, but quitting never asks about them,
    -- and terminal buffers simply end their programs.
    local unsaved = {}
    for _, b in ipairs(vim.fn.getbufinfo({ bufmodified = 1 })) do
      local bt = vim.bo[b.bufnr].buftype
      if bt == "" or bt == "acwrite" then
        unsaved[#unsaved + 1] = b.name ~= "" and vim.fn.fnamemodify(b.name, ":~:.") or "[No Name]"
      end
    end
    if #unsaved > 0 then
      return notify("Write or discard these first, then run :Longhand uninstall again: " .. table.concat(unsaved, ", "),
        vim.log.levels.WARN)
    end
    local ok, err = pcall(LC.uninstall_handoff, choice == 1, true)
    if not ok then return notify("Uninstall could not start: " .. tostring(err), vim.log.levels.ERROR) end
    vim.cmd("qall!")   -- nothing unsaved is left (checked above); ! also ends terminal jobs
  end, { desc = "Remove Longhand and restore the previous Neovim configuration" })

  -- :Longhand and :Project. Without a subcommand (or with an unknown one) they
  -- list theirs. The argument count is checked here, as Neovim would for a
  -- command of its own, so that a subcommand never sees a wrong one.
  local function command(cname, subs, desc)
    local function sub_list()
      local names = vim.tbl_keys(subs)
      table.sort(names)
      local lines = { ("Usage: :%s <subcommand> [arguments]   (<Tab> completes both)"):format(cname) }
      for _, n in ipairs(names) do
        local usage = subs[n].usage   -- padded by display width: "…" is one column, three bytes
        lines[#lines + 1] = ("  %-14s %s%s %s"):format(n, usage,
          (" "):rep(math.max(0, 24 - vim.fn.strdisplaywidth(usage))), subs[n].desc)
      end
      return table.concat(lines, "\n")
    end
    vim.api.nvim_create_user_command(cname, function(cmd)
      local name, rest = cmd.args:match("^%s*(%S+)%s*(.-)%s*$")
      local s = name and subs[name]
      if not s then
        return notify((name and ("Unknown subcommand: " .. name .. "\n") or "") .. sub_list(),
          name and vim.log.levels.WARN or nil)
      end
      local fargs = vim.list_slice(cmd.fargs, 2)
      local n, given = s.nargs, #fargs
      if not ((n == 0 and given == 0) or (n == 1 and given == 1) or (n == "?" and given <= 1) or n == "*") then
        return notify(("Usage: :%s %s %s"):format(cname, name, s.usage), vim.log.levels.WARN)
      end
      s.fn({ args = rest, fargs = fargs })
    end, {
      nargs = "*", desc = desc,
      -- complete(arglead, cmdline, pos): the subcommand names first, then what
      -- that subcommand completes for its own arguments.
      complete = function(arglead, cmdline, pos)
        local words = vim.split(cmdline:sub(1, pos), "%s+", { trimempty = false })
        if #words <= 2 then   -- still typing the subcommand
          local names = vim.tbl_filter(function(n) return vim.startswith(n, arglead) end, vim.tbl_keys(subs))
          table.sort(names)
          return names
        end
        local s = subs[words[2]]
        if not (s and s.complete) then return {} end
        local items = type(s.complete) == "function" and s.complete(arglead, cmdline, pos)
          or vim.fn.getcompletion(arglead, s.complete)
        return vim.tbl_filter(function(i) return vim.startswith(i, arglead) end, items)
      end,
    })
  end
  command("Longhand", SUB, "Manage Longhand: update, pin, rollback, doctor, … (<Tab> lists them)")
  if SETTINGS.build then command("Project", PROJECT, "Your project: build, clean, rebuild, target (<Tab> lists them)") end
end
require("longhand.commands")
