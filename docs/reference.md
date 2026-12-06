<p align="center">
  <img src="../assets/logo.svg" width="560" alt="Longhand">
</p>

# Longhand reference

*Turn Neovim into an IDE for handcrafted code.*

The complete manual, to read from start to finish. The
[README](../README.md) is its summary.

A keyboard-first IDE in **one file**, `init.lua`, for Linux, macOS and Windows.
One command installs it with everything it needs. The file pins Neovim and
every plugin, so the same file builds the same IDE on any machine; each
approved state is kept as a *generation* you can return to or
move elsewhere. Your previous Neovim setup is set aside, not deleted, and
uninstalling restores it.

> [!IMPORTANT]
> **Network requirement.** Installing and using Longhand downloads from
> GitHub and other international hosts: Neovim, every plugin, the language
> tools. Before installing, make sure the target machine can reach them
> reliably; otherwise the installation cannot complete. See
> [Network access](#network-access).

<a id="quick-links"></a>
<p align="center">
  <a href="#online-install">Online install</a> ·
  <a href="#local-install">Local install</a> ·
  <a href="#your-terminal-tmux-and-shell">Terminal and tmux</a> ·
  <a href="#uninstall">Uninstall</a> ·
  <a href="#generations">Generations</a> ·
  <a href="#keymaps">Keymaps</a> ·
  <a href="#working-with-ai-agents">AI agents</a> ·
  <a href="#commands">Commands</a>
</p>

---

## Quick start

```sh
# 1. Install (Windows: see Online install)
curl -fsSL https://raw.githubusercontent.com/smartcub/longhand/main/install.sh | sh

# 2. Open a new terminal (or run: exec $SHELL -l), start the IDE and check it
nvim            # then  :Longhand doctor
```

- **Use it**: `nvim file.c`. Language servers, formatters and debuggers download
  the first time you open a file of that language. `<leader>` is `,`.
- **Update**: `:Longhand update` moves to the newest release of Longhand. Restart,
  try it, then `:Longhand pin` to keep it or `:Longhand rollback` to drop it.
- **Remove**: `:Longhand uninstall`.

---

## Install

### Online install

<p align="right"><a href="#quick-links">↑ Back to links</a></p>

No files needed.

```sh
# Ubuntu / Debian (also WSL), macOS
curl -fsSL https://raw.githubusercontent.com/smartcub/longhand/main/install.sh | sh
```

```powershell
# Windows 10 / 11, in a PowerShell window
irm https://raw.githubusercontent.com/smartcub/longhand/main/install.ps1 | iex
```

Then **open a new terminal** (or run `exec $SHELL -l`) and run `nvim`;
`:Longhand doctor` reports what is installed and what is missing. On Windows the
same PowerShell window already finds `nvim`.

### Local install

<p align="right"><a href="#quick-links">↑ Back to links</a></p>

From a folder holding the repository files (an export, a download, a clone);
the scripts install the `init.lua` beside them.

| File | Purpose |
|:-----|:--------|
| `init.lua` | The IDE and its own installer, uninstaller and version manager |
| `install.sh` | Setup for Linux and macOS: system packages, pinned Neovim, then `init.lua install` |
| `install.ps1` | The same for Windows 10 / 11 |

| System | Command |
|:--|:--|
| Ubuntu / Debian (also WSL), macOS | `sh install.sh` |
| Windows 10 / 11 | `powershell -ExecutionPolicy Bypass -File install.ps1` |

`-ExecutionPolicy Bypass` applies to that run only. With Neovim **0.12+**
already present, `nvim -l init.lua install` also works; it does the same, except
that on macOS it only starts Apple's installer for missing packages.

### Options

- `--yes`: accept every default (required without a terminal, e.g. in CI).
- `--git-editor`: make git open commit messages in Longhand
  (`git config --global core.editor nvim`; restored on uninstall).

With the one-liners, pass options after `sh -s --` (`… | sh -s -- --yes`); on
Windows use `& ([scriptblock]::Create((irm <URL>))) --yes`, because `irm | iex`
cannot pass arguments.

To install a particular release instead of the newest, set `LONGHAND_REF`:
`curl … | LONGHAND_REF=v1.2.0 sh`, or in PowerShell
`$env:LONGHAND_REF = 'v1.2.0'` before the `irm` line.

### Requirements

**Supported:** Ubuntu 22.04 / 24.04 and Debian (`apt-get`), macOS (Apple
silicon or Intel), Windows 10 1803+ and 11 (`winget`); x86_64 and arm64. Other
Linux distributions work, but you install the packages below yourself: the
script lists what is missing and stops only for required ones.

| Package | What it is for | Without it |
|:--|:--|:--|
| git | Plugins; listing Neovim releases | Cannot install |
| curl | Neovim, tools, runtimes | Cannot install |
| tar, unzip | Unpacking downloads (Windows ships tar, which also reads zip) | Cannot install / Mason cannot unpack zip releases |
| A C compiler | Building Tree-sitter parsers | Only basic regex highlighting |
| python3 with venv | Mason installs Python-based tools (basedpyright, debugpy, clang-format, the jdtls launcher) into private virtual environments | Python, Java and clang-format tooling cannot install. **Stock Ubuntu lacks `python3-venv`** |
| wl-clipboard or xclip | System clipboard in a graphical Linux session | No `"+` clipboard (OSC 52 still works over SSH) |

| System | What the script runs |
|:--|:--|
| Ubuntu / Debian | `sudo apt-get install -y` the missing ones of: `git curl tar unzip build-essential python3 python3-venv`, plus `wl-clipboard` or `xclip` in a graphical session |
| macOS | `xcode-select --install` (git, clang, python3); curl, tar and unzip are part of macOS. Homebrew is not needed |
| Windows | `winget install -e --id` `Git.Git`, `LLVM.LLVM` (clang) and `Python.Python.3.12`. Python must be on `PATH` (the installer's "Add Python to environment variables") |

Neovim itself is downloaded for you: the official release from
<https://github.com/neovim/neovim/releases>. On Linux it needs a recent glibc
(Ubuntu 22.04 or newer).

**Optional: the toolchains you write code with.** Not installed automatically,
since the version depends on your project:

| Language | Install it yourself (Ubuntu) |
|:--|:--|
| Go | `sudo apt install golang` or the tarball from go.dev |
| Rust | `curl https://sh.rustup.rs -sSf \| sh`, then `rustup component add rustfmt` |
| PHP | `sudo apt install php-cli` |
| Java (for your projects) | `sudo apt install openjdk-21-jdk` (jdtls gets its own JDK regardless) |
| Assembly (asm-lsp) | Built with Cargo, so Rust as above |

**Node.js and JDK 21 are not needed**: Longhand downloads private portable
builds when a language server requires them.

> Install a Nerd Font (e.g. **MesloLGS NF**) on the machine that runs your
> terminal; over SSH that is your local machine. More for the terminal, tmux
> and your shell: [Your terminal, tmux and shell](#your-terminal-tmux-and-shell).

### Network access

Installation and later use (language tools on first use, `:Longhand update`) download
from GitHub. In regions where access to GitHub is restricted, arrange reliable
access yourself before installing; otherwise the first download fails, typically
with `curl: (35) OpenSSL SSL_connect: SSL_ERROR_SYSCALL in connection to github.com:443`.

Hosts used: `github.com` (Neovim, plugins, Mason packages, parsers),
`raw.githubusercontent.com` (Longhand itself), `api.github.com` (Mason's registry), `nodejs.org`, `api.adoptium.net` (JDK),
`pypi.org` / `files.pythonhosted.org`, `registry.npmjs.org`, and your
distribution's package mirror. Mirrors are configured in [Settings](#settings).

### What installing changes

- **System packages** ([Requirements](#requirements)) are installed only after
  you approve the exact command; the system is never upgraded as a whole.
- **Neovim** goes to `~/.local/opt/longhand` (Windows: `%LOCALAPPDATA%\longhand`),
  apart from any system Neovim.
- **Your existing Neovim configuration** is renamed to `nvim-orig` and still
  runs ([Files and directories](#files-and-directories)).
- **The `nvim` command** starts Longhand:
  - Linux / macOS: the link `~/.local/bin/nvim`. If your shell does not put
    `~/.local/bin` on `PATH`, the installer asks to add one marked line to
    its startup file: zsh `~/.zshenv` (macOS: `~/.zprofile`); bash the login
    file it reads (`~/.bash_profile`, `~/.bash_login` or `~/.profile`) and
    `~/.bashrc`. It checks with your login shell itself, so a file that
    already does this is left alone. For fish and other shells it tells you
    what to add.
  - Windows: an entry in the user `PATH`. A system-wide Neovim (winget's
    default) is found first; remove it (`winget uninstall Neovim.Neovim`) or
    start Longhand by its full path.
- **State kept by an earlier uninstall** is offered for restoring.

**Installing over an existing Longhand** shows a warning and asks first: the
file being installed replaces the live `init.lua` as it is, and changes you
made to your own `init.lua` are not merged. The generations stored so far are
kept. To move to a new release and keep your changes, use `:Longhand update`
([Generations](#generations)).

### Cancelling

Press **Ctrl+C** at any time to cancel the installation; every change it made
is reverted. An error is handled the same way. The message
`Nvim: Caught deadly signal 'SIGINT'` that Neovim prints first is expected.
System packages installed during the run are kept. Cancelling an import
restores the previous generation, which may take a few minutes.

---

## Your terminal, tmux and shell

<p align="right"><a href="#quick-links">↑ Back to links</a></p>

Settings that live outside Longhand: in the terminal you type into, in tmux,
and in your shell's startup file. Longhand works without them; each one fixes
something you would otherwise notice.

### Terminal

The terminal program on the computer in front of you; over SSH, that is your
own computer, not the server.

- **A Nerd Font** (e.g. MesloLGS NF), for the icons in the file tree, the
  status line and the menus ([Requirements](#requirements)).
- **OSC 52**, so that copying over SSH reaches your computer's clipboard
  ([Clipboard](#clipboard)). Hold **Shift** while dragging to use the
  terminal's own selection instead.
- If `<C-h>` / `<C-l>` do not move between windows, the terminal keeps them
  for itself: `<C-Left>` / `<C-Right>` do the same
  ([Keymaps](#global-normal-mode)).
- **Windows**: use Windows Terminal. In the old console (conhost) the
  installer's warnings are not shown in red.
- **Tabby**:
  - It drops copies longer than about 750 bytes over OSC 52: hold **Shift**
    and select with the mouse instead.
  - Set Settings → Terminal → Mouse → Right click to **Off**. Otherwise
    right-click → Copy also pastes the text after the cursor, once the menu
    closes. "Paste if no selection, else copy" pastes too, because text
    selected in Neovim is not the terminal's own selection.

### tmux

Five lines for `~/.tmux.conf`:

```
set -g default-terminal "tmux-256color"            # full colour; without these two lines
set -as terminal-features ",*:RGB"                 #   tmux shows a grey background
set -g set-clipboard on                            # copying over SSH reaches your computer
set -g focus-events on                             # <leader>gd refreshes when you come back
bind A split-window -hb -c "#{pane_current_path}"  # prefix A: a pane on the left, for an agent
```

Then run `tmux kill-server` and start tmux again; that ends every tmux
session, so save your work first. In tmux, `:Longhand doctor` checks the
colours and `focus-events`. The last line is a convenience for
[opening an agent's pane](#working-with-ai-agents).

### Shell startup file

- **`~/.local/bin` first on `PATH`**: the installer offers to add the line
  ([What installing changes](#what-installing-changes)). `type -a nvim`
  lists every `nvim` in order; the first must be `~/.local/bin/nvim`.
- **Other programs open Longhand too** (`crontab -e`, `sudoedit` …) with this
  line in `~/.profile`:

  ```bash
  export EDITOR=nvim VISUAL=nvim
  ```

  For git alone, the installer's `--git-editor` sets `core.editor`
  ([Options](#options)).
- **Variables an agent needs** (a proxy, an API key) belong in the startup
  file, and the agent is started from a shell prompt: in tmux, split first,
  then type its command in the new pane. Started as
  `tmux split-window <command>`, it gets the tmux server's environment,
  which may lack them, and its pane closes when it exits
  ([Working with AI agents](#working-with-ai-agents)).

---

## Uninstall

<p align="right"><a href="#quick-links">↑ Back to links</a></p>

```vim
:Longhand uninstall          " asks keep-or-delete; finishes after Neovim exits
```
From a terminal, start Longhand's own Neovim by its full path, so it works
whatever `nvim` your `PATH` finds first:

```bash
~/.local/bin/nvim -l ~/.config/nvim/init.lua uninstall
```
```powershell
& "$env:LOCALAPPDATA\longhand\current\bin\nvim.exe" -l "$env:LOCALAPPDATA\nvim\init.lua" uninstall
```

`--keep-state` / `--discard-state` answer the question in advance; `--yes`
keeps the state. If Longhand's own Neovim is missing or broken, install again
first: the installer brings back the pinned Neovim, then uninstall.

- **Restored**: your previous configuration (`nvim-orig` back to `nvim`), git's
  `core.editor`, your `PATH` and shell startup files, and the clangd links
  inside your projects.
- **Removed**: the `nvim` command, the Neovim builds, the cache.
- **Kept or deleted, as you answer**: Longhand's state (plugins, tools,
  generations, history). Kept, it moves to `~/.local/share/.longhand-trash`
  (Windows: `%LOCALAPPDATA%\.longhand-trash`) and the next install offers to
  restore it; delete that folder to remove it for good.
- **Left alone**: system packages (they are listed).

From `:Longhand uninstall`, and on Windows, the removal finishes in the background
after Neovim exits (write or discard unsaved files first); its log is
`$TMPDIR/longhand-uninstall-*/uninstall.log` (default `/tmp`; Windows:
`%TEMP%\longhand-uninstall-*\uninstall.log`).

---

## Generations

<p align="right"><a href="#quick-links">↑ Back to links</a></p>

A **generation** is a complete `init.lua`: code plus a `LOCK` naming the Neovim
version and the plugin commits. Language tools (servers, formatters, debuggers)
are not part of it: each is installed at its latest version the first time you
open a file of its language, and stays installed whatever generation you switch
to. `:Longhand doctor` lists their versions. Every approved state is
stored as one, in `~/.local/share/nvim/longhand/generations/`, named by date
and Neovim version. The workflow:

```
:Longhand update  →  restart, try it, :Longhand diff  →  :Longhand pin        keep it as a new generation
                                                      →  :Longhand rollback   drop it, back to the generation in effect
:Longhand switch <generation>                            go to any stored generation
:Longhand export [dir] [--history]                       take the generation in effect to another machine
```

| State | Meaning | Reached by |
|:--|:--|:--|
| **pinned** | Everything matches the generation in effect | Install, `:Longhand pin`, `:Longhand rollback`, `:Longhand switch` |
| **unpinned changes** | You edited `init.lua` or ran `:Lazy update` | Using the IDE |
| **candidate** | Something newer is being tried | `:Longhand update`, `:Longhand update-unsafe` |

| Command | What it does |
|:--|:--|
| `:Longhand update` | Move to the newest **release of Longhand** as a candidate: one `init.lua` whose Neovim and plugins were proven together. Your own changes to `init.lua` are merged in |
| `:Longhand update v1.2.0` | The same, to that release (`:Longhand update` lists the releases in its window) |
| `:Longhand update-unsafe` | Try what is newer **upstream**, unproven: choose in a checklist among Neovim and each plugin. `--all` takes everything; `v0.12.5` changes only Neovim (crossing a minor version asks first) |
| `:Longhand diff` | Show what the live state changes against the generation in effect: release, Neovim, each plugin's commits (with their subjects), edits to `init.lua` |
| `:Longhand pin` | Approve the live state: write it into the `LOCK` of `init.lua` and store the file as a new generation |
| `:Longhand rollback` | Drop the candidate or the unpinned changes; return to the generation in effect. An edited `init.lua` is first set aside in `longhand/rejected/` |
| `:Longhand switch <generation>` | Go to any stored generation (Tab lists them, newest first): its Neovim, its `init.lua`, its plugins |
| `:Longhand export [dir] [--history]` | Write the generation in effect to `dir/init.lua` (with `--history`, every stored generation too) |

**`:Longhand update` and your own changes.** Settings you changed and plugins you
added are carried into the new release automatically. Only when the release
changes the same lines as you did, you are asked first: going on installs the
release as published, and your version stays stored as a generation
(`:Longhand switch` returns to it). `:Longhand update` starts from a pinned state, so
`:Longhand pin` or `:Longhand rollback` any unpinned changes first.

**The `:Longhand update` window.** The update runs in a floating window that lists
the releases and shows its progress; the editor stays usable meanwhile. Any
question it asks is answered there. `Ctrl+C` in the window cancels and puts
everything back as it was. When it ends, the window keeps its full output
until you press `q` (or `Esc`, or any key while the cursor still blinks in it)
or move to another window, and the command line shows the result in one line. If
GitHub does not answer, it stops after about 20 seconds (a download after
about 40) with the reason, instead of waiting forever.

**The `:Longhand update-unsafe` checklist.** `Space` ticks the item under the cursor,
`a` ticks all, `n` none, `Enter` updates the ticked items, `q` cancels. Nothing
is ticked at first; ticking a plugin also ticks the plugins it depends on.

`:Longhand doctor` shows the release, the state and why, the generation in effect,
recent history, and the version of each installed language tool.

- **Only pinned generations are exported.** `:Longhand export` skips a candidate or
  unpinned edits and says so; `:Longhand pin` first to include them.
- **Code and versions switch together.** A switch replaces `init.lua` and
  checks out that generation's Neovim and plugins, then rebuilds the
  parsers if Neovim changed, so any two stored generations can be switched safely.

### Moving to another machine

```
lab:   :Longhand export /media/usb
home:  sh /media/usb/install.sh          (Windows: install.ps1)
```

The export writes `init.lua` and the two scripts, so the target needs no Neovim.
(If Longhand was installed without the scripts, only `init.lua` is written;
copy the scripts next to it, or run `nvim -l init.lua install` with Neovim 0.12+.)

On a machine without Longhand this is a fresh install; otherwise the file is
imported as a new generation (with a `generations/` folder from `--history`, if
present). Either way the target gets the same Neovim and plugins; language
tools install there the first time each language is opened.

---

## Keymaps

<p align="right"><a href="#quick-links">↑ Back to links</a></p>

`<leader>` stands for the leader key, `,` by default (`leader` in
[Settings](#settings)): `<leader>ff` means `,` then `ff`.

### Global (Normal mode)

| Key | Action |
|:--|:--|
| `-` | Oil (edit the parent directory as a buffer) |
| `<C-]>` | Go to definition (LSP, else tags) |
| `<C-h>` `<C-j>` `<C-k>` `<C-l>` | Window left / down / up / right |
| `<C-Left>`, `<C-Right>` | Window left / right (for terminals that eat `<C-h>`/`<C-l>`: [Terminal](#terminal)) |
| `<C-p>` | Find files |
| `<C-\>` | Toggle floating terminal |
| `<F2>` / `<F3>` | Previous / next buffer |
| `<F5>` | Debug: start or continue (fetches the adapter on first use) |
| `<F6>` | Run current file |
| `<F7>` | Run project (Cargo, Go module, CMake, Make, npm, Maven or Gradle; else the file) |
| `<F9>` | Toggle breakpoint |
| `<F10>` / `<F11>` / `<F12>` | Step over / into / out |
| `]h` / `[h` | Next / previous git change (in files tracked by git) |
| `mm` | Highlight this line; on a highlighted line, clear it. A highlight moves with its line as you edit and lasts until Neovim exits. Mark `m` gives way to it; `ma`, `mb` and the other marks are unchanged |
| `m<Space>` | Clear every highlighted line in this buffer |
| `<leader><leader><Space>` | Clear search highlight |
| `<leader><leader>ev` | Edit `init.lua` |
| `<leader>aa` | Agent terminal, outside tmux ([Working with AI agents](#working-with-ai-agents)) |
| `<leader>as` | Send this file to the agent (Visual mode: the selected lines) |
| `<leader>at` | Choose the agent: in tmux its pane, otherwise which agent `<leader>aa` runs |
| `<leader>cg` | Toggle column guides (80/100/120) |
| `<leader>db` | Conditional breakpoint |
| `<leader>dr` | Debug REPL |
| `<leader>du` | Debug UI toggle |
| `<leader>e` | File explorer (neo-tree; closes itself when a file is opened) |
| `<leader>f` | Format buffer |
| `<leader>fb` | Buffers |
| `<leader>fc` | Toggle cursor cross (cursorline + cursorcolumn) |
| `<leader>ff` | Find files |
| `<leader>fh` | Help tags |
| `<leader>fo` | Recent files |
| `<leader>gd` | Review uncommitted changes: every changed file in one tab (again: close) |
| `<leader>gD` | Review a branch against its base (asks, e.g. `main...HEAD`; again: close) |
| `<leader>gg` | Commit graph with its branch lines (again: close) |
| `<leader>gl` | Commit history: commits listed below, the chosen one's diffs above (again: close) |
| `<leader>gL` | Commit history of this file (again: close) |
| `<leader>hp` | Preview this git change (old and new lines) |
| `<leader>hr` | Undo this git change (`u` brings it back) |
| `<leader>hb` | Who changed this line, in which commit |
| `<leader>hB` | Mark changes since the last push instead of the last commit (again: back) |
| `<leader>ig` | Toggle indent guides |
| `<leader>nf` | Generate a file header comment (neogen) |
| `<leader>ng` | Generate a doc comment for the symbol under the cursor (neogen) |
| `<leader>o` | Outline (symbols) |
| `<leader>ql` | Restore last session |
| `<leader>qs` | Restore session for this directory |
| `<leader>rg` | Live grep |
| `<leader>tf` | Toggle format-on-save |
| `<leader>u` | Undo tree (built into Neovim 0.12) |

### When a language server is attached

| Key | Action |
|:--|:--|
| `<C-]>` | Go to definition |
| `gr` | References |
| `gy` | Type definition (falls back to definition) |
| `gI` | Implementation (falls back to definition) |
| `K` | Hover documentation |
| `[g` / `]g` | Previous / next diagnostic (also `[d` / `]d`) |
| `gl` | Diagnostics of the current line |
| `<leader>rn` | Rename symbol |
| `<leader>ca` | Code action (Normal and Visual mode) |
| `<leader>ch` | Switch between source and header (clangd) |

`gr`, `gy` and `gI` open a picker when there are several results and jump
straight there when there is one.

### Insert, terminal and completion

| Mode | Key | Action |
|:--|:--|:--|
| Insert | `<Left>` at column 1 | Move to the end of the previous line |
| Insert | `<Right>` at end of line | Move to the start of the next line |
| Insert | `<CR>` | Accept the selected completion item; with none selected, a plain newline |
| Insert | `<Tab>` / `<S-Tab>` | In a snippet: next / previous field, even with the menu open (pick items there with `<Up>` / `<Down>`); otherwise: next / previous item. A snippet ends once the cursor leaves it or you press `<Esc>` ([`snippet_tab`](#settings)) |
| Insert | `<Up>` / `<Down>` | Previous / next item while the menu is open |
| Insert | `<C-Space>` | Open completion / toggle documentation |
| Insert | `<C-k>` | Toggle signature help |
| Insert | `filehdr` | Snippet: file header for C, C++ and assembly |
| Command line | `<Tab>` / `<S-Tab>` | Complete: next / previous item, starting with the first |
| Command line | `<C-e>` | Close the completion menu, keeping what you typed (`<Esc>` leaves the command line) |
| Command line | `<Left>` / `<Right>` | While the menu is open: previous / next item (close it with `<C-e>` to move the cursor) |
| Terminal | `<Esc>` | Back to Normal mode (inside the fuzzy finder, `<Esc>` closes it; in the agent terminal of `<leader>aa`, `<Esc>` goes to the agent and `<C-q>` returns) |

The sign column marks lines changed since the last commit: green `┃` added,
blue `┃` changed, `_` lines deleted below. It follows your typing, before any
save. After `<leader>hB` it marks everything not yet pushed, committed or not.

### More keys

Defaults of Neovim and the plugins, unchanged by Longhand but worth knowing.
Oil, the file tree, `:Git` and which-key list all of theirs with `g?` or `?`.

| Where | Key | Action |
|:--|:--|:--|
| Diff mode (`nvim -d a b`) | `]c` / `[c` | Next / previous difference |
| | `do` / `dp` | Take this difference from / put it into the other window |
| | `:diffupdate` | Compare again after edits |
| Folds | `za` / `zR` / `zM` | Toggle this fold / open all / close all |
| Comments | `gcc` / `gc{motion}` | Comment or uncomment a line / a range (Visual: `gc`) |
| Surround | `ysiw"` | Surround the word with `"` |
| | `cs"'` / `ds"` | Change `"` to `'` / delete the surrounding `"` |
| | Visual `S"` | Surround the selection with `"` |
| Lists | `[q` / `]q` | Previous / next quickfix item (e.g. grep results) |
| | `[b` / `]b` | Previous / next buffer |
| Links | `gx` | Open the link under the cursor in the browser |
| Finder (`<leader>ff`, `<leader>rg`, …) | `<C-v>` / `<C-s>` / `<C-t>` | Open in a vertical split / horizontal split / tab |
| Review (`<leader>gd`, `<leader>gD`) | `<Tab>` / `<S-Tab>` | Next / previous changed file |
| | `<C-l>` / `<C-h>` | From the file list into the diff, from one side to the other, and back |
| | `<leader>e` / `<leader>b` | Back to the file list / hide or show it |
| | `]c` / `[c` | Next / previous difference in the side-by-side diff |
| | `zl` / `zh` | Scroll long lines sideways, both sides together |
| | `-` / `R` (in the file list) | Stage or unstage the file / refresh the list |
| | `g?` | All of its keys |
| Graph (`<leader>gg`) | `<CR>` / `a` | Open the commit under the cursor / show every branch |
| | `<C-n>` / `<C-p>`, `g?` | Next / previous commit, all of its keys |
| History (`<leader>gl`, `<leader>gL`) | `j` / `k`, `<CR>` | Move through commits and their files / show the diff under the cursor |
| | `za` | Show or hide a commit's files |
| | `<Tab>` / `<S-Tab>` | Next / previous file's diff |
| | `<C-k>` / `<C-j>` | From the list into the diff above, and back (`<C-l>` / `<C-h>` between its sides) |
| | `<leader>e` / `<leader>b` | Back to the list / hide or show it |
| | `]c` / `[c`, `zl` / `zh` | Next / previous difference in the diff above (`]h` / `[h` work only in files on disk); scroll sideways |
| `:Git` status window | `s` / `u` | Stage / unstage the file under the cursor |
| | `=` / `dv` | Show the changes inline / side by side |
| | `cc` | Commit |
| Oil (`-`) | `Enter` / `-` | Open / go to the parent directory |
| | Rename or delete lines, then `:w` | Rename or delete the files |
| | `` ` `` / `g~` | Make the directory shown the current directory (`g~`: of this tab only) |
| File tree (`<leader>e`) | `a` / `d` / `r` | New / delete / rename |
| | `.` | Make the folder under the cursor the root of the tree and the current directory (of this tab) |
| Anywhere | `<leader>` then wait | which-key lists every `<leader>` key |

**What the history compares.** In `<leader>gl` and `<leader>gL` the two
windows above show the commit under the cursor in the list below: on the left
its parent, the file before the commit; on the right the commit itself, the
file after it. Both come from your local repository, not from the remote and
not from the file on disk. Uncommitted changes are in `<leader>gd`; commits on
the remote appear only after `git fetch`. The first commit has nothing on the
left; a merge commit is compared with its first parent.

**Diffs do not wrap.** In the review and history tabs, long lines run past the
edge of the window instead of wrapping, so the two sides stay aligned line by
line; `zl` / `zh` scroll both sides sideways together. Inside these tabs,
`<leader>e` goes to their file list rather than the file tree.

**Which repository.** The review and history keys work in the repository of
the current file, or of the current directory when the buffer is not a file in
one; `.` in the file tree changes the current directory. One history view
(`<leader>gl`, `<leader>gL`, `<leader>gg`) and one branch review
(`<leader>gD`) are open at a time, and each belongs to the tab it was opened
from: the key pressed there, or inside the view, closes it; pressed in any
other tab, it opens one for the file there in its place. `<leader>gd` opens
one review per repository. Closed from inside, any of these views returns you
to the tab it was opened from.

### Start screen

`nvim` without a file shows the logo above and a one-key menu:

```
  f  Find file        r  Recent files     g  Grep text
  s  Restore session  e  File explorer    c  Edit config
  d  Doctor           u  Plugins          q  Quit
```

In a narrow window (a tmux pane, say) the menu takes two columns or one, and
the logo is left out when it does not fit.

### Clipboard

Locally, `unnamedplus` uses the system clipboard. **Over SSH**, and on a
Linux machine without a clipboard tool (for example after `sudo -i` or `su` on
a server), copying uses **OSC 52**, which places the text on the clipboard of
the computer your terminal runs on; pasting uses an internal cache. The
terminal must support OSC 52, and tmux must let it through
(`set-clipboard`, see [tmux](#tmux)). Hold **Shift** while dragging to use the
terminal's own selection.

---

## Working with AI agents

<p align="right"><a href="#quick-links">↑ Back to links</a></p>

An AI coding agent runs in a terminal of its own; Longhand stays the place
where you read, review and correct what it writes. Any agent that runs in
a terminal works: Longhand starts it, sends it code and shows what it
changed, and treats every agent alike. An agent that only runs in a
browser or a desktop window gets the reloading and the review below, but
no `<leader>as`: there is no prompt to paste into.

**Pointing the agent at code.** Select lines and press `<leader>as`: their place,
such as `src/main.c:L12-L30 `, is pasted into the agent's prompt, without
Enter, so you finish the request in your own words. In Normal mode `<leader>as`
sends the file. The path is written from the agent's directory, the one it
was started in, so it is the path the agent itself would use; a file
outside that directory goes as a full path. The agent reads the lines from
disk, so save first (the message after sending says when there are unsaved
edits). With `agent_send = "code"` in [Settings](#settings) the lines
themselves are sent too, as a code block.

- **In tmux** each agent runs in a pane of its own, as many as you like.
  The first `<leader>as` shows the pane numbers (as `prefix q` does): press the
  agent's number (or click its pane); `Esc` cancels. The message line then
  says what happened (sent, cancelled, or not sent because you chose
  Neovim's own pane). While the numbers show, tmux takes the next key, so
  choose or press `Esc` before any other tmux key. Later sends go to the
  same pane. `<leader>at` lists the panes of every window, to choose one that is
  not on screen or to change the choice.
- **Without tmux**, `<leader>aa` opens one agent in a terminal on the right and
  closes it again; the agent keeps running while the window is closed.
  `<leader>as` sends to it. In this terminal every `Esc` goes to the agent (agents
  use it to interrupt, Codex uses `Esc Esc` to edit the last message);
  `Ctrl+Q` leaves Terminal mode.

**Choosing the agent for `<leader>aa`.** The first `<leader>aa` asks which agent to run;
`<leader>at` (outside tmux) or `:Longhand agent` changes the choice later, and
ends the running agent first if you agree. The choice is remembered
across sessions. The list:

| Agent | Command |
|:--|:--|
| DeepSeek Harness (dsh) | `dsh --profile tui` |
| Codex | `codex` |
| Claude Code | `claude` |
| Gemini CLI | `gemini` |

An agent that is not installed is marked so; choosing it shows where its
installation is described. Add others in [Settings](#settings), each as a
name and the command with its arguments; an entry with a listed name
replaces that one:

```lua
agents = { { "Qwen Code", "qwen" }, { "Kimi Code", "kimi" } },
```

To skip the list altogether, set `agent_cmd` to the command (for example
`agent_cmd = "codex"`).

**Seeing what it changed.** Files the agent writes reload by themselves
within a second. A file you have unsaved edits in is not touched: a message
says so, and `:e!` takes the agent's version, `:w!` keeps yours, or
`:Longhand compare` puts the file as it is on disk (left, read-only) beside
your buffer (right) to merge by hand: `]c` / `[c` move between differences,
`do` takes the disk's version of one into your buffer; then `:w!`, and the
same command closes the comparison. `<leader>gd` shows
every change not yet committed in one tab, the agent's and yours: the files
on the left, each as a side-by-side diff on the right, where you can edit;
`<leader>gd` again closes it. `<leader>gD` reviews a whole branch, such as the one an
agent worked on, against its base.

**An agent in a worktree of its own.** For a longer task, give the agent
its own working copy, on its own branch, the way another person would
work: it cannot touch the files you are editing, and its work comes back
as commits.

```bash
git worktree add ../myproject-agent -b agent/task   # then start the agent there
git merge agent/task                                # after reviewing it with <leader>gD (main...agent/task)
git worktree remove ../myproject-agent
```

`<leader>as` then points the agent at its own copy of the file. The agent does not
see what you have not committed, and each worktree is a full checkout.

**Opening an agent's pane in tmux.** Start the agent in the project's
directory, and from a shell: split, then type the agent's command at the
prompt. Run as `tmux split-window <command>`, the agent gets the
environment of the tmux server, which may lack variables your shell's
startup file sets (a proxy, for instance), and its pane closes when it
exits. A key for a new pane on the left, in the current pane's directory,
in `~/.tmux.conf`:

```
bind A split-window -hb -c "#{pane_current_path}"
```

The other lines worth having in `~/.tmux.conf` are in [tmux](#tmux).

### Notes on particular agents

**DeepSeek Harness (dsh).** `dsh` starts a profile, and the terminal
interface is a plugin you add to the `tui` profile, which `dsh --profile
tui` then runs: install dsh and one of its terminal interface plugins as
described at [deepseek-harness](https://github.com/deepseek-ai/deepseek-harness)
(for example `dsh plugin --profile tui add <plugin>`). If your plugin is
started another way, give that command in `agents` under the same name:
`{ "DeepSeek Harness (dsh)", "<its command>" }`.

**Codex.** Codex keeps a service running after you leave it
(`Disconnected from this task. Any running work continues.`). It keeps the
environment of the terminal that first started it, so a proxy set later
in another terminal or pane does not reach it, and an old one can hold the
port that `codex login` needs. In tmux the pane already keeps the agent
alive, so the service adds nothing. To stop it and keep it from starting
again:

```bash
codex app-server daemon stop
codex features disable daemon_auto_start
```

If `pgrep -af codex` still lists `app-server daemon pid-update-loop`
afterwards, end it with `pkill -f 'app-server daemon pid-update-loop'`.
`codex --no-daemon` runs once without the service; for `<leader>aa`, an entry
`{ "Codex", "codex --no-daemon" }` in `agents` makes Codex end with Neovim.

---

## Commands

<p align="right"><a href="#quick-links">↑ Back to links</a></p>

Everything that manages Longhand itself is one command, `:Longhand`, followed by
a subcommand. `:Longhand` alone lists them; `Tab` completes the subcommand and
then its arguments (generations, languages, directories).

| Command | Purpose |
|:--|:--|
| `:Longhand doctor` | Generation state and history; what is installed, where it came from (system / Mason / sandbox), and what is missing — with the command to fix it |
| `:Longhand install [lang… \| all]` | Provision languages now (no argument: the current buffer's language) |
| `:Longhand prewarm [dir]` | Scan a directory and provision every language found in it |
| `:Longhand update [vX.Y.Z]` | Move to the newest (or the named) release of Longhand as a candidate, keeping your own changes ([Generations](#generations)) |
| `:Longhand update-unsafe [--all \| vX.Y.Z]` | Try upstream's newest Neovim and plugins, unproven, as a candidate: chosen in a checklist, all of them, or only another Neovim |
| `:Longhand diff` | What the live state changes against the generation in effect |
| `:Longhand pin` | Record the live state as a new generation |
| `:Longhand rollback` | Return to the generation in effect |
| `:Longhand switch <generation>` | Switch to a stored generation |
| `:Longhand export [dir] [--history]` | Export the generation in effect |
| `:Longhand add <owner/repo \| git URL>` | Declare and install a new plugin ([Plugins](#plugins)); `:Longhand pin` locks it after you have tried it |
| `:Longhand agent` | Choose the AI agent `<leader>aa` runs outside tmux ([Working with AI agents](#working-with-ai-agents)) |
| `:Longhand compare` | Compare the buffer with the file on disk, side by side, to merge by hand (again: close) |
| `:Longhand sync` | Bring the plugins in line with the `LOCK`, fetch `rg`, `fd` and `fzf`, and rebuild parsers after a Neovim change (run for you after install and switches) |
| `:Longhand uninstall` | Remove Longhand; keep its state in the trash or delete it |
| `:ColumnGuidesToggle` / `On` / `Off` | Column guides |
| `:LspInfo` | Alias for `:checkhealth vim.lsp` |
| `:Mason`, `:Lazy` | Package and plugin managers |

From a terminal: `nvim -l init.lua install`, and, with Longhand's own Neovim
and the installed file (`~/.local/bin/nvim -l ~/.config/nvim/init.lua …`):
`update [vX.Y.Z]` (the same as `:Longhand update`), `uninstall`, `help`.

```bash
nvim --clean file.c               # stock Neovim: no configuration, no plugins
NVIM_APPNAME=nvim-orig nvim       # your previous configuration (if you had one)
```

To have `crontab -e`, `sudoedit` and other programs open Longhand, see
[Shell startup file](#shell-startup-file).

---

## Languages

The first time you open a file of a language, the IDE sets that language up in
the background: syntax highlighting, language server, formatter. A tool you
installed yourself always wins; the rest comes through **Mason**, at its latest
version. To update a language tool later, or to go back to an older version,
use `:Mason`. The statusline shows `⟳ name` during downloads; later opens cost
nothing.

| Layer | Examples | Who provides it |
|:--|:--|:--|
| ① The compiler or interpreter you write code with | gcc, python3, cargo, go, php, your project's JDK | **You** |
| ② IDE tooling | every LSP server, formatter, debug adapter, `tree-sitter` CLI | **Longhand, automatically**, via Mason |
| ③ Runtimes the tooling needs | Node.js LTS (web language servers), JDK 21 (jdtls) | **Longhand, automatically**: portable builds on `PATH` for Neovim only |
| ④ System packages | C compiler, `unzip`, `python3-venv` | **You, with one keypress**: the command is proposed and runs only if you agree |

The portable JDK is given to jdtls only (via its `JAVA_HOME`); your projects
keep their own JDK. `ripgrep`, `fd` and `fzf` are installed during setup if
missing.

**Debug adapters** (codelldb, debugpy, delve) download on the first `<F5>` in a
language. `debug = false` in `SETTINGS` disables debugging.

| Language | Server | Formatter | Debug | Needs (layer ①/③) |
|:--|:--|:--|:--|:--|
| C / C++ / CUDA | clangd | clang-format | codelldb | Python (for Mason's clang-format, if you have no system one) |
| Python | basedpyright | ruff (fix + format) | debugpy | Python 3 with venv |
| Rust | rust-analyzer | rustfmt (from rustup) | codelldb | — |
| Go | gopls | goimports → gofmt | delve | Go |
| Java | jdtls | via jdtls | — | JDK 21 (auto), Python 3 (jdtls launcher) |
| JavaScript / TypeScript | vtsls + eslint | prettier | — | Node.js (auto) |
| HTML / JSP | html + emmet | prettier | — | Node.js (auto) |
| CSS / SCSS / Less | cssls | prettier | — | Node.js (auto) |
| PHP | intelephense | php-cs-fixer | — | PHP, Node.js (auto) |
| Assembly | asm-lsp | — | — | Cargo |
| Lua | lua_ls | stylua | — | — |
| Shell | bashls (+ shellcheck) | shfmt | — | Node.js (auto) |
| JSON / YAML | jsonls / yamlls | prettier | — | Node.js (auto) |
| TOML | taplo | taplo | — | — |
| Markdown | marksman | prettier | — | Node.js (auto) |
| CMake | neocmake | via LSP | — | — |
| Dockerfile | dockerls | — | — | Node.js (auto) |
| XML | lemminx | via LSP | — | — |
| SQL | — | sql-formatter | — | Node.js (auto) |
| Make, Vim script | — | — | — | — (highlighting only) |

- **Indentation**: 2 spaces by default; Python, Rust, Java and PHP use 4; Go uses
  tabs; Makefiles use real tabs. A project's `.editorconfig` always wins.
- **intelephense**'s free tier covers completion, diagnostics and navigation;
  renaming and some refactors need a licence.
- **basedpyright** runs with `typeCheckingMode = "standard"`.

### Adding a language

Add one row to the `LANGS` table in `init.lua`. For example, Zig:

```lua
zig = {
  label = "Zig", ft = { "zig" }, ts = { "zig" },
  lsp = { "zls" },
  tools = { { bin = "zls", mason = "zls", server = "zls" } },
  format = {},                 -- zls formats through the LSP fallback
  indent = { width = 4 },
},
```

Open a Zig file: its tools install the first time, as for every language.
Then `:Longhand pin` keeps the edited `init.lua` as a new generation.

### Formatting on save

Saving formats a file only in a style its project has adopted, so an edit in
someone else's project never turns into a diff of every line:

| Formatter | Runs on save |
|:--|:--|
| gofmt / goimports, rustfmt | Always (one style per language) |
| stylua | With `.stylua.toml` or `stylua.toml` |
| clang-format | With `.clang-format` or `_clang-format` |
| prettier | With a Prettier config file, or a `"prettier"` key in `package.json` |
| ruff | With `ruff.toml`, `.ruff.toml`, or `[tool.ruff]` in `pyproject.toml` |
| taplo, php-cs-fixer, sql-formatter | With `taplo.toml`, `.php-cs-fixer(.dist).php`, `.sql-formatter.json` |
| shfmt | Never (it has no config file of its own) |
| Language server (Java) | With `.settings/org.eclipse.jdt.core.prefs` |

The config file is looked for in the file's folder and every folder above it.
The formatter then follows that file, not the editor's indentation settings.
`<leader>f` formats the current file by hand at any time, with or without a config.

---

## Plugins

Pinned by the `LOCK`; a new release (`:Longhand update`) brings newer ones.

| Area | Plugins |
|:--|:--|
| Look | NeoSolarized (dark), lualine, which-key, indent-blankline, rainbow-delimiters, nvim-web-devicons |
| Finding | fzf-lua, neo-tree, oil, outline |
| Language | nvim-lspconfig, mason, nvim-treesitter, blink.cmp, LuaSnip, friendly-snippets, conform, neogen, nvim-autopairs, nvim-surround |
| Tools | toggleterm, vim-fugitive, gitsigns, diffview, vim-flog, persistence |
| Debug | nvim-dap, nvim-dap-ui, nvim-nio |

### Adding and removing plugins

Plugins are git repositories, mostly on GitHub (see awesome-neovim or dotfyle.com).

```vim
:Longhand add folke/zen-mode.nvim           " or a full git URL
```

`:Longhand add` verifies the repository, adds a spec between the `@@PLUGINS BEGIN` /
`@@PLUGINS END` markers in `init.lua` (keep the markers), installs the plugin
and opens the spec. Most Lua plugins need `setup()`: uncomment `opts = {}` and
add options from the plugin's documentation, then restart.

The plugin is **not locked** until `:Longhand pin`. `:Longhand rollback` removes it again;
the edited `init.lua` is kept in `rejected/`.

To **remove** a plugin, delete its spec, restart and `:Longhand pin`; `:Longhand sync`
deletes its directory.

---

## Settings

The `SETTINGS` table near the top of `init.lua`:

| Setting | Default | Meaning |
|:--|:--|:--|
| `leader` | `","` | Leader key |
| `format_on_save` | `true` | Initial state; toggle at runtime with `<leader>tf`. Applies only where the project has adopted the formatter ([Formatting on save](#formatting-on-save)) |
| `snippet_tab` | `true` | In a snippet, `<Tab>` / `<S-Tab>` move between fields even while the completion menu is open, and the snippet ends once the cursor leaves it or you return to Normal mode. `false`: they pick from the menu first, and a snippet stays active after you leave it |
| `debug` | `true` | Include debugging; adapters still download only on first `<F5>` |
| `auto_install` | `true` | Fetch tooling on first sight of a language |
| `python_provider` | `false` | Enable only for legacy remote plugins that need pynvim |
| `ui2` | `false` | Neovim 0.12's experimental message UI (removes "Press ENTER" prompts) |
| `agent` | `true` | The `<leader>a` keys for AI agents ([Working with AI agents](#working-with-ai-agents)) |
| `agent_send` | `"location"` | What `<leader>as` sends: `"location"` (file and lines) or `"code"` (the lines too) |
| `agent_cmd` | `""` | The command `<leader>aa` runs outside tmux, arguments separated by spaces (e.g. `"codex"`); empty: chosen from a list |
| `agents` | `{}` | More agents for that list: `{ { "Qwen Code", "qwen" } }`; a listed name replaces that entry |
| `github` | `https://github.com` | Mirror prefix for plugins, Mason downloads and portable tools |
| `github_raw` | `https://raw.githubusercontent.com` | Where `:Longhand update` downloads a release's `init.lua` from |
| `repo` | `smartcub/longhand` | The repository whose releases `:Longhand update` follows |
| `neovim_releases` | `https://github.com/neovim/neovim/releases/download` | Where Neovim builds are downloaded from |
| `node_dist` | `https://nodejs.org/dist` | Mirror for the portable Node.js |
| `adoptium_api` | `https://api.adoptium.net` | Source of the portable JDK 21 |

Changing a setting counts as an *unpinned change* until `:Longhand pin`. Do not edit
the `LOCK` table by hand; `:Longhand pin` writes it.

---

## Files and directories

| | Linux / macOS | Windows |
|:--|:--|:--|
| config (`init.lua` only) | `~/.config/nvim` | `%LOCALAPPDATA%\nvim` |
| data (plugins, Mason, parsers, runtimes, generations, records) | `~/.local/share/nvim` | `%LOCALAPPDATA%\nvim-data` |
| state (sessions, undo, shada) | `~/.local/state/nvim` | `%LOCALAPPDATA%\nvim-data` |
| cache | `~/.cache/nvim` | `%TEMP%\nvim` |
| Neovim builds | `~/.local/opt/longhand/nvim-<version>`, `current` → the live one | `%LOCALAPPDATA%\longhand\…` (a junction for `current`) |
| the `nvim` command | `~/.local/bin/nvim` → `current/bin/nvim` | user `PATH` entry `…\longhand\current\bin` |

(`XDG_CONFIG_HOME` and friends are honoured, as Neovim honours them.)

### Your previous configuration

On first install, existing Neovim directories are **renamed, never deleted**:

```
~/.config/nvim        ->  ~/.config/nvim-orig
~/.local/share/nvim   ->  ~/.local/share/nvim-orig
~/.local/state/nvim   ->  ~/.local/state/nvim-orig
~/.cache/nvim         ->  ~/.cache/nvim-orig
```

These are the directories of the application name `nvim-orig`, so the old
setup still runs:

```bash
NVIM_APPNAME=nvim-orig nvim     # your previous configuration, plugins and history
```

If both `nvim` and `nvim-orig` exist, the installer stops instead of
overwriting anything.

### clangd's index

In a C/C++ project the IDE makes `<project>/.cache` a link into
`~/.cache/nvim/clangd-index/`, so clangd's index stays out of your project, and
adds `/.cache` to `.git/info/exclude` (never committed). An existing real
`.cache` is left alone; uninstalling removes the links.

---

## Troubleshooting

Start with **`:Longhand doctor`**. Then:

| Symptom | Cause and fix |
|:--|:--|
| `nvim` still starts another Neovim after installing | Open a new terminal (or `exec $SHELL -l`). `type -a nvim` lists every `nvim` in `PATH` order; the first must be `~/.local/bin/nvim`. If you declined the startup-file line, add `~/.local/bin` to `PATH` yourself. Windows: a system-wide Neovim comes first on `PATH`; remove it ([What installing changes](#what-installing-changes)) |
| `install.ps1` "cannot be loaded because running scripts is disabled" | Start it with `powershell -ExecutionPolicy Bypass -File install.ps1` ([Local install](#local-install)) |
| An install printed `Nvim: Caught deadly signal 'SIGINT'` | Expected after Ctrl+C; the install was reverted ([Cancelling](#cancelling)) |
| `curl: (35) … SSL_ERROR_SYSCALL in connection to github.com:443`, "Operation too slow", or "no answer from github.com" | GitHub cannot be reached from this network ([Network access](#network-access)) |
| The install stops at apt's "Waiting for cache lock" | Ubuntu's automatic updates hold the package lock (common right after a fresh install); the script waits up to 10 minutes |
| `:Longhand update` says "Unpinned changes" | It starts from a pinned state: `:Longhand pin` keeps your changes, `:Longhand rollback` drops them; then run it again |
| `install.sh` says "no terminal to ask on" | It runs without a terminal (CI, cron): add `--yes` |
| The Neovim download fails with "GLIBC_2.xx not found" | This Linux is older than the official builds support; Ubuntu 22.04 or newer works |
| `:Longhand pin` says to restart first | A candidate's Neovim is in place but not yet running; restart, try it, then pin |
| `:Longhand export` warns about unpinned changes | It exported the last pinned generation; `:Longhand pin` first if the changes should travel |
| A language says “partly ready” | `:Longhand doctor` lists each problem under that language. Fix it, then `:Longhand install <lang>` |
| Python never gets a language server | `python3-venv` is missing: `sudo apt install python3-venv`, then `:Longhand install python` |
| “the Mason registry could not be downloaded” | Mason reaches `api.github.com`. Check the network; `:MasonUpdate` retries |
| A language tool's new version misbehaves | `:Longhand doctor` shows the installed version; `:MasonInstall name@version` installs an older one |
| A finder key (`f`, `r`, `g`, `<C-p>` …) says “fzf could not be downloaded” | The finders need the `fzf` program. Check the network and press the key again, or install `fzf` with your package manager |
| No syntax colours after a switch or update | Parsers are rebuilt for the new Neovim on the next start; this needs a C compiler. `:Longhand sync` retries |
| No language server for C/C++ | clangd needs `compile_commands.json` (below). On Linux arm64 Mason has no clangd; the IDE offers `apt-get install clangd` |
| `rust-analyzer` is “found” but does nothing | rustup's proxy exists without the component: `rustup component add rust-analyzer` |
| Copy over SSH does not reach your laptop | The terminal must support OSC 52 ([Terminal](#terminal)) and tmux must let it through ([tmux](#tmux)). Tabby drops copies longer than about 750 bytes |
| Colours look wrong in tmux (a grey background instead of dark blue) | tmux reduces colours to 256 unless told the terminal has more: the first two lines in [tmux](#tmux). `:Longhand doctor` checks this |
| In tmux, the review (`<leader>gd`) does not refresh when you come back from the agent | `focus-events` is off in tmux ([tmux](#tmux)); `R` refreshes by hand |
| Right-click → Copy also pastes text after the cursor | The terminal pastes on right-click, and the paste lands in the file once the menu closes. In Tabby, turn the right click off ([Terminal](#terminal)) |

### `compile_commands.json` for C/C++

- CMake: `cmake -DCMAKE_EXPORT_COMPILE_COMMANDS=ON …` (`<F7>` does this for you)
- Make: `bear -- make`
- Meson / Ninja: produced by default in the build directory

With no server attached, `<C-]>` falls back to `ctags -R` output.

---

## Authors

- **Rocky** — author
- ChatGPT
- Claude

## License

[MIT](../LICENSE): free to use, modify and distribute, including commercially,
provided the copyright notice and license text are retained.

The license covers this repository only. Neovim, plugins and tools downloaded
by the IDE are under their own licenses.
