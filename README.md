dotfiles
========

My personal configuration for zsh, Neovim, kitty, tmux and a few helper
scripts. It runs on macOS and Linux, including Raspberry Pi.

## Contents

| Path | What it configures |
|---|---|
| `zsh/` | zsh, split into modules, with a starship prompt |
| `nvim/` | Neovim and Neovide |
| `kitty/` | kitty terminal |
| `.tmux.conf`, `.tmux.conf.local` | tmux, using [Oh my tmux](https://github.com/gpakosz/.tmux) |
| `tmux-256color.terminfo` | a terminfo entry based on `screen-256color` that adds italics |
| `eri/` | Eri, a macOS link router that picks a browser per URL |
| `bin/` | helper scripts |

## Install

Clone the repo anywhere and run the setup script for each tool you want. Each
script symlinks part of the repo into place, so later edits in the repo take
effect without reinstalling.

| Script | Creates |
|---|---|
| `./setup_zsh` | `~/.config/zsh` → `zsh/`, and writes `~/.zshenv` to set `ZDOTDIR` |
| `./setup_nvim` | `~/.config/nvim` → `nvim/` |
| `./setup_kitty` | `~/.config/kitty` → `kitty/` |
| `./setup_tmux` | `~/.tmux.conf` and `~/.tmux.conf.local` |
| `./setup_eri` | `~/.config/eri` → `eri/` |
| `./setup_bin` | links each script in `bin/` into `~/.local/bin` |

The scripts overwrite existing files and links at those paths, and
`setup_zsh` replaces `~/.zshenv`, so back up anything you want to keep first.
If one of the target directories already exists as a real directory, move it
out of the way before running the script. `setup_bin` expects `~/.local/bin`
to exist.

For italics in tmux, install the terminfo entry with
`tic tmux-256color.terminfo`.

### Tools the configs expect

- Shell: zsh, git, [starship](https://starship.rs), fzf, fd, bat, eza,
  ripgrep, zoxide
- Editor: Neovim (and optionally Neovide)
- Terminal: kitty, tmux
- Font: Iosevka Nerd Font Mono
- Scripts: [uv](https://docs.astral.sh/uv/) for `deploy-canvas` and the
  [Codex CLI](https://github.com/openai/codex) for the git helpers

## zsh

- `.zshrc` sets up history, completion and `PATH`, then sources the modules in
  this order:
  - `fzf.zsh`: fzf uses fd for file lists and shows bat previews.
  - `aliases.zsh`: eza in place of `ls`, git shortcuts, kitty kittens, and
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
- Neovide uses Iosevka Nerd Font Mono at 17pt.

## kitty

- Iosevka Nerd Font Mono at 17pt, with a slightly transparent, blurred
  background and the tab bar at the top.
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

## Scripts

| Script | What it does |
|---|---|
| `commit-staged-changes` | Asks Codex to write a commit message for the staged changes and commit them |
| `prune-git-branches` | Asks Codex to delete local branches already merged into the default branch, and their worktrees when nothing in them would be lost |
| `deploy-canvas` | Creates a GitHub deployment for Canvas. It takes a token from `--token`, `$GITHUB_TOKEN` or `~/.npmrc` |
