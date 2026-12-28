<p align="center">
  <img src="assets/logo.svg" width="560" alt="Longhand">
</p>

# Longhand

*Turn Neovim into an IDE for handcrafted code.*

A keyboard-first IDE in **one file**, `init.lua`, for Linux, macOS and Windows.
One command installs it with everything it needs. The file pins Neovim and
every plugin, so it builds the same IDE on any machine; each approved state is
kept as a *generation* you can return to. Your previous Neovim setup is set
aside, not deleted, and uninstalling restores it.

> [!IMPORTANT]
> Installing and using Longhand downloads from GitHub and other hosts
> (Neovim, plugins, language tools). Make sure the machine can reach them
> ([Network](#network)).

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#terminal-and-tmux">Terminal and tmux</a> ·
  <a href="#generations">Generations</a> ·
  <a href="#keys">Keys</a> ·
  <a href="#understanding-and-tidying-code">Understanding code</a> ·
  <a href="#ai-agents">AI agents</a> ·
  <a href="#languages">Languages</a> ·
  <a href="#settings">Settings</a> ·
  <a href="#troubleshooting">Troubleshooting</a> ·
  <a href="docs/reference.md">Full reference</a>
</p>

## Install

```sh
# Linux (Ubuntu / Debian, also WSL), macOS
curl -fsSL https://raw.githubusercontent.com/smartcub/longhand/main/install.sh | sh
```

```powershell
# Windows 10 / 11, in PowerShell
irm https://raw.githubusercontent.com/smartcub/longhand/main/install.ps1 | iex
```

Open a new terminal (or `exec $SHELL -l`), run `nvim`, then `:Longhand doctor`
to see what is installed and what is missing. Language servers, formatters and
debuggers download the first time you open a file of their language.

Installing over an existing Longhand warns first: the file replaces your
`init.lua` as it is (use `:Longhand update` to keep your changes).

**Uninstall**: `:Longhand uninstall`. It restores your previous configuration,
`PATH` and shell files, and asks whether to keep Longhand's plugins, tools and
generations (kept, they wait in `~/.local/share/.longhand-trash` for the next
install).

<details>
<summary><strong>Other ways to install, options, cancelling</strong></summary>

- **From a copy of the repository**: `sh install.sh` (Windows:
  `powershell -ExecutionPolicy Bypass -File install.ps1`).
- **Options**: `--yes` accepts every default (needed without a terminal);
  `--git-editor` makes git open commit messages in Longhand. With the
  one-liner: `… | sh -s -- --yes`.
- **A particular release**: `curl … | LONGHAND_REF=v1.2.0 sh`
  (PowerShell: `$env:LONGHAND_REF = 'v1.2.0'` first).
- **Cancel** with Ctrl+C at any time: every change is reverted.

</details>

<details>
<summary><strong>Requirements</strong></summary>

Ubuntu 22.04+ / Debian, macOS, Windows 10 1803+ / 11; x86_64 or arm64. The
script installs what is missing after showing you the command: git, curl, tar,
unzip, a C compiler, python3 with venv, and a clipboard tool on graphical
Linux (`apt-get`; Apple's Command Line Tools; `winget`). Neovim, Node.js and
JDK 21 are downloaded privately for Longhand. Compilers for your own code (Go,
Rust, PHP, a JDK) are yours to install. Use a Nerd Font in your terminal.

</details>

<details>
<summary><strong>What it changes</strong></summary>

Neovim goes to `~/.local/opt/longhand` (`%LOCALAPPDATA%\longhand`); your old
configuration becomes `nvim-orig` and still runs
(`NVIM_APPNAME=nvim-orig nvim`); `~/.local/bin/nvim` starts Longhand, and if
`~/.local/bin` is not on your `PATH` the installer asks to add one line to
your shell's startup file.

</details>

Details: [Install](docs/reference.md#install) (requirements, what installing changes,
cancelling), [Uninstall](docs/reference.md#uninstall) (from a terminal, the log),
[Files and directories](docs/reference.md#files-and-directories).

### Network

Where GitHub is unreliable, arrange access first; otherwise downloads fail
(typically `curl: (35) … SSL_ERROR_SYSCALL`). Mirrors can be set in
[Settings](#settings).

<details>
<summary><strong>The hosts it downloads from</strong></summary>

Longhand downloads from `github.com`, `raw.githubusercontent.com`,
`api.github.com`, `nodejs.org`, `api.adoptium.net`, PyPI, npm and your
distribution's mirror.

</details>

Details: [Network access](docs/reference.md#network-access).

## Terminal and tmux

Use a Nerd Font in your terminal, and a terminal that supports OSC 52, so that
copying over SSH reaches your computer; on Windows, Windows Terminal.

<details>
<summary><strong>Lines for <code>~/.tmux.conf</code></strong></summary>

In tmux, add these lines to `~/.tmux.conf`, then run `tmux kill-server` (it ends
every tmux session) and start tmux again:

```
set -g default-terminal "tmux-256color"            # full colour; without these two lines
set -as terminal-features ",*:RGB"                 #   tmux shows a grey background
set -g set-clipboard on                            # copying over SSH reaches your computer
set -g focus-events on                             # <leader>gd refreshes when you come back
bind A split-window -hb -c "#{pane_current_path}"  # prefix A: a pane on the left, for an agent
```

</details>

Details: [Your terminal, tmux and shell](docs/reference.md#your-terminal-tmux-and-shell)
(Tabby, `<C-Left>` / `<C-Right>`, `EDITOR`, what an agent's pane needs).

## Generations

A **generation** is a complete `init.lua`: code plus a `LOCK` naming the Neovim
version and plugin commits. Each approved state is stored as one.

Update, restart and try it, then pin or roll back.

<details>
<summary><strong>The <code>:Longhand</code> commands</strong></summary>

| Command | What it does |
|:--|:--|
| `:Longhand update [vX.Y.Z]` | Try the newest release, or pick another in its menu (or name one); your own changes to `init.lua` are merged in |
| `:Longhand update-unsafe` | Try newer Neovim or plugins from upstream, chosen in a checklist |
| `:Longhand diff` | What is being tried, against the generation in effect |
| `:Longhand pin` | Keep it as a new generation |
| `:Longhand rollback` | Drop it, back to the generation in effect |
| `:Longhand switch <generation>` | Go to any stored generation (Tab lists them) |
| `:Longhand export [dir]` | Write the generation in effect, with the install scripts; on the other machine run its `install.sh` (`install.ps1`) |

The newest 10 generations are kept (`keep_generations`); older ones go after
the next pin or switch. Language tools are not part of a generation: they stay
at their latest version (`:Mason` to change one). `:Longhand` alone lists
every subcommand; Tab completes them.

</details>

Details: [Generations](docs/reference.md#generations) (the update window, the
update-unsafe checklist, moving to another machine), [Commands](docs/reference.md#commands).

## Keys

`<leader>` is the space bar by default (`leader` in [Settings](#settings)).
Press `<leader>` and wait: which-key lists every key. Plugin windows list
theirs with `g?`.

Keys come in families, one meaning each, so there are fewer to remember.
Another editor's keys come at once with a keymap scheme:
`:Longhand keymap smartcub/longhand-keymaps/vscode` adds VS Code's
([how](docs/reference.md#keymap-schemes)).

<details>
<summary><strong>The keys, by family</strong></summary>

<!-- keys:summary -->
| Family | Keys |
|:--|:--|
| Files | `<C-p>` `<leader>ff` Find files · `<leader>fr` Recent files · `<leader>e` Explorer (neo-tree) · `-` Oil (parent directory) |
| Search | `<leader>sg` Live grep · `<leader>sw` (also Visual) Search the word under the cursor · `<leader>/` Fuzzy search this buffer · `<leader>sd` Diagnostics · `<Esc>` Clear search highlight |
| Buffers | `<leader>bb` Buffers · `<leader>bo` Close the other buffers |
| Windows | `<C-h>` Window left · `<C-j>` Window down · `<C-k>` Window up · `<C-l>` Window right |
| Terminals | `<C-\>` (also Insert, Terminal) Toggle floating terminal |
| Understanding and tidying code | `grr` References · `gW` Find a symbol in the project · `<leader>cc` Who calls this · `<leader>cd` What this calls · `<leader>cp` Parent classes · `<leader>cs` Child classes (subclasses) · `<leader>ci` Files that include this one · `<leader>o` Outline (symbols) · `<leader>cf` Format buffer · `<leader>cw` Remove trailing whitespace |
| Editing | `<leader>u` Undo tree · `<leader>p` Paste from the yank history |
| Your highlighted lines | `mm` Highlight this line, or clear it · `m]` Next highlighted line · `m[` Previous highlighted line · `m/` List the highlighted lines · `m<Space>` Clear the highlighted lines in this buffer |
| Lists | `<leader>xq` Quickfix list (toggle) · `<leader>xl` Location list (toggle) |
| Toggles | `<leader>tf` Toggle format-on-save |
| Git | `]c` Next git change · `[c` Previous git change · `<leader>hp` Preview this git change · `<leader>hr` Discard this git change (u restores it) · `<leader>hb` Who changed this line, in which commit · `<leader>gd` Review uncommitted changes (toggle) · `<leader>gD` Review a branch against its base (toggle) · `<leader>gl` Commit history of the repository (toggle) · `<leader>gL` Commit history of this file (toggle) · `<leader>gg` Commit graph (toggle) |
| Running and debugging | `<C-F5>` `<leader>r` Run (project, else this file) · `<F7>` Build (project, else this file) · `<F5>` Debug: continue / start · `<S-F5>` `<leader>dt` Debug: stop · `<F9>` `<leader>db` Debug: toggle breakpoint · `<F10>` Debug: step over · `<F11>` Debug: step into · `<S-F11>` `<leader>do` Debug: step out |
| AI agent | `<leader>as` Send this file to the agent · `<leader>as` (Visual) Send the selection to the agent · `<leader>at` Choose the agent (inside tmux: its pane) · `<leader>aa` Agent terminal (toggle) |
| Sessions | `<leader>qs` Restore session (this directory) · `<leader>ql` Restore last session |
| Configuration and help | `<leader>le` Edit init.lua · `<leader>lh` Help · `<leader>lk` Keys |
<!-- /keys:summary -->

</details>

<details>
<summary><strong>Neovim's own keys, and the command line</strong></summary>

With a language server, Neovim's own keys work too: `grn` rename, `gra` code
action, `grx` run a code lens, `]d` / `[d` diagnostics, `<C-w>d` the
diagnostic under the cursor, `K` documentation. In Insert mode and in Normal
mode, the arrow keys move on to the next or previous line at the end of one.

On the command line, `<Tab>` completes, starting with the first item; `<C-e>`
closes the menu and keeps what you typed.

</details>

<details>
<summary><strong>Building, running and debugging</strong></summary>

`<F7>` builds the project around the current file with its own build system
(CMake, Make, Cargo, Go, npm, Maven, Gradle); `<C-F5>` runs it, building a
CMake or Make project first; `<F5>` builds a CMake, Make or Cargo project,
then debugs it. `:Project clean`, `rebuild` and `target` do the rest. For
breakpoints to stop, build for debugging yourself (CMake:
`-DCMAKE_BUILD_TYPE=Debug`). Details:
[Building and running](docs/reference.md#building-and-running).

</details>

<details>
<summary><strong>Reviewing changes and history</strong></summary>

The review, history and graph keys open a tab for the repository of the
current file; the same key closes it. In the review and history tabs,
`<C-h/j/k/l>` move between the file list and the two sides of the diff, and
`<leader>e` returns to the list. In the diff, `]c` / `[c` jump to the next /
previous difference. Long lines do not wrap there, so the sides stay aligned;
`zl` / `zh` scroll sideways. The history shows the commit under the cursor:
its parent on the left, the commit on the right, both from your local
repository.

</details>

Details: [Keymaps](docs/reference.md#keymaps) (every key, the keys of Neovim and the
plugins worth knowing, what the history compares, diffs without wrapping,
the start screen, the clipboard).

## Understanding and tidying code

<details>
<summary><strong>Which key answers which question</strong></summary>

Keys by question, in C: what is this (`K`), where is it defined (`<C-]>`, back
with `<C-o>`), who uses it (`grr`), who calls it and what it calls
(`<leader>cc` / `cd`), its parent and child classes (`<leader>cp` / `cs`),
which files include this header (`<leader>ci`), where in the project a
function is (`gW`). Most of these come from the language server: for C and
C++, clangd needs a `compile_commands.json`
([how](docs/reference.md#compile_commandsjson-for-cc)). `K` shows the comment
above a declaration as it is written; Doxygen style (`@brief`, `@param`,
`@return`) is the usual one, and what `<leader>ng` writes. Tidying:
`<leader>cf` formats, `<leader>cw` removes trailing whitespace.

</details>

<details>
<summary><strong>Changing a name in many files</strong></summary>

To change a name in many files: `<leader>sg` finds it, `alt-a` then `alt-q`
sends every match to the quickfix list, and `:cdo s/old/new/gc | update`
changes each one, asking first.

</details>

Details: [Understanding and tidying code](docs/reference.md#understanding-and-tidying-code).

## AI agents

Any agent that runs in a terminal works (Codex, Claude Code, DeepSeek Harness,
Gemini CLI, …); Longhand sends it code and shows what it changed.

**Send**: select lines, `<leader>as`: their place (`src/main.c:L12-L30`) is
pasted into the agent's prompt, without Enter. The path is written from the
agent's own directory. `agent_send = "code"` sends the lines too.

<details>
<summary><strong>In tmux</strong></summary>

The agent runs in another pane. The first `<leader>as` shows the pane numbers;
press the agent's. `<leader>at` lists every pane.

</details>

<details>
<summary><strong>Without tmux</strong></summary>

`<leader>aa` opens the agent on the right and hides it again. The first time
it asks which agent (`<leader>at` or `:Longhand agent` changes it); add your
own with `agents` in [Settings](#settings). In this terminal `Esc` goes to the
agent; `Ctrl+Q` returns to Normal mode.

</details>

<details>
<summary><strong>When it changes your files</strong></summary>

Files it writes reload within a second. If you have unsaved edits in the same
file, you are told: `:e!` takes its version, `:w!` keeps yours, `:DiffOrig`
shows both to merge (`]c`, `do`, then `:w!`). `<leader>gd` reviews everything
not committed.

</details>

<details>
<summary><strong>Its own worktree</strong></summary>

For a longer task, so it never touches your files:
`git worktree add ../proj-agent -b agent/task`, start the agent there, review
its branch with `<leader>gD`, then `git merge agent/task`.

</details>

<details>
<summary><strong>DeepSeek Harness and Codex</strong></summary>

**DeepSeek Harness** is listed as `dsh --profile tui`: install dsh and a
terminal-interface plugin into its `tui` profile. **Codex** keeps a background
service with the environment of the first terminal; in tmux it adds nothing:
`codex app-server daemon stop` and `codex features disable daemon_auto_start`.

</details>

Details: [Working with AI agents](docs/reference.md#working-with-ai-agents).

## Languages

Opening a file sets its language up in the background: highlighting, language
server, formatter. A tool you installed yourself wins; the rest comes through
Mason.

C/C++ needs `compile_commands.json` (CMake: `<F7>` creates it; Make:
`bear -- make`).

<details>
<summary><strong>The languages and their tools</strong></summary>

| Language | Server | Formatter | Debug |
|:--|:--|:--|:--|
| C / C++ / CUDA | clangd | clang-format | codelldb |
| Python | basedpyright | ruff | debugpy |
| Rust | rust-analyzer | rustfmt | codelldb |
| Go | gopls | goimports | delve |
| Java | jdtls | jdtls | — |
| JS / TS, HTML, CSS | vtsls, eslint, html, cssls | prettier | — |
| PHP | intelephense | php-cs-fixer | — |
| Lua, Shell, TOML | lua_ls, bashls, taplo | stylua, shfmt, taplo | — |
| Verilog, SystemVerilog | slang-server | Verible | — |
| VHDL | vhdl_ls (needs a `vhdl_ls.toml`) | vsg | — |
| JSON, YAML, Markdown, XML, SQL, CMake, Dockerfile, Assembly | (their usual servers) | prettier and others | — |

To add a language, add a row to `LANGS` in `init.lua`.

</details>

<details>
<summary><strong>Formatting on save</strong></summary>

Saving formats only where the project has adopted the formatter (a
`.clang-format`, a Prettier config, `[tool.ruff]`, …); Go and Rust always.
`<leader>cf` formats at any time.

</details>

Details: [Languages](docs/reference.md#languages) (what each needs, adding a language,
formatting on save), [`compile_commands.json`](docs/reference.md#compile_commandsjson-for-cc),
[when the language server cannot find your code](docs/reference.md#when-the-language-server-cannot-find-your-code).

## Settings

The `SETTINGS` table near the top of `init.lua`. Changing one is an unpinned
change until `:Longhand pin`.

Plugins: `:Longhand add owner/repo`, then `:Longhand pin`.

<details>
<summary><strong>The settings</strong></summary>

| Setting | Default | Meaning |
|:--|:--|:--|
| `leader` | `" "` | Leader key (the space bar) |
| `format_on_save` | `true` | Format on save where the project adopted a formatter |
| `snippet_tab` | `true` | In a snippet, `<Tab>` picks from the menu while it is open, else goes to the next field |
| `swapfile` | `true` | Swap files: unsaved changes survive a crash; `false`: none ([E325](docs/reference.md#e325-attention-when-opening-a-file)) |
| `keep_generations` | `10` | Generations kept, and set-aside `init.lua` files; `false`: all ([Generations](docs/reference.md#generations)) |
| `show_trailing`, `unix_eol`, `project_hint` | `true` | Show trailing whitespace as `·`; save Windows line endings as Unix ones; one line when a language server cannot find a project's header or package |
| `symbol_highlight`, `fold`, `context`, `yank_history`, `todo` | `true` | Highlight the symbol under the cursor; folds by syntax; the enclosing function at the top; a yank history for `p`; `TODO` and `FIXME` in colour, `<leader>st` to list them |
| `inlay_hints` | `false` | Inlay hints at start (`<leader>th` toggles) |
| `debug`, `auto_install` | `true` | Debugging; installing tools on first use |
| `build` | `true` | `<F7>` builds; `<C-F5>` and `<F5>` build the project first; `:Project clean`, `rebuild`, `target` ([details](docs/reference.md#building-and-running)) |
| `agent_send` | `"location"` | `"code"` sends the selected lines too |
| `agent_cmd` | `""` | The agent `<leader>aa` runs; empty: choose from a list |
| `agents` | `{}` | More agents for that list: `{ { "Qwen Code", "qwen" } }` |
| `keys` | `{}` | Your own keys: `{ ["search.grep"] = "<leader>rg" }`; `false`: no key ([how](docs/reference.md#your-own-keys)) |
| `keymap` | `true` | `:Longhand keymap smartcub/longhand-keymaps/vscode`: another set of keys at once ([how](docs/reference.md#keymap-schemes)) |
| `update_clock` | `true` | The `:Longhand update` window shows the time so far, and `Ctrl+C` cancels it from Normal mode too |
| `update_menu` | `true` | `:Longhand update` opens a menu of the releases; `false`: straight to the newest ([how](docs/reference.md#generations)) |
| `snippets`, `doc_templates` | `{}` | Your own snippets and doc comment layouts ([how](docs/reference.md#your-own-snippets-and-doc-comments)) |
| `github`, `neovim_releases`, `node_dist`, … | official hosts | Mirrors |

</details>

Details: [Settings](docs/reference.md#settings) (every setting), [Plugins](docs/reference.md#plugins)
(the list, adding and removing).

## Troubleshooting

Start with `:Longhand doctor`.

<details>
<summary><strong>Symptoms and fixes</strong></summary>

| Symptom | Fix |
|:--|:--|
| `nvim` starts another Neovim | Open a new terminal; `type -a nvim` must list `~/.local/bin/nvim` first |
| `curl: (35) … github.com:443` | GitHub is not reachable ([Network](#network)) |
| `:Longhand update` says "Unpinned changes" | `:Longhand pin` or `:Longhand rollback` first |
| A language is "partly ready" | `:Longhand doctor` lists what is missing; then `:Longhand install <lang>` |
| C/C++: `'x.h' file not found`, `Unknown type name` | clangd needs `compile_commands.json`: CMake `cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON`, then `:lsp restart` ([details](docs/reference.md#compile_commandsjson-for-cc)) |
| `Cannot find module …`, `Import … could not be resolved` | Install the project's dependencies (`npm install`; a `.venv` for Python) ([details](docs/reference.md#when-the-language-server-cannot-find-your-code)) |
| clangd suggests a wrong `#include`, or says it is older than 20 | Remove the system's clangd (`sudo apt remove clangd`) so Mason installs a current one ([details](docs/reference.md#troubleshooting)) |
| Debugging runs to the end without stopping | Build with debug info: CMake `-DCMAKE_BUILD_TYPE=Debug` ([details](docs/reference.md#languages)) |
| Python has no language server | `sudo apt install python3-venv`, then `:Longhand install python` |
| Grey background in tmux | The first two lines in [Terminal and tmux](#terminal-and-tmux) |
| `E325: ATTENTION` when opening a file | Unsaved changes in its swap file: `R` recovers them, `D` drops them ([details](docs/reference.md#e325-attention-when-opening-a-file)) |
| Copy over SSH does not reach your laptop | Your terminal needs OSC 52, and tmux `set-clipboard` ([Terminal and tmux](#terminal-and-tmux)) |
| Over SSH, **Paste** in the right-click menu brings back old text | Paste what you copied on your laptop with the terminal's paste: `Ctrl+Shift+V`, or right-click, then `Esc` ([Clipboard](docs/reference.md#clipboard)) |

</details>

More cases: [Troubleshooting](docs/reference.md#troubleshooting).

---

The complete manual, from start to finish: [docs/reference.md](docs/reference.md).

## License

[MIT](LICENSE). Authors: Rocky, with ChatGPT and Claude. Neovim, plugins and
tools downloaded by the IDE are under their own licenses.
