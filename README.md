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

- **From a copy of the repository**: `sh install.sh` (Windows:
  `powershell -ExecutionPolicy Bypass -File install.ps1`).
- **Options**: `--yes` accepts every default (needed without a terminal);
  `--git-editor` makes git open commit messages in Longhand. With the
  one-liner: `… | sh -s -- --yes`.
- **A particular release**: `curl … | LONGHAND_REF=v1.2.0 sh`
  (PowerShell: `$env:LONGHAND_REF = 'v1.2.0'` first).
- **Cancel** with Ctrl+C at any time: every change is reverted.

**Requirements.** Ubuntu 22.04+ / Debian, macOS, Windows 10 1803+ / 11; x86_64
or arm64. The script installs what is missing after showing you the command:
git, curl, tar, unzip, a C compiler, python3 with venv, and a clipboard tool
on graphical Linux (`apt-get`; Apple's Command Line Tools; `winget`). Neovim,
Node.js and JDK 21 are downloaded privately for Longhand. Compilers for your
own code (Go, Rust, PHP, a JDK) are yours to install. Use a Nerd Font in your
terminal.

**What it changes.** Neovim goes to `~/.local/opt/longhand`
(`%LOCALAPPDATA%\longhand`); your old configuration becomes `nvim-orig` and
still runs (`NVIM_APPNAME=nvim-orig nvim`); `~/.local/bin/nvim` starts Longhand,
and if `~/.local/bin` is not on your `PATH` the installer asks to add one line
to your shell's startup file. Installing over an existing Longhand warns first:
the file replaces your `init.lua` as it is (use `:Longhand update` to keep your
changes).

**Uninstall**: `:Longhand uninstall`. It restores your previous configuration,
`PATH` and shell files, and asks whether to keep Longhand's plugins, tools and
generations (kept, they wait in `~/.local/share/.longhand-trash` for the next
install).

Details: [Install](docs/reference.md#install) (requirements, what installing changes,
cancelling), [Uninstall](docs/reference.md#uninstall) (from a terminal, the log),
[Files and directories](docs/reference.md#files-and-directories).

### Network

Longhand downloads from `github.com`, `raw.githubusercontent.com`,
`api.github.com`, `nodejs.org`, `api.adoptium.net`, PyPI, npm and your
distribution's mirror. Where GitHub is unreliable, arrange access first;
otherwise downloads fail (typically `curl: (35) … SSL_ERROR_SYSCALL`). Mirrors
can be set in [Settings](#settings). Details: [Network access](docs/reference.md#network-access).

## Terminal and tmux

Use a Nerd Font in your terminal, and a terminal that supports OSC 52, so
that copying over SSH reaches your computer; on Windows, Windows Terminal. In
tmux, add these lines to `~/.tmux.conf`, then run `tmux kill-server` (it ends
every tmux session) and start tmux again:

```
set -g default-terminal "tmux-256color"            # full colour; without these two lines
set -as terminal-features ",*:RGB"                 #   tmux shows a grey background
set -g set-clipboard on                            # copying over SSH reaches your computer
set -g focus-events on                             # <leader>gd refreshes when you come back
bind A split-window -hb -c "#{pane_current_path}"  # prefix A: a pane on the left, for an agent
```

Details: [Your terminal, tmux and shell](docs/reference.md#your-terminal-tmux-and-shell)
(Tabby, `<C-Left>` / `<C-Right>`, `EDITOR`, what an agent's pane needs).

## Generations

A **generation** is a complete `init.lua`: code plus a `LOCK` naming the Neovim
version and plugin commits. Each approved state is stored as one.

| Command | What it does |
|:--|:--|
| `:Longhand update [vX.Y.Z]` | Try the newest (or the named) release; your own changes to `init.lua` are merged in |
| `:Longhand update-unsafe` | Try newer Neovim or plugins from upstream, chosen in a checklist |
| `:Longhand diff` | What is being tried, against the generation in effect |
| `:Longhand pin` | Keep it as a new generation |
| `:Longhand rollback` | Drop it, back to the generation in effect |
| `:Longhand switch <generation>` | Go to any stored generation (Tab lists them) |
| `:Longhand export [dir]` | Write the generation in effect, with the install scripts; on the other machine run its `install.sh` (`install.ps1`) |

Update, restart and try it, then pin or roll back. Language tools are not part
of a generation: they stay at their latest version (`:Mason` to change one).
`:Longhand` alone lists every subcommand; Tab completes them.

Details: [Generations](docs/reference.md#generations) (the update window, the
update-unsafe checklist, moving to another machine), [Commands](docs/reference.md#commands).

## Keys

`<leader>` is `,` by default (`leader` in [Settings](#settings)). Press
`<leader>` and wait: which-key lists every key. Plugin windows list theirs with
`g?`.

| Key | Action |
|:--|:--|
| `<C-p>`, `<leader>ff` / `fo` / `fb` / `rg` | Find files / recent / buffers / grep |
| `<leader>e`, `-` | File tree (`.` there makes a folder the current directory), Oil (edit a directory as text; `` ` `` there makes it the current directory) |
| `<C-h/j/k/l>` | Move between windows |
| `<F2>` / `<F3>` | Previous / next buffer |
| `<C-\>` | Floating terminal |
| `<F6>` / `<F7>` | Run the file / the project |
| `<F5>`, `<F9>`, `<F10>`–`<F12>` | Debug: start, breakpoint, step over / into / out |
| `<leader>f`, `<leader>tf` | Format now, toggle format-on-save |
| `<leader>o`, `<leader>u` | Outline, undo tree |
| `]h` / `[h`, `<leader>hp` / `hr` / `hb` | Git change: next / previous, preview / undo / blame |
| `mm`, `m<Space>` | Highlight this line (again: clear it), clear every highlighted line in the buffer |
| `<leader>gd` / `gD` | Review uncommitted changes / a branch against its base |
| `<leader>gl` / `gL` / `gg` | Commit history / of this file / graph with branch lines |
| `<leader>as` / `at` / `aa` | AI agent: send, choose, terminal ([AI agents](#ai-agents)) |
| `<leader>ql` / `qs` | Restore last session / this directory's |
| `<leader><leader>ev`, `<leader><leader><Space>` | Edit `init.lua`, clear search highlight |

With a language server: `<C-]>` definition, `gr` references, `gy` type,
`gI` implementation, `K` docs, `]g` / `[g` diagnostics, `<leader>rn` rename,
`<leader>ca` code action.

On the command line, `<Tab>` completes, starting with the first item; `<C-e>`
closes the menu and keeps what you typed.

The review, history and graph keys open a tab for the repository of the
current file; the same key closes it. In the review and history tabs,
`<C-h/j/k/l>` move between the file list and the two sides of the diff, and
`<leader>e` returns to the list. In the diff, `]c` / `[c` jump to the next /
previous difference (`]h` / `[h` work only in files on disk). Long lines do
not wrap there, so the sides stay aligned; `zl` / `zh` scroll sideways. The
history shows the commit under the cursor: its parent on the left, the commit
on the right, both from your local repository.

Details: [Keymaps](docs/reference.md#keymaps) (every key, the keys of Neovim and the
plugins worth knowing, what the history compares, diffs without wrapping,
the start screen, the clipboard).

## AI agents

Any agent that runs in a terminal works (Codex, Claude Code, DeepSeek Harness,
Gemini CLI, …); Longhand sends it code and shows what it changed.

- **Send**: select lines, `<leader>as`: their place (`src/main.c:L12-L30`) is
  pasted into the agent's prompt, without Enter. The path is written from the
  agent's own directory. `agent_send = "code"` sends the lines too.
- **In tmux**: the agent runs in another pane. The first `<leader>as` shows
  the pane numbers; press the agent's. `<leader>at` lists every pane.
- **Without tmux**: `<leader>aa` opens the agent on the right and hides it
  again. The first time it asks which agent (`<leader>at` or `:Longhand agent`
  changes it); add your own with `agents` in [Settings](#settings). In this
  terminal `Esc` goes to the agent; `Ctrl+Q` returns to Normal mode.
- **Its changes**: files it writes reload within a second. If you have
  unsaved edits in the same file, you are told: `:e!` takes its version, `:w!`
  keeps yours, `:Longhand compare` shows both to merge (`]c`, `do`, then `:w!`).
  `<leader>gd` reviews everything not committed.
- **Its own worktree**, for a longer task, so it never touches your files:
  `git worktree add ../proj-agent -b agent/task`, start the agent there, review
  its branch with `<leader>gD`, then `git merge agent/task`.

**DeepSeek Harness** is listed as `dsh --profile tui`: install dsh and a
terminal-interface plugin into its `tui` profile. **Codex** keeps a background
service with the environment of the first terminal; in tmux it adds nothing:
`codex app-server daemon stop` and `codex features disable daemon_auto_start`.

Details: [Working with AI agents](docs/reference.md#working-with-ai-agents).

## Languages

Opening a file sets its language up in the background: highlighting, language
server, formatter. A tool you installed yourself wins; the rest comes through
Mason.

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
| JSON, YAML, Markdown, XML, SQL, CMake, Dockerfile, Assembly | (their usual servers) | prettier and others | — |

Saving formats only where the project has adopted the formatter (a
`.clang-format`, a Prettier config, `[tool.ruff]`, …); Go and Rust always.
`<leader>f` formats at any time. C/C++ needs `compile_commands.json`
(CMake: `<F7>` creates it; Make: `bear -- make`). To add a language, add a row
to `LANGS` in `init.lua`.

Details: [Languages](docs/reference.md#languages) (what each needs, adding a language,
formatting on save), [`compile_commands.json`](docs/reference.md#compile_commandsjson-for-cc).

## Settings

The `SETTINGS` table near the top of `init.lua`. Changing one is an unpinned
change until `:Longhand pin`.

| Setting | Default | Meaning |
|:--|:--|:--|
| `leader` | `","` | Leader key |
| `format_on_save` | `true` | Format on save where the project adopted a formatter |
| `snippet_tab` | `true` | In a snippet, `<Tab>` moves to the next field; `false`: it picks from the menu first |
| `debug`, `auto_install` | `true` | Debugging; installing tools on first use |
| `agent_send` | `"location"` | `"code"` sends the selected lines too |
| `agent_cmd` | `""` | The agent `<leader>aa` runs; empty: choose from a list |
| `agents` | `{}` | More agents for that list: `{ { "Qwen Code", "qwen" } }` |
| `github`, `neovim_releases`, `node_dist`, … | official hosts | Mirrors |

Plugins: `:Longhand add owner/repo`, then `:Longhand pin`.

Details: [Settings](docs/reference.md#settings) (every setting), [Plugins](docs/reference.md#plugins)
(the list, adding and removing).

## Troubleshooting

Start with `:Longhand doctor`.

| Symptom | Fix |
|:--|:--|
| `nvim` starts another Neovim | Open a new terminal; `type -a nvim` must list `~/.local/bin/nvim` first |
| `curl: (35) … github.com:443` | GitHub is not reachable ([Network](#network)) |
| `:Longhand update` says "Unpinned changes" | `:Longhand pin` or `:Longhand rollback` first |
| A language is "partly ready" | `:Longhand doctor` lists what is missing; then `:Longhand install <lang>` |
| Python has no language server | `sudo apt install python3-venv`, then `:Longhand install python` |
| Grey background in tmux | The first two lines in [Terminal and tmux](#terminal-and-tmux) |
| Copy over SSH does not reach your laptop | Your terminal needs OSC 52, and tmux `set-clipboard` ([Terminal and tmux](#terminal-and-tmux)) |

More cases: [Troubleshooting](docs/reference.md#troubleshooting).

---

The complete manual, from start to finish: [docs/reference.md](docs/reference.md).

## License

[MIT](LICENSE). Authors: Rocky, with ChatGPT and Claude. Neovim, plugins and
tools downloaded by the IDE are under their own licenses.
