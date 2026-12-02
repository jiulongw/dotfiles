dotfiles
========

My personal configuration for zsh, Neovim, kitty, tmux and a few helper
scripts. It runs on macOS and Linux, including Raspberry Pi.

## Contents

| Path | What it configures |
|---|---|
| `zsh/` | zsh, split into modules, with a starship prompt |
| `nvim/`, `neovide/` | Neovim and Neovide |
| `kitty/` | kitty terminal |
| `.tmux.conf`, `.tmux.conf.local` | tmux, using [Oh my tmux](https://github.com/gpakosz/.tmux) |
| `tmux-256color.terminfo` | a fallback `tmux-256color` terminfo entry for systems that don't ship one |
| `eri/` | Eri, a macOS link router that picks a browser per URL |
| `bin/` | helper scripts |
| `claude/` | Claude Code status line, shared settings and personal skills |

## Install

Clone the repo anywhere and run `./install_deps` to install the tools listed
below. Preview what your machine needs with `./install_deps --dry-run`.
Add `--with-neovide` to either command to include the optional GUI.
Run the installer as your regular user. It starts with rustup and Go,
then uses Cargo for the Rust tools and Homebrew for the remaining macOS tools.
It reuses commands already on your PATH and checks the Neovim version and fzf's
`--zsh` support.

The installer needs Python 3.7+ and curl. On macOS it also needs Homebrew
and the Xcode Command Line Tools. On Linux it uses upstream installers and
release archives. Go goes in `/usr/local/go` and the 64-bit Neovim bundle in
`/opt/nvim-linux-{x86_64,arm64}`. The installer uses sudo when those directories
require it and keeps a numbered backup when replacing a bundle. Other commands
go in `~/.cargo/bin` or `~/.local/bin`. All are on the repo's zsh PATH.

Linux source builds need a C/C++ toolchain, make, CMake, pkg-config and the
development headers for the programs being built. For example, tmux needs
libevent, ncurses and yacc, and Git needs libcurl and zlib for HTTPS. Archive
installs use tar, gzip, xz and unzip. The full binary set is available on
x86-64 and ARM64 Linux with glibc, including 64-bit Raspberry Pi OS. On
32-bit ARM the installer builds Neovim from source and reports kitty and
Codex if their commands are missing.

Run the setup script for each tool you want to configure. Each
script symlinks part of the repo into place, so later edits in the repo take
effect without reinstalling.

| Script | Creates |
|---|---|
| `./setup_zsh` | `~/.config/zsh` → `zsh/`, and adds a `ZDOTDIR` setting to `~/.zshenv` |
| `./setup_nvim` | `~/.config/nvim` → `nvim/` and `${XDG_CONFIG_HOME:-~/.config}/neovide/config.toml` → `neovide/config.toml` |
| `./setup_kitty` | `~/.config/kitty` → `kitty/` |
| `./setup_tmux` | `~/.tmux.conf` and `~/.tmux.conf.local` |
| `./setup_eri` | `~/.config/eri` → `eri/` |
| `./setup_bin` | links every script in `bin/` into `~/.local/bin` |
| `./setup_claude` | `~/.claude/statusline-command.sh` and one link per skill in `~/.claude/skills/`, then merges the shared settings into `~/.claude/settings.json` |

The scripts behave the same on macOS and Linux, can run in any order, and are
safe to run again. They create missing parent directories such as `~/.config`.
They replace any file or link already at a target path, so back up anything
you want to keep first. If a non-empty directory is in the way, the script
stops there and leaves it alone; move it aside and run the script again.
`setup_zsh` adds its `ZDOTDIR` setting to `~/.zshenv` and sources
`~/.config/zsh/.zshenv` from there. It preserves existing content.

Oh my tmux uses the system's `tmux-256color` terminfo entry when there is one,
and that entry is what gives tmux italics. macOS ships it. On Linux, check
with `infocmp tmux-256color`, and only if it is missing install the repo's
fallback with `tic tmux-256color.terminfo`. Where the system already has the
entry, the fallback is less complete but would take priority over it.

### Tools the configs expect

- Shell: zsh, git, [starship](https://starship.rs), fzf, fd, bat, eza,
  ripgrep, zoxide
- Editor: Neovim 0.11 or later (and optionally Neovide)
- Terminal: kitty, tmux
- kitty and Neovide use Iosevka for text and `Symbols Nerd Font` for icons. On macOS,
  install the icon font with `brew install --cask font-symbols-only-nerd-font`.
- Scripts: [uv](https://docs.astral.sh/uv/) for `deploy-canvas` and the
  [Codex CLI](https://github.com/openai/codex) for the git helpers
- Claude Code: jq for `setup_claude` and the status line, the GitHub CLI
  (`gh`) for `squash-merge-pr`, and the Codex CLI for `codex-review-loop`

The shell still starts if starship, eza, fzf or zoxide is missing; it just
goes without them.

### On Linux

- Debian, Ubuntu and Raspberry Pi OS install fd as `fdfind` and bat as
  `batcat`. The zsh config calls them `fd` and `bat`, so link them under
  those names:

  ```sh
  sudo ln -s "$(command -v fdfind)" /usr/local/bin/fd
  sudo ln -s "$(command -v batcat)" /usr/local/bin/bat
  ```

- Debian's Neovim package is older than 0.11, so install an official release
  instead. Unpack the tarball into `/opt`, for example
  `sudo tar -C /opt -xzf nvim-linux-x86_64.tar.gz`. That creates
  `/opt/nvim-linux-x86_64` (or `/opt/nvim-linux-arm64` on arm64), and the zsh
  config puts either one ahead of the system Neovim on `PATH`.
- Make zsh your login shell with `chsh -s "$(command -v zsh)"`. `setup_zsh`
  reminds you if it isn't.

## zsh

- `.zshrc` sets up history, completion and `PATH`, then sources the modules in
  this order:
  - `fzf.zsh`: fzf uses fd for file lists and shows bat previews.
  - `aliases.zsh`: eza in place of `ls` when it is installed, git shortcuts, kitty kittens, and
    `rg` with kitty hyperlinks.
  - `bindings.zsh`: vi mode, prefix history search on Up/Down, fzf on
    `Ctrl+R` and `Ctrl+F`.
  - `plugins.zsh`: a small built-in plugin manager.
  - `prompt.zsh`: starship, configured by `starship.toml`.
  - `toolchains.zsh`: Go, Rust, Android SDK and NDK, nvm, Bun, Ruby, Java,
    Google Cloud SDK and others. Each one is added only if it is installed.
- Plugins are cloned into `zsh/plugins/` the first time a shell starts:
  zsh-autosuggestions, zsh-syntax-highlighting and zsh-vi-mode. Run
  `zplugin-update` to update them.
- Put machine-specific settings in `zsh/local.zsh`. It is sourced last and is
  not tracked by git.
- History is stored in `~/.local/state/zsh/history` and the completion cache
  in `~/.cache/zsh/`.

## Neovim

- Plugins are managed by [lazy.nvim](https://github.com/folke/lazy.nvim),
  which installs itself on first launch. Plugin versions are pinned in
  `lazy-lock.json`.
- Plugins include the Catppuccin theme, Telescope, Treesitter,
  nvim-surround, which-key, undotree, fugitive and Windsurf.
- Language servers come from Mason, set up through mason-lspconfig, with
  completion from nvim-cmp and LuaSnip. Go and Terraform files are formatted
  on save.
- The leader key is `Space`. Keymaps are in `lua/keymap.lua`, and the LSP
  keymaps are in `after/plugin/lsp.lua`.
- Neovide's `neovide/config.toml` matches kitty's Iosevka faces, 17pt size and OpenType features.

## kitty

- Iosevka at 17pt, with a slightly transparent, blurred background and the tab
  bar at the top.
- `symbol_map` selects the regular `Symbols Nerd Font` face. Its icons are
  typically about 1.5 characters wide, leaving a visible gap before the next
  character when an icon is followed by a space. With kitty’s bundled
  `Symbols Nerd Font Mono`, that gap looks too tight in this setup.
- The color theme follows the system appearance: Catppuccin Mocha in dark mode
  and Latte in light mode (`dark-theme.auto.conf` and `light-theme.auto.conf`).
- `open-actions.conf` makes file links with a line number, such as those from
  `rg`, open in Neovim at that line.
- Keys for windows, layouts, tabs, hints and the last command's output are in
  `kitty.conf`.

## tmux

`.tmux.conf` is the upstream Oh my tmux file and should not be edited. My
settings are in `.tmux.conf.local`: the prefix is `C-a`, the mouse is on, and
copied text goes to the system clipboard.

## Eri

`eri/config.toml` sends links to a browser or Chrome profile. Rules are
checked top to bottom and the first match wins. Links that match no rule open
in Chrome.

## Claude Code

- `settings.json` holds only the settings every machine should share, which
  for now is just the status line. `setup_claude` merges it into
  `~/.claude/settings.json` with jq instead of linking the file. Settings that
  Claude Code changes often, such as the model, effort level and plugins, and
  anything work-specific stay in each machine's own file. Objects merge key by
  key, and the repo's values win. To share another setting, add it here and run
  `./setup_claude` again.
- `statusline-command.sh` shows the directory, git branch and state, model,
  context used, and 5-hour and weekly usage. It needs jq and a Nerd Font.
- `skills/` holds personal skills:
  - `codex-review-loop`: has Codex review the current branch, fixes what holds
    up, and repeats until Codex finds nothing new.
  - `squash-merge-pr`: squash-merges a GitHub pull request under a commit
    message written for it.
- `setup_claude` links each skill separately, because `~/.claude/skills` also
  holds skills that Claude Code syncs from your account. To add a skill, create
  `claude/skills/<name>/SKILL.md` and run `./setup_claude` again.
- Everything else in `~/.claude`, such as sessions, history, plugins and
  caches, belongs to each machine and stays out of the repo.

## Scripts

| Script | What it does |
|---|---|
| `commit-staged-changes` | Asks Codex to write a commit message for the staged changes and commit them |
| `prune-git-branches` | Asks Codex to delete local branches already merged into the default branch, and their worktrees when nothing in them would be lost |
| `deploy-canvas` | Creates a GitHub deployment for Canvas. It takes a token from `--token`, `$GITHUB_TOKEN` or `~/.npmrc` |
