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
  <a href="#understanding-and-tidying-code">Understanding code</a> ·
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
  the first time you open a file of that language. `<leader>` is the space bar.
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
| Windows | `winget install -e --id` `Git.Git`, `BrechtSanders.WinLibs.POSIX.UCRT` (gcc) and `Python.Python.3.12`. Python must be on `PATH` (the installer's "Add Python to environment variables") |

**The compiler on Windows** is Visual Studio's C++ tools if you have them,
otherwise a 64-bit MinGW gcc: yours, or
[WinLibs](https://winlibs.com) (about 270 MB to download, 950 MB on disk; it also
brings cmake, ninja and gdb). LLVM's clang alone is not enough: it has no C
headers. Longhand sets `CC` only while it builds parsers, and leaves a `CC` of
your own alone. On Windows arm64 parsers cannot be built yet: colours come from
regular expressions there.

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
  ([Keymaps](#keymaps)).
- If `<C-Space>` does not open the completion menu, something takes it before
  Neovim: the switch between input methods (Windows, macOS) or a hotkey of the
  terminal (Tabby's "Toggle window"). `<C-n>` opens the menu too.
- **Windows**: use Windows Terminal. In the old console (conhost) the
  installer's warnings are not shown in red.
- **Tabby**:
  - It drops copies longer than about 750 bytes over OSC 52: hold **Shift**
    and select with the mouse instead.
  - Set Settings → Terminal → Mouse → Right click to **Off**. Otherwise
    right-click → Copy also pastes the text after the cursor, once the menu
    closes. "Paste if no selection, else copy" pastes too, because text
    selected in Neovim is not the terminal's own selection.
  - When you come back to its window in Insert mode, the cursor may be a block
    instead of a bar ([Tabby issue
    9028](https://github.com/Eugeny/tabby/issues/9028)). Only the shape is
    wrong; it is right again at the next change of mode.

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
| `:Longhand update v1.2.0` | The same, to that release (`:Longhand update` alone opens a menu to pick one, see below) |
| `:Longhand update-unsafe` | Try what is newer **upstream**, unproven: choose in a checklist among Neovim and each plugin. `--all` takes everything; `vX.Y.Z` changes only Neovim (crossing a minor version asks first). A Neovim older than this `init.lua` runs on (0.13) is refused: `:Longhand update vX.Y.Z` goes back to a release made for it |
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

**Choosing a release.** `:Longhand update` opens a small menu at once: `Update to:
newest ▾`. The list of releases is fetched in the background and never holds the
menu up; once it is there, the line names the newest. `Enter` starts the update: the
newest, unless you picked another (it does not wait for the list). `Tab`, `Down` or
a click on the line lists the releases, newest first, with the one you have marked;
`Enter` or a click picks one, `Tab` or `Esc` closes the list. `q` or a click outside
closes the menu at any time (`Esc` too, once the list is closed), back to where you
were, and stops the fetch. With `update_menu = false` it goes straight to the
newest, as before 2.1.0; `:Longhand update vX.Y.Z` never shows the menu.

**The `:Longhand update` window.** The update runs in a floating window that names
the newest release and shows its progress; the editor stays usable meanwhile. Any
question it asks is answered there. Its title shows the time so far. `Ctrl+C` in
the window cancels and puts everything back as it was, a half-finished download
included; so does quitting Nvim while it runs. When it ends, the window keeps its full output
until you press `q` (or `Esc`, or any key while the cursor still blinks in it)
or move to another window, and the command line shows the result in one line. If
GitHub does not answer, it stops after about 20 seconds (a download after
about 40) with the reason, instead of waiting forever.

**The `:Longhand update-unsafe` checklist.** `Space` ticks the item under the cursor,
`a` ticks all, `n` none, `Enter` updates the ticked items, `q` cancels. Nothing
is ticked at first; ticking a plugin also ticks the plugins it depends on.

**How many are kept.** The newest 10 generations stay (`keep_generations` in
[Settings](#settings); `false` keeps all), and so do the newest 10 `init.lua`
files set aside in `longhand/rejected/`. Older ones are removed at the end of a
pin, a switch or a rollback, an install or an import, with one line saying how
many. The generation in effect and the one before it are never removed.
Files that differ only in the time they were pinned are the same state, so one
of them is kept: pinning a setting back and forth does not use up the ten, and
an `init.lua` a generation already holds is not set aside.

`:Longhand doctor` shows the release, the state and why, the generation in effect,
how many generations are stored, recent history, and the version of each installed language tool.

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

`<leader>` stands for the leader key, the space bar by default (`leader` in
[Settings](#settings)): `<leader>ff` means the space bar, then `ff`.

Keys come in families: the first key says what kind of thing the rest does.
Press `<leader>` and wait to see the families with these names; press one of
them and wait to see its keys.

<!-- keys:families -->
| Family | For |
|:--|:--|
| `<leader>a` | the AI agent |
| `<leader>b` | buffers |
| `<leader>c` | code: who calls what, parent classes and subclasses, includes, source / header, formatting, trailing whitespace ([Understanding and tidying code](#understanding-and-tidying-code)) |
| `<leader>d` | debugging |
| `<leader>f` | files: find, recent |
| `<leader>g` | git: review and history |
| `<leader>h` | git: the changes in this file |
| `<leader>l` | the configuration, and help: init.lua, help, keys, commands |
| `<leader>n` | doc comments (neogen) |
| `<leader>q` | sessions |
| `<leader>s` | search the project: text, the word under the cursor, diagnostics, TODOs |
| `<leader>t` | switching things on and off |
| `<leader>x` | lists: quickfix and location list |
| `m` | your highlighted lines |
| `gr` | the language server: references, definitions, rename … (Neovim's own family) |
| `]` / `[` | next / previous: change, diagnostic, buffer, list item |
| `<F5>–<F11>` | running and debugging |
<!-- /keys:families -->

Every key Longhand sets, by family. `(language server)` marks keys that
exist only in buffers with a language server; the git-change keys exist only
in files tracked by git. Your own keys replace these through `keys` in
[Settings](#settings), and a [keymap scheme](#keymap-schemes) replaces many at once.

<!-- keys:all -->
### Files

| Key | Action |
|:--|:--|
| `<C-p>` `<leader>ff` | Find files |
| `<leader>fr` | Recent files |
| `<leader>e` | File tree (neo-tree; closes itself when a file is opened; `.` there makes a folder the current directory) |
| `-` | Oil: edit the parent directory as a buffer (`` ` `` there makes it the current directory) |

### Search

| Key | Action |
|:--|:--|
| `<leader>sg` | Search the text of every file under the current directory, as you type |
| `<leader>sw` (also Visual) | Search the files for the word under the cursor (Visual mode: the selected text) |
| `<leader>/` | Fuzzy search the lines of this buffer |
| `<leader>s/` | Fuzzy search the lines of every open buffer, unsaved changes included |
| `<leader>sd` | The diagnostics (errors, warnings) of every open buffer |
| `<leader>st` | List the TODO, FIXME, XXX, HACK, BUG, NOTE and WIP words in the files under the current directory |
| `<leader>sr` | Resume the last search |
| `<Esc>` | Clear search highlight |

### Buffers

| Key | Action |
|:--|:--|
| `<leader>bb` | The open buffers |
| `<leader>bo` | Close the other buffers, except those with unsaved changes, those on screen, and terminals |

### Windows

| Key | Action |
|:--|:--|
| `<C-h>` | Window left |
| `<C-j>` | Window down |
| `<C-k>` | Window up |
| `<C-l>` | Window right |
| `<C-Left>` | Window left, for terminals that eat `<C-h>` ([Terminal](#terminal)) |
| `<C-Right>` | Window right, for terminals that eat `<C-l>` ([Terminal](#terminal)) |

### Terminals

| Key | Action |
|:--|:--|
| `<C-\>` (also Insert, Terminal) | Toggle floating terminal |
| `<Esc>` (Terminal) | Leave Terminal mode (inside the fuzzy finder, `<Esc>` closes it instead) |

### Understanding and tidying code (keys)

| Key | Action |
|:--|:--|
| `grr` | References: a list when there are several, a jump when there is one (language server) |
| `grd` | Definition: a list when there are several (`<C-]>` jumps to the first) (language server) |
| `grD` | Declaration (language server) |
| `gri` | Implementation; where the language server has none, the definition |
| `grt` | Type definition; where the language server has none, the definition |
| `gO` | Symbols of this file (language server) |
| `gW` | Find a function, type or variable in the project by name (language server) |
| `<leader>cc` | Who calls this function (language server) |
| `<leader>cd` | What this function calls (language server) |
| `<leader>cp` | Parent classes (language server) |
| `<leader>cs` | Child classes, or subclasses (language server) |
| `<leader>ci` | Files that `#include` this one (searches the current directory) |
| `<leader>ch` | Switch source/header (clangd) |
| `<leader>o` | Outline: the symbols of this file in a side bar that follows the cursor (again: close) |
| `<leader>cf` | Format buffer |
| `<leader>cw` | Remove trailing whitespace in the buffer (`u` brings it back) |
| `<leader>cw` (Visual) | Remove trailing whitespace in the selected lines |

### Editing

| Key | Action |
|:--|:--|
| `<leader>u` | Undo tree (built into Neovim) |
| `<leader>ng` | Generate a doc comment for the symbol under the cursor (neogen) |
| `<leader>nf` | File header at the top: `filehdr` in C, C++ and assembly, neogen's elsewhere |
| `p` (also Visual) | Paste after the cursor (Neovim's `p`, remembered for `[y` / `]y`) |
| `P` (also Visual) | Paste before the cursor (Neovim's `P`, remembered for `[y` / `]y`) |
| `[y` | Right after a paste: put the yank before it in its place (again: older still) |
| `]y` | Right after a paste: put the yank after it in its place |
| `<leader>p` | Pick from what you yanked and deleted, kept across sessions, and paste it |

### Your highlighted lines

| Key | Action |
|:--|:--|
| `mm` | Highlight this line; on a highlighted line, clear it. A highlight moves with its line as you edit and lasts until Neovim exits. Mark `m` gives way to it; `ma`, `mb` and the other marks are unchanged |
| `m]` | Next highlighted line (past the last, back to the first) |
| `m[` | Previous highlighted line |
| `m/` | List the highlighted lines in the location list |
| `m<Space>` | Clear the highlighted lines in this buffer |

### Lists

| Key | Action |
|:--|:--|
| `<leader>xq` | Open or close the quickfix list: one for the whole editor (grep results, compiler errors) |
| `<leader>xl` | Open or close the location list: one per window, for this file (`m/` fills one) |

### Toggles

| Key | Action |
|:--|:--|
| `<leader>tf` | Toggle format-on-save |
| `<leader>tc` | Toggle column guides (80/100/120) |
| `<leader>ti` | Toggle indent guides |
| `<leader>tx` | Toggle cursor cross (line/column) |
| `<leader>th` | Toggle inlay hints: parameter names and inferred types, from the language server |
| `<leader>ts` | Toggle highlighting the symbol under the cursor where else it is used (reads and writes apart) |
| `<leader>tt` | Toggle the enclosing function (and block) kept at the top of the window |

### Completion

| Key | Action |
|:--|:--|
| `<CR>` (Insert) | Accept the selected completion item; with none selected, a plain newline |
| `<Tab>` (Insert) | With the menu open: next item; otherwise, in a snippet: next field ([Completion in a snippet](#completion-in-a-snippet)) |
| `<S-Tab>` (Insert) | With an item selected: previous item; otherwise, in a snippet: previous field |
| `<Down>` (Insert) | Next item while the menu is open |
| `<Up>` (Insert) | Previous item while the menu is open |
| `<C-Space>` (Insert) | Open completion / toggle its documentation |
| `<C-n>` (Insert) | Open completion; with the menu open: next item. For when an input method or the terminal keeps `<C-Space>` |
| `<C-p>` (Insert) | Open completion; with the menu open: previous item |
| `<C-e>` (Insert) | Close the completion menu |
| `<C-b>` (Insert) | Scroll the item's documentation up |
| `<C-f>` (Insert) | Scroll the item's documentation down |
| `<C-s>` (Insert) | Show or hide the parameters of the function being called (it also opens by itself after `(`) |

### Git

| Key | Action |
|:--|:--|
| `]c` | Next git change (in a diff window: the next difference, as in Neovim) |
| `[c` | Previous git change (in a diff window: the previous difference) |
| `<leader>hp` | Preview this git change (old and new lines) |
| `<leader>hr` | Discard this git change: back to the last commit (`u` restores it) |
| `<leader>hb` | Who changed this line, in which commit |
| `<leader>hB` | Mark changes since the last push instead of the last commit (again: back) |
| `<leader>gd` | Review uncommitted changes: every changed file in one tab (again: close) |
| `<leader>gD` | Review a branch against its base (asks, e.g. `main...HEAD`; again: close) |
| `<leader>gl` | Commit history: commits listed below, the chosen one's diffs above (again: close) |
| `<leader>gL` | Commit history of this file (toggle) |
| `<leader>gg` | Commit graph with its branch lines (again: close) |

### Running and debugging

| Key | Action |
|:--|:--|
| `<C-F5>` `<leader>r` | Run without the debugger: the project (Cargo, Go module, CMake, Make, npm, Maven or Gradle), else this file; CMake and Make build first |
| `<F7>` | Build the project with its build system, which decides what to rebuild; else compile this C, C++ or Rust file |
| no key: `:Project clean` | Clean the build with the build system's own command (make clean, cargo clean …) |
| no key: `:Project rebuild` | Rebuild (clean, then build) |
| no key: `:Project target` | Pick again the program Debug starts, and in a CMake or Make project the one Run starts (kept for this session) |
| `<F5>` | Debug: start or continue (fetches the adapter on first use); in a CMake, Make or Cargo project, builds first |
| `<S-F5>` `<leader>dt` | Debug: stop |
| `<F9>` `<leader>db` | Debug: toggle breakpoint |
| `<leader>dB` | Debug: conditional breakpoint |
| `<F10>` | Debug: step over |
| `<F11>` | Debug: step into |
| `<S-F11>` `<leader>do` | Debug: step out |
| `<leader>dr` | Debug: REPL |
| `<leader>du` | Debug: UI toggle |

### AI agent

| Key | Action |
|:--|:--|
| `<leader>as` | Send this file to the agent |
| `<leader>as` (Visual) | Send the selection to the agent |
| `<leader>at` | Choose the agent: in tmux its pane, otherwise which agent `<leader>aa` runs |
| `<leader>aa` | Agent terminal, outside tmux ([Working with AI agents](#working-with-ai-agents)) |
| `<Esc>` (Terminal) | In the agent terminal: `<Esc>` goes to the agent |
| `<C-q>` (Terminal) | In the agent terminal: leave Terminal mode |

### Sessions

| Key | Action |
|:--|:--|
| `<leader>qs` | Restore session (this directory) |
| `<leader>ql` | Restore last session |

### Configuration and help

| Key | Action |
|:--|:--|
| `<leader>le` | Edit init.lua |
| `<leader>lh` | Search Neovim's and the plugins' help |
| `<leader>lk` | Every key that is set, with what it does |
| `<leader>lc` | Every command, to run one |
| `<leader>ls` | Every kind of search fzf-lua has |

### Start screen menu

| Key | Action |
|:--|:--|
| `f` | Find file |
| `r` | Recent files |
| `g` | Grep text |
| `s` | Restore session |
| `e` | File explorer |
| `c` | Edit config |
| `d` | Doctor |
| `u` | Plugins |
| `q` | Quit |
<!-- /keys:all -->

**Function keys with Ctrl or Shift.** Some terminals send `<C-F5>` as
`<F29>`, `<S-F5>` as `<F17>` and `<S-F11>` as `<F23>`; Longhand takes both.
Where a terminal sends neither, or the desktop keeps the key for itself, use
the `<leader>` key beside it in the table.

**Arrow keys at the end of a line.** In Normal and Insert mode, `<Left>` at
the start of a line goes to the end of the line above, and `<Right>` at the
end of a line to the start of the next (Neovim's `whichwrap` option); `h` and
`l` stay within the line.

### Completion in a snippet

Accepting a function from the menu fills in its parameters as *fields* to type
over: `sum(int *nums, int count)`. Snippets such as `filehdr` have fields too.
There `<Tab>` has two jobs, and the menu comes first:

- **The menu is open**: `<Tab>` picks from it (nothing is picked until you
  press it), `<CR>` accepts. Accepting a function goes into its own fields
  first; after the last of them, `<Tab>` goes on in the outer call.
- **The menu is not open**: `<Tab>` goes to the next field, `<S-Tab>` to the
  previous one.
- **The first item is the word you have typed**, a variable's full name, say:
  `<Tab>` goes straight to the next field, as accepting it would change
  nothing. For another item, start with `<Down>`.

`<C-e>` closes a menu you do not want. In a comment or a string, a field opens
no menu by itself, except for file paths; `<C-n>` or `<C-Space>` opens it.

### Command line and snippets

| Where | Key | Action |
|:--|:--|:--|
| Command line | `<Tab>` / `<S-Tab>` | Complete: next / previous item, starting with the first |
| Command line | `<C-e>` | Close the completion menu, keeping what you typed (`<Esc>` leaves the command line) |
| Command line | `<Left>` / `<Right>` | While the menu is open: previous / next item (close it with `<C-e>` to move the cursor) |
| Insert | `filehdr` | Snippet: Doxygen file header for C, C++ and assembly; your own snippets too ([Your own snippets and doc comments](#your-own-snippets-and-doc-comments)) |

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
| Finder (`<leader>ff`, `<leader>sg`, …) | `<C-v>` / `<C-s>` / `<C-t>` | Open in a vertical split / horizontal split / tab |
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
| | `]c` / `[c`, `zl` / `zh` | Next / previous difference in the diff above; scroll sideways |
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

`nvim` without a file shows the logo above and a one-key menu
([its keys](#start-screen-menu)).

In a narrow window (a tmux pane, say) the menu takes two columns or one, and
the logo is left out when it does not fit.

### Clipboard

Locally, `unnamedplus` uses the system clipboard. **Over SSH**, and on a
Linux machine without a clipboard tool (for example after `sudo -i` or `su` on
a server), copying uses **OSC 52**, which places the text on the clipboard of
the computer your terminal runs on. The terminal must support OSC 52, and tmux
must let it through (`set-clipboard`, see [tmux](#tmux)). Hold **Shift** while
dragging to use the terminal's own selection.

Nvim cannot read that clipboard (few terminals let a program read it), so
there are two ways to paste:

| To paste | Use |
|:--|:--|
| What you copied on your computer | The terminal's paste (`Ctrl+Shift+V` in most terminals), or a right-click where the terminal pastes on it |
| What you last yanked or deleted in Nvim | `p` / `P`, or **Paste** in Nvim's right-click menu |

Where the terminal pastes on a right-click, Nvim's menu opens as well: close
it with `Esc`. Its **Paste** would add the text last yanked or deleted in
Nvim (`dd` counts too).

**Yank history.** Everything you yank or delete is kept, across sessions.
Right after `p` (or `P`), `[y` puts the yank before it in its place, again
for older ones, and `]y` goes back to newer; one `u` undoes the whole paste.
`<leader>p` lists the history, newest first, to pick one and paste it after
the cursor. Where Nvim can read the clipboard (not over SSH), text copied in
another program joins the history when you come back to Nvim, if the terminal
reports focus (in tmux, `focus-events`). `yank_history = false` leaves `p` and `P` as Neovim has them.

---

## Understanding and tidying code

<p align="right"><a href="#quick-links">↑ Back to links</a></p>

The keys for understanding code, by the question you have, and for tidying it.
The examples are in C; the keys work the same in other languages whose
language server answers the question. The `gr…` keys, `K`, `<C-]>`, `]d` /
`[d` and `<C-w>d` are Neovim's own; Longhand shows the lists in the finder.

### Before you start

Most of these keys ask the language server. For C and C++ that is clangd,
which needs a `compile_commands.json` to know how the files are built
([how to make one](#compile_commandsjson-for-cc)). Without it, `<C-]>` falls
back to a ctags `tags` file and the other keys say that no language server
can answer. Other languages need their dependencies installed
([what each needs](#when-the-language-server-cannot-find-your-code)). clangd indexes the project in the background (see
[clangd's index](#clangds-index)): just after opening a large project,
searches across it may be incomplete for a while.

### What is this, and where is it defined

| Key | Shows |
|:--|:--|
| `K` | The declaration and the comment above it, as written, in a floating window (press again to enter it, `q` to close). On a macro: what it expands to |
| `<C-]>` | Jumps to the definition |
| `grd` / `grD` | The definition / the declaration; a list when there are several |
| `grt` | The definition of its type |
| `gri` | The implementation |
| `<leader>ch` | Switches between a source file and its header (clangd) |
| `<C-s>` (Insert mode) | The parameters of the function being called, the one you are typing in bold and underlined (they also appear by themselves after `(`) |

Comments in Doxygen style (`@brief`, `@param`, `@return`) are the usual
choice: `K` shows them, `<leader>ng` writes them, and the doxygen tool turns
them into documentation.

### Getting back

| Key | Goes |
|:--|:--|
| `<C-o>` / `<C-i>` | Back / forward through the places you jumped to (any jump: `<C-]>`, a search, a list) |
| `<C-t>` | Back along the `<C-]>` jumps only |

### Who uses it

| Key | Lists |
|:--|:--|
| `grr` | Every reference to the symbol under the cursor |
| `<leader>cc` | The places that call this function (who calls it) |
| `<leader>cd` | The calls this function makes (what it calls) |
| `<leader>cp` / `<leader>cs` | The parent classes / the subclasses of this class (C++) |
| `<leader>ci` | The files that `#include` this file. No language server needed: it searches the current directory |

The letters are cscope's: `c` callers, `d` called, `i` includes. Each opens
the finder with a preview; `<CR>` jumps there, `<Esc>` closes it and leaves
the cursor where it was. A single result is jumped to at once.

Without a key: rest the cursor on a name, and the other places in this file
that use it light up, as the language server sees them (the same variable,
not the same word). Places that change it are orange, places that read it
blue; moving on clears them. `<leader>ts` turns this off and on;
`symbol_highlight = false` leaves it out. `<leader>th` shows inlay hints:
parameter names at each call (`total(v: v, n: 3)`) and the types the
compiler infers (`auto`).

### Finding things in the project

| Key | Finds |
|:--|:--|
| `gW` | A function, type or variable by name, from the language server's index of the project (including the system headers it uses) |
| `<leader>sg` | Text, as you type |
| `<leader>sw` | The word under the cursor (Visual mode: the selected text) |
| `<leader>ff` | A file by name |
| `<leader>st` | `TODO`, `FIXME`, `XXX`, `HACK`, `BUG`, `NOTE` and `WIP` |

**TODO and FIXME.** In comments, these words stand out in colour, one colour
for each kind: `TODO`, `WIP`; `NOTE`, `XXX`, `INFO`; `HACK`, `WARNING`,
`FIX`; `FIXME`, `BUG`, `ERROR`. No colon is needed after the word. The
colours come from Tree-sitter's `comment` parser, which arrives with the
other parsers the first time a language is opened. `<leader>st` lists the
words in the table across the project: whole words in capitals, in strings
as well as comments (`TODO_COUNT` is not one). `todo = false` turns both off.

**Changing a name in many files.** When the language server can do it,
`grn` renames the symbol everywhere it is used. For any other text:

1. `<leader>sg` and type what to find. The text is a regular expression:
   to find `add(`, type `add\(`.
2. `alt-a` selects every match, then `alt-q` sends them to the quickfix
   list (or pick some with `<Tab>` first, then `alt-q`).
3. `:cdo s/add(/sum(/gc | update` changes each match, asking first (`y`
   yes, `n` no, `a` all the rest, `q` stop), and saves each file. Here
   `add(` needs no `\`: in Neovim's own patterns `(` is plain text. Leave out
   the `c` to change them all without asking.
4. To undo, `u` in each file, or review everything with `<leader>gd` first.

`<leader>xq` opens or closes the quickfix list; `]q` / `[q` move through it.

### The shape of a file

`<leader>o` opens the outline in a side bar: the functions, types and
variables of this file, following the cursor; choose one to jump there, press
`<leader>o` again to close it. `gO` lists the same symbols in the finder, to
jump to one and go on.

**Folding.** Folds follow the syntax, and a file opens with none closed: `zM`
closes them all, so each function shrinks to one line; `zo` opens the one under
the cursor, `zc` closes it, `zR` opens them all. Diff windows fold their own
way, around the differences. `fold = false` leaves folding as Neovim has it.

**Where am I.** Scrolling through a long function keeps its first line at
the top of the window, with the loop or block you are in below it (three lines
at most; the outermost go first). `<leader>tt` turns this off and on;
`context = false` leaves it out.

### Problems and history

| Key | Shows |
|:--|:--|
| `]d` / `[d` | The next / previous diagnostic (error or warning) |
| `<C-w>d` | The diagnostics under the cursor |
| `<leader>sd` | The diagnostics of every open buffer, in the finder |
| `<leader>hb` | Who last changed this line, in which commit |
| `<leader>gL` | The commits that changed this file |

### Tidying

| Key | Does |
|:--|:--|
| `<leader>cf` | Format the buffer with the language's formatter ([Formatting on save](#formatting-on-save)) |
| `<leader>cw` | Remove trailing whitespace in the buffer (Visual mode: in the selected lines); `u` brings it back |

Trailing whitespace shows as `·` (not while you type in Insert mode); Tabs
stay invisible. `show_trailing = false` hides it. Saving turns Windows line
endings into Unix ones ([Line endings](#line-endings)).

These change only the layout. Keys that change the code itself are Neovim's:
`grn` renames, `gra` offers the language server's code actions (a fix, an
`#include`), `grx` runs a code lens.

### Your own highlights

While reading, `mm` highlights the line under the cursor, to come back to:

| Key | Does |
|:--|:--|
| `mm` | Highlight this line; on a highlighted line, clear it |
| `m]` / `m[` | Next / previous highlighted line; past the last, back to the first |
| `m/` | List the highlighted lines in the location list; `<CR>` jumps, `<leader>xl` closes it |
| `m<Space>` | Clear every highlighted line in this buffer |

The highlights follow their lines as you edit and last until Neovim exits.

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
`:DiffOrig` puts the file as it is on disk (left, read-only) beside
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
| `:Longhand keymap <scheme>` | Use a keymap scheme: `owner/repo/name`, a file, or `default` ([Keymap schemes](#keymap-schemes)) |
| `:Longhand sync` | Bring the plugins in line with the `LOCK`, fetch `rg`, `fd` and `fzf`, and rebuild parsers after a Neovim change (run for you after install and switches) |
| `:Longhand uninstall` | Remove Longhand; keep its state in the trash or delete it |
| `:DiffOrig` | Compare the buffer with the file on disk, side by side, to merge by hand (again: close); Vim's name for it |
| `:ColumnGuidesToggle` / `On` / `Off` | Column guides |
| `:LspInfo` | Alias for `:checkhealth vim.lsp` |
| `:Mason`, `:Lazy` | Package and plugin managers |

What works on your project rather than on Longhand is a command of its own,
`:Project`, the same way (`build = false` in `SETTINGS`: no `:Project`):

| Command | Purpose |
|:--|:--|
| `:Project build` | Build the project, else compile this file (as `<F7>`; [Building and running](#building-and-running)) |
| `:Project clean` / `rebuild` | Clean the build with the build system's own command; clean, then build |
| `:Project target` | Pick again the program `<F5>` debugs, and in a CMake or Make project the one `<C-F5>` runs |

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

**A program to debug needs debug info.** A C, C++ or Rust program built
without it runs to its end without stopping at a breakpoint. Build it with
`-g`; for CMake, configure with `-DCMAKE_BUILD_TYPE=Debug`, or put
`set(CMAKE_BUILD_TYPE Debug)` in `CMakeLists.txt`. When the debugger could not
set a breakpoint, Longhand says so once the program ends. Stepping past the end
of `main` goes into the C library, which has no source: the debugger shows its
machine code. `<F5>` lets the program finish; when the session ends, the window
goes back to the file it showed when you pressed `<F5>`. A debug adapter you set
up yourself (`dap.adapters.codelldb` and so on) is used as it is, not downloaded.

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
| Verilog / SystemVerilog | slang-server | verible | — | — |
| VHDL | vhdl_ls | vsg | — | Python 3 with venv (vsg) |
| Make, Vim script | — | — | — | — (highlighting only) |

- **Indentation**: 2 spaces by default; Python, Rust, Java and PHP use 4; Go uses
  tabs; Makefiles use real tabs. A project's `.editorconfig` always wins.
- **intelephense**'s free tier covers completion, diagnostics and navigation;
  renaming and some refactors need a licence.
- **basedpyright** runs with `typeCheckingMode = "standard"`.
- **Verilog, SystemVerilog and VHDL** (RTL code) are formatted by `<leader>cf`
  only, never on save. slang-server needs no configuration; it has no build
  for a Mac with an Intel processor, where highlighting and formatting still work.
- **vhdl_ls** starts only in a project with a `vhdl_ls.toml` in its root folder,
  which names the libraries and their files. Without it, highlighting and
  formatting still work. The least it needs:

  ```toml
  [libraries]
  lib.files = ["src/**/*.vhd"]
  ```

  It has no build for a Mac with an Intel processor or for Linux on ARM.

### Building and running

Longhand calls the project's build system and leaves the rest to it: it never
changes `CMakeLists.txt`, a `Makefile` or any other project file, and writes
nothing of its own into the project. What is rebuilt, and how (Debug or
Release), is the project's business: Longhand runs the build every time, and
the build system skips what is up to date.

| Project | `<F7>` builds with | `<C-F5>` runs | `:Project clean` |
|:--|:--|:--|:--|
| CMake | `cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON && cmake --build build` | builds, then the program you pick | `cmake --build build --target clean` |
| Make | `make` | builds, then the program you pick | `make clean` |
| Cargo | `cargo build` | `cargo run` | `cargo clean` |
| Go module | `go build ./...` | `go run .` | `go clean` |
| npm | `npm run build` | `npm start` | — |
| Maven | `mvn -q package` | `mvn -q package` | `mvn -q clean` |
| Gradle | `./gradlew build` | `./gradlew run` | `./gradlew clean` |
| A single file | C, C++, Rust: compiled, not run | C, C++, Rust compiled, then run; others run as they are | — |

- **The program to run.** In a CMake or Make project, `<C-F5>` looks for the
  programs the build made (in `build/`; for Make also the project root and
  `bin/`), telling them by their first bytes, so scripts and libraries are left
  out. One is used at once, and the run window's title names it; among several
  you pick one; with none you type its path. The choice holds for this session
  only: `:Project target` picks again (also in a Cargo project, for `<F5>`).
- **Debugging.** In a CMake, Make or Cargo project, `<F5>` (with no session
  running) builds first, then debugs the same program `<C-F5>` runs (Cargo: the
  one picked in `target/debug/`). A file on its own, or a launch configuration
  of your own, is debugged as before: `<F5>` asks for the program. When the
  program ends, the debugger's panes close and its output stays in a window
  under the code; `q` there closes it, and so does the next session.
- **A failed build** stays on screen, and nothing runs or is debugged.
- **`:Project rebuild`** cleans, then builds (CMake: `--clean-first`).
- `:Project clean`, `rebuild` and `target` have no key: give them one in
  [`SETTINGS.keys`](#your-own-keys) (`run.clean`, `run.rebuild`, `run.target`)
  if you use them often.
- `build = false` in `SETTINGS`: no `<F7>` and none of these commands,
  `<C-F5>` in a CMake or Make project only builds, and `<F5>` neither builds nor
  keeps the output, as before.

### When the language server cannot find your code

A language server reads the project's own files to know what an import or
`#include` refers to. When something it needs is missing, it reports errors in
code that is correct: a header, a module or a package "not found", and every
name from it unknown. What each needs:

| Language | The server learns the project from | Typical error | What to do |
|:--|:--|:--|:--|
| C / C++ (clangd) | `compile_commands.json`, written by the build system | `'x.h' file not found`, `Unknown type name` | Create it once ([how](#compile_commandsjson-for-cc)) |
| Python (basedpyright) | the Python it is given: `python.pythonPath` if set, else a `.venv` in the project root, else the `python` on `PATH` | `Import "requests" could not be resolved` | Create `.venv` in the project root and install the dependencies into it (`python3 -m venv .venv`, `uv venv`, Poetry, …), or activate a virtual environment before starting Nvim |
| JavaScript / TypeScript (vtsls) | `package.json`, `tsconfig.json` / `jsconfig.json`, and the installed `node_modules/` | `Cannot find module 'react'` | Install the dependencies (`npm install`, or `pnpm` / `yarn` / `bun` as the lock file says) in each directory that has a `package.json`: a project with `frontend/` and `backend/` needs it in both |
| Go, Rust, Java (gopls, rust-analyzer, jdtls) | `go.mod`, `Cargo.toml`, `pom.xml` / `build.gradle` | rarely | Nothing: the server fetches what it needs (jdtls takes a while on the first open) |

After fixing it, `:lsp restart` (or restarting Nvim) makes the server read the
project again.

The first time a server reports a header, module or package it cannot find,
Longhand says so in one line and points here; once per server and session.
It goes by the server's error, not by the project's files, so a project laid
out its own way is not flagged while its server is content. `project_hint =
false` turns the line off.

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
`<leader>cf` formats the current file by hand at any time, with or without a config.

### Line endings

Neovim reads a file with Windows line endings (CRLF) as `fileformat=dos` (the
statusline shows the Windows logo); a file with only some of them shows `^M` at
those line ends. Opening one says that
saving converts it; saving then writes Unix line endings (LF) and says so.
Longhand leaves CRLF alone where it is wanted: on Windows, in `.bat` / `.cmd`
files, and in projects that ask for it in `.editorconfig` (`end_of_line =
crlf`) or `.gitattributes` (`eol=crlf`, or `-text`). `u` brings back the `^M`
of a mixed file; a whole-CRLF file goes back with `:set ff=dos` and `:w`.
`unix_eol = false` keeps every file's line endings. To stop CRLF at the source,
put `* text=auto eol=lf` in the project's `.gitattributes`.

---

## Plugins

Pinned by the `LOCK`; a new release (`:Longhand update`) brings newer ones.

| Area | Plugins |
|:--|:--|
| Look | NeoSolarized (dark), lualine, which-key, indent-blankline, rainbow-delimiters, nvim-web-devicons, nvim-treesitter-context |
| Finding | fzf-lua, neo-tree, oil, outline |
| Language | nvim-lspconfig, mason, nvim-treesitter, blink.cmp, LuaSnip, friendly-snippets, conform, neogen, nvim-autopairs, nvim-surround, yanky |
| Tools | toggleterm, vim-fugitive, gitsigns, diffview, vim-flog, persistence |
| Debug | nvim-dap, nvim-dap-ui, nvim-nio |

Longhand's own colours (lines marked with `mm`, the symbol under the cursor,
TODO and FIXME in comments, the line picked in its menus) are worked out from the
colour scheme each time it is loaded: its own colours, darker or lighter, so
they keep its look in a dark or a light background, and stay readable.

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
| `leader` | `" "` | Leader key: the space bar |
| `format_on_save` | `true` | Initial state; toggle at runtime with `<leader>tf`. Applies only where the project has adopted the formatter ([Formatting on save](#formatting-on-save)) |
| `snippet_tab` | `true` | In a snippet, `<Tab>` picks from the completion menu while it is open and otherwise goes to the next field ([Completion in a snippet](#completion-in-a-snippet)); the snippet ends once the cursor leaves it or you return to Normal mode. `false`: the menu always comes first, it opens in comments and strings too, and a snippet stays active after you leave it |
| `swapfile` | `true` | Keep swap files: unsaved changes survive a crash, and a warning when a file is open in two Nvims ([E325](#e325-attention-when-opening-a-file)). `false`: no swap files at all |
| `keep_generations` | `10` | How many generations to keep, and set-aside `init.lua` files; older ones are removed after a pin or switch ([Generations](#generations)). `false`: keep all |
| `show_trailing` | `true` | Show trailing whitespace as `·` ([Tidying](#tidying)) |
| `unix_eol` | `true` | Saving turns Windows line endings into Unix ones, except where CRLF is wanted ([Line endings](#line-endings)). `false`: line endings stay as they are |
| `project_hint` | `true` | One line when a language server cannot find a header, module or package ([why](#when-the-language-server-cannot-find-your-code)) |
| `symbol_highlight` | `true` | The symbol under the cursor, highlighted where else this file uses it; `<leader>ts` toggles ([Who uses it](#who-uses-it)) |
| `inlay_hints` | `false` | Whether inlay hints are on at start; `<leader>th` toggles them either way |
| `fold` | `true` | Folds follow the syntax; files open with none closed ([The shape of a file](#the-shape-of-a-file)) |
| `context` | `true` | The enclosing function stays at the top of the window; `<leader>tt` toggles |
| `yank_history` | `true` | `p` remembers what you yanked: `[y` / `]y`, `<leader>p` ([Clipboard](#clipboard)). `false`: `p` and `P` are Neovim's own |
| `todo` | `true` | `TODO`, `FIXME` and the like stand out in comments; `<leader>st` lists them ([Finding things in the project](#finding-things-in-the-project)) |
| `debug` | `true` | Include debugging; adapters still download only on first `<F5>` |
| `build` | `true` | `<F7>` builds; `<C-F5>` and `<F5>` build a CMake, Make (and for `<F5>`, Cargo) project first; the program's output stays after debugging; `:Project clean`, `rebuild`, `target` ([Building and running](#building-and-running)) |
| `auto_install` | `true` | Fetch tooling on first sight of a language |
| `python_provider` | `false` | Enable only for legacy remote plugins that need pynvim |
| `ui2` | `false` | Neovim's experimental message UI (removes "Press ENTER" prompts) |
| `agent` | `true` | The `<leader>a` keys for AI agents ([Working with AI agents](#working-with-ai-agents)) |
| `agent_send` | `"location"` | What `<leader>as` sends: `"location"` (file and lines) or `"code"` (the lines too) |
| `agent_cmd` | `""` | The command `<leader>aa` runs outside tmux, arguments separated by spaces (e.g. `"codex"`); empty: chosen from a list |
| `agents` | `{}` | More agents for that list: `{ { "Qwen Code", "qwen" } }`; a listed name replaces that entry |
| `keys` | `{}` | Your own keys ([below](#your-own-keys)) |
| `keymap` | `true` | `:Longhand keymap`: a keymap scheme between Longhand's keys and yours ([below](#keymap-schemes)) |
| `update_clock` | `true` | The title of the `:Longhand update` window shows the time so far and what `Ctrl+C` does, which then works in Normal mode too; `false`: a plain title, `Ctrl+C` only in Terminal mode |
| `update_menu` | `true` | `:Longhand update` first opens a menu of the releases, the newest preselected ([Generations](#generations)); `false`: straight to the newest |
| `snippets`, `doc_templates` | `{}` | Your own snippets and doc comments ([below](#your-own-snippets-and-doc-comments)) |
| `github` | `https://github.com` | Mirror prefix for plugins, Mason downloads and portable tools |
| `github_raw` | `https://raw.githubusercontent.com` | Where `:Longhand update` downloads a release's `init.lua` from |
| `repo` | `smartcub/longhand` | The repository whose releases `:Longhand update` follows |
| `neovim_releases` | `https://github.com/neovim/neovim/releases/download` | Where Neovim builds are downloaded from |
| `node_dist` | `https://nodejs.org/dist` | Mirror for the portable Node.js |
| `adoptium_api` | `https://api.adoptium.net` | Source of the portable JDK 21 |

Changing a setting counts as an *unpinned change* until `:Longhand pin`. Do not edit
the `LOCK` table by hand; `:Longhand pin` writes it.

### Your own keys

Every key in [Keymaps](#keymaps) belongs to an *action* with a name, such as
`search.grep` for `<leader>sg`. The `KEYS` table in `init.lua`, just below
`SETTINGS`, lists them all. To change a key, name the action in `keys`:

```lua
keys = {
  ["search.grep"]  = "<leader>rg",             -- another key
  ["window.left"]  = { "<C-h>", "<M-h>" },     -- two keys
  ["file.oil"]     = false,                    -- no key at all
},
```

An action you do not name keeps its key. Messages that mention a key, and
which-key, show yours. At startup, Longhand warns about a name `KEYS` does
not have, a value that is not a key, and two actions given the same key in the
same mode and place (only one of them could work). Such mistakes in
`SETTINGS` found at startup (these, and a snippet that is not text) are listed
together once Neovim has started, and wait for `Enter`; `:Longhand doctor`
lists your keys and these warnings. Write your keys here rather than editing
`KEYS`: they then stay as they are through `:Longhand update`.

### Keymap schemes

A keymap scheme changes many keys at once, for instance to those of another
editor. It sits between Longhand's keys and yours: Longhand's keys, then the
scheme's, then `keys` in `SETTINGS`, each replacing the one before for the
actions it names.

| Command | What it does |
|:--|:--|
| `:Longhand keymap smartcub/longhand-keymaps/vscode` | The file `vscode.json` in that GitHub repository (`owner/repo/name`) |
| `:Longhand keymap ~/my-keys.json` | A scheme file of your own |
| `:Longhand keymap default` | No scheme: Longhand's own keys again |

The scheme is written into `init.lua` (the `@@KEYMAP` block, below `KEYS`)
and takes effect when Neovim starts again; `:Longhand doctor` names it. A
scheme is JSON, with `//` and `/* */` comments allowed, as in VS Code's
`keybindings.json`; its `keys` work as `keys` in `SETTINGS` do:

```jsonc
{
  "format": 1,
  "name": "VS Code",
  "keys": {
    "code.definitions": ["grd", "<F12>"],   // two keys
    "edit.undo_tree": false                 // no key
  }
}
```

JSON is data only, so nothing in a scheme can run, and what goes into
`init.lua` is Longhand's own copy of the entries that passed. An action
Longhand does not have, or a value that is not a key, is named and left out.
[smartcub/longhand-keymaps](https://github.com/smartcub/longhand-keymaps)
has `longhand.json`, every action with Longhand's keys (a starting point for a
scheme of your own), and `vscode.json`.

Another editor's keys can only be approached: many of its combinations never
reach Neovim in a terminal (`Ctrl+Shift+letter`, `Cmd`, and `Ctrl+S` where
flow control takes it), and some keys Longhand gets from Neovim itself
(`grn`, `gcc`, `]d`) are not actions a scheme can move. `keymap = false` in
`SETTINGS`: no `:Longhand keymap`, and a scheme in `init.lua` is left alone.

### Your own snippets and doc comments

**Snippets.** `snippets` holds templates by filetype, each a list of lines (or
one string), in the snippet syntax of VS Code and LSP: `$1`, `${1:default}`,
`$0` where the cursor ends. Type the name in Insert mode and accept it from the
completion menu; `<Tab>` moves between the fields.

```lua
snippets = {
  c = {
    sep = { "/* ${1:SECTION} ------------------------------------------ */" },
  },
  ["c,cpp"] = {
    todo = { "/* TODO(${LH_AUTHOR}, ${CURRENT_YEAR}-${CURRENT_MONTH}-${CURRENT_DATE}): $1 */" },
  },
},
```

A key may name several filetypes (`"c,cpp"`); C's snippets do not apply to C++
unless the key names both. A name under one filetype wins over the same name
under several. Variables: `${TM_FILENAME}`, `${CURRENT_YEAR}`, `${CURRENT_MONTH}`,
`${CURRENT_DATE}` and the other VS Code ones, and `${LH_AUTHOR}` (git's
`user.name`, else your login name). A snippet that is not text is reported at
startup and left out.

Longhand's own `filehdr` is a Doxygen file header for C, C++ and assembly
(`;` comments for NASM and MASM): the file name, the date and the author fill
in themselves, and `<Tab>` goes through the brief, the author, the version and
the copyright. `<leader>nf` puts it at the top of the file (in other languages
it is neogen's header). A `filehdr` of yours replaces it, for both. An `.asm`
file is GNU as unless its first five lines say otherwise: `; asmsyntax=nasm`
makes it NASM.

**Doc comments.** `<leader>ng` writes a Doxygen comment for the function under
the cursor (neogen). `doc_templates` gives a language your own layout, as lines
of `{ item, text }`: item `nil` is a fixed line; `"parameter"`, `"return"`,
`"tparam"` repeat the text for each one found, with `%s` as its name. This one
brings back an older style:

```lua
doc_templates = {
  c = {
    { nil,         "/**" },
    { nil,         " * @brief $1" },
    { "parameter", " * @Param: %s $1" },
    { "return",    " * @Return: $1" },
    { nil,         " */" },
  },
},
```

As with the default, a function without parameters gets no parameter line, and
one with nothing to list gets the fixed lines alone. Classes and types keep the
default. Keep the standard `@param` / `@return` if doxygen should read the
comments, or clangd show the parameters in `K`: `@Param:` is not a doxygen
command.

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
| `curl: (35) … SSL_ERROR_SYSCALL in connection to github.com:443`, "Operation too slow", "Could not resolve host", or "no answer in 20 s from https://github.com/…" | GitHub cannot be reached from this network ([Network access](#network-access)) |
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
| Windows: no syntax colours, and `:messages` says `"cl.exe" … program not found` | No usable C compiler. `:Longhand doctor` shows the command that installs one; then open a new terminal and the file again ([Requirements](#requirements)) |
| C/C++: `'x.h' file not found` on a project header, then `Unknown type name` | clangd has no `compile_commands.json` and does not know the include directories ([`compile_commands.json`](#compile_commandsjson-for-cc)) |
| `Cannot find module 'react'`, `Import "requests" could not be resolved` | The project's dependencies are not installed where the language server looks ([When the language server cannot find your code](#when-the-language-server-cannot-find-your-code)) |
| clangd offers a wrong `#include` fix (`<complex.h>` for `EXIT_SUCCESS`), or warns that it is older than 20 | clangd before 20 has such bugs. `:Longhand doctor` shows which one runs; remove the system's (`sudo apt remove clangd`) so Mason installs a current one, or install 20+ from apt.llvm.org. Check an `Include <…>` fix against the compiler's message before taking it |
| Debugging runs to the end without stopping, then says a breakpoint was not set | The program has no debug info: build it with `-g` (CMake: `-DCMAKE_BUILD_TYPE=Debug`) ([Languages](#languages)) |
| No language server for C/C++ | clangd needs `compile_commands.json` (below). On Linux arm64 Mason has no clangd; the IDE offers `apt-get install clangd` |
| `rust-analyzer` is “found” but does nothing | rustup's proxy exists without the component: `rustup component add rust-analyzer` |
| Copy over SSH does not reach your laptop | The terminal must support OSC 52 ([Terminal](#terminal)) and tmux must let it through ([tmux](#tmux)). Tabby drops copies longer than about 750 bytes |
| Colours look wrong in tmux (a grey background instead of dark blue) | tmux reduces colours to 256 unless told the terminal has more: the first two lines in [tmux](#tmux). `:Longhand doctor` checks this |
| In tmux, the review (`<leader>gd`) does not refresh when you come back from the agent | `focus-events` is off in tmux ([tmux](#tmux)); `R` refreshes by hand |
| `E325: ATTENTION` when opening a file | Its swap file holds unsaved changes, or its Nvim is on another host ([E325 ATTENTION](#e325-attention-when-opening-a-file)) |
| Right-click → Copy also pastes text after the cursor | The terminal pastes on right-click, and the paste lands in the file once the menu closes. In Tabby, turn the right click off ([Terminal](#terminal)) |
| At start: `N plugin(s) differ from the LOCK: run :Longhand sync` | An update, rollback or switch made by a release before 2.0.0 could not bring the plugins to the LOCK when it also changed Neovim. `:Longhand sync` does; after an update, `:Longhand pin` then keeps it (and refuses before) |
| Over SSH, **Paste** in the right-click menu brings back old text | It pastes what you last yanked or deleted in Nvim. Paste what you copied on your computer with the terminal's paste ([Clipboard](#clipboard)) |
| After `<F5>` debugs a program to its end, its output ends with `Error: Error("EOF while parsing a value", …)` and `[Process exited 1]` | The program ended normally: with codelldb, nvim-dap ends the session too early ([nvim-dap#1615](https://github.com/mfussenegger/nvim-dap/issues/1615)). `<C-F5>`, and stopping with `<S-F5>`, are not affected |

### E325 ATTENTION when opening a file

Neovim keeps a swap file for each file being edited: it warns when the same
file is open in two Nvims, and it keeps your unsaved changes if Neovim or the
terminal dies. Neovim deletes, without a word, a swap file whose Nvim has
exited on this computer and which holds no unsaved change, and opens a file
that a running Nvim has open with only a `W325` note. So when E325 does
appear, there is usually something in it worth a look. One exception: a new
file that was never saved, whose Nvim died, asks too (`modified: no`, the file
"CANNOT BE FOUND"); press `D`. The full prompt appears however the file is
opened: `:e`, `nvim file`, or Enter in the finder.

- Read `modified:` and whether `(STILL RUNNING)` follows the process ID.
- Unsaved changes you want: press `R` to recover them, then `:DiffOrig`
  to see them against the file on disk; `:w!` keeps them, `:e!` drops them.
  Neovim does not delete the swap file after recovering, so the prompt comes
  back (`:e!` brings it at once): press `D`.
- Changes you do not want: press `D` to delete the swap file.

`swapfile = false` ([Settings](#settings)) turns swap files off, as many older
configurations did: no prompt ever, but unsaved changes are lost in a crash and
nothing warns when a file is open twice.

### `compile_commands.json` for C/C++

clangd does not read `CMakeLists.txt` or a `Makefile`. It learns how each file
is compiled (its `-I` include directories, `-D` macros, language standard) from
`compile_commands.json`, a list the build system writes. Without it, clangd
guesses: it finds headers only next to the source file and in the system
directories. A project that keeps its headers in `include/` then shows
`'nvme.h' file not found` on the `#include`, and `Unknown type name` on every
type from that header; the project still builds, only the editor is blind.

clangd looks for the file in the directory of the source file and every
directory above it, and in a `build/` subdirectory of each. A list in any other
directory (`out/`, `cmake-build-debug/`) is not found: copy or link it to the
project root.

| Build system | How to get the list |
|:--|:--|
| CMake | `cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON` in the project root: configures only, takes seconds. `<F7>`, `<C-F5>` and `<F5>` run the same before building |
| Make | `bear -- make` ([Bear](https://github.com/rizsotto/Bear), from your package manager): it records the compiler calls of a real build |
| Meson | Written by default in the build directory; link it to the root, or name that directory `build` |

For CMake, `set(CMAKE_EXPORT_COMPILE_COMMANDS ON)` in `CMakeLists.txt` writes it
on every configure, so nobody has to remember the flag. The list holds absolute
paths of one machine: add `build/` (or `compile_commands.json`) to
`.gitignore`.

clangd reads the list when it starts. After creating it, run
`:lsp restart clangd` (or restart Nvim); the errors go away without touching
the code.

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
