# AGENTS.md

This file provides guidance to AI coding agents working with code in this repository.

## What this is

Personal dotfiles for zsh, Neovim, kitty, tmux, Eri (a macOS link router) and a few helper scripts. They run on macOS and on Linux (including Raspberry Pi), so configs must cope with missing tools and paths. There is no build or test suite.

## Install model: symlinks into the repo

Each `setup_<tool>` script symlinks part of the repo into place:

| Script | Creates |
|---|---|
| `setup_zsh` | `~/.config/zsh` → `zsh/`, plus a `ZDOTDIR` export appended to `~/.zshenv` (other content kept) |
| `setup_nvim` | `~/.config/nvim` → `nvim/`, plus Neovide's `config.toml` in its XDG config directory |
| `setup_kitty` | `~/.config/kitty` → `kitty/` |
| `setup_eri` | `~/.config/eri` → `eri/` |
| `setup_tmux` | `~/.tmux.conf` and `~/.tmux.conf.local` → the repo files |
| `setup_bin` | `~/.local/bin/<name>` → `bin/<name>` for every file in `bin/` |
| `setup_claude` | `~/.claude/statusline-command.sh` → `claude/` and `~/.claude/skills/<name>` → `claude/skills/<name>` for each skill. It merges `claude/settings.json` into `~/.claude/settings.json` rather than linking it |

What follows from this:
- Edits in the repo take effect immediately. There is nothing to deploy.
- Tools write runtime state into the repo through these links. `.gitignore` covers zsh's (`zsh/plugins/`, `zsh/.zsh_sessions/`, `zsh/local.zsh`). lazy.nvim rewrites `nvim/lazy-lock.json` when plugins are installed or updated, and that file is committed on purpose.
- Every setup script links through `link` in `lib/setup.sh`. It uses `ln -sfn`, which behaves the same with BSD and GNU `ln`, creates missing parent directories, and stops rather than replace a non-empty directory. Use it for any new setup script. Don't use `ln -F`: it means something different in GNU `ln`, which broke these scripts on Linux before.
- `setup_bin` links every file in `bin/`, so a new script there needs no extra setup line.

## Checking changes

There are no tests. These checks are useful:
- `zsh -n zsh/<file>.zsh` and `bash -n setup_<tool>` (or `bin/<script>`): syntax check.
- `zsh -i -c exit`: start an interactive shell through the real config to catch runtime errors. Without a terminal attached it prints `can't change option: zle`; that line is expected.
- `HOME="$(mktemp -d)" ./setup_<tool>`: run a setup script against a throwaway home directory instead of the real one.
- `nvim --headless +qa`: load the Neovim config. Errors print to stderr.
- `kitty --debug-config`: print the effective kitty config.

## zsh (`zsh/`)

`.zshrc` sets up history and completion, defines helper functions, then sources the modules in a fixed order: `fzf.zsh`, `aliases.zsh`, `bindings.zsh`, `plugins.zsh`, `prompt.zsh`, `toolchains.zsh`, and last the gitignored per-machine `local.zsh`.

- Use the `.zshrc` helpers rather than a raw `export` or `PATH=`: `prepend_path` and `append_path` do nothing when the directory is missing (`path` is `typeset -aU`, so entries never duplicate), plus `export_if_exists VAR <path>` and `source_if_exists <file>`. These helpers are what let one config work on every machine, and `toolchains.zsh` is almost entirely calls to them. When `export_if_exists` runs more than once for the same variable, the last existing path wins, which is how macOS and Linux alternatives are expressed.
- Plugins use a small in-house manager in `plugins.zsh`, not oh-my-zsh. `_zplugin_load <github-owner> <repo>` shallow-clones the repo into `zsh/plugins/` on first run and sources `<repo>.plugin.zsh`. `zplugin-update` pulls all of them.
- zsh-vi-mode resets every key binding when it initializes. Custom `bindkey` calls must therefore go inside `zvm_after_init()` in `bindings.zsh`, or they are lost.
- The prompt is starship, configured by `zsh/starship.toml` (found through `STARSHIP_CONFIG`).

## Neovim (`nvim/`)

- `init.lua` loads `lua/config/lazy.lua` (bootstraps lazy.nvim and sets `<Space>` as leader), then `opt.lua` and `keymap.lua`. Neovide reads its GUI font settings from `neovide/config.toml`.
- Plugin specs live in `lua/plugins/*.lua`. lazy imports every file there (`{ import = "plugins" }`), so a new spec file needs no registration.
- LSP, completion and diagnostics are configured in `after/plugin/lsp.lua`, which runs after plugins load. It sets up mason and mason-lspconfig with a default handler, so any server installed through Mason gets nvim-cmp capabilities. It also defines buffer-local LSP keymaps on `LspAttach` and enables format-on-save for Go and Terraform only.
- `lua/keymap.lua` calls `require("telescope.builtin")` at the top level, so telescope must keep loading at startup (it must not be lazy-loaded).

## kitty, tmux, Eri

- kitty reads `dark-theme.auto.conf` and `light-theme.auto.conf` (Catppuccin Mocha and Latte) and `open-actions.conf` by file name. `kitty.conf` does not include them. `open-actions.conf` opens `file://…#<line>` hyperlinks in an nvim overlay at that line. `rg` produces those links because `aliases.zsh` aliases it with `--hyperlink-format=kitty`.
- tmux: `.tmux.conf` is the upstream Oh my tmux file, and it says not to modify it. Put customizations in `.tmux.conf.local`. The prefix there is `C-a`.
- Eri: `eri/config.toml` routes URLs to a browser or Chrome profile. The first matching rule wins.

## Claude Code (`claude/`)

- `claude/` is the user's own Claude Code configuration, which `setup_claude` links into `~/.claude`. It is separate from the root `AGENTS.md` and `CLAUDE.md`, which guide agents working on this repo.
- `~/.claude/settings.json` is deliberately not a link. Claude Code rewrites it often (`/model`, `/effort`, plugin toggles), and it can hold work-specific values. `claude/settings.json` contains only the settings to share across machines, currently just `statusLine`. `setup_claude` merges it in with `jq '. * $repo'`, so objects merge key by key and the repo's values win. The script only rewrites the file when the merge changes something. Keep machine-specific or frequently changing settings out of `claude/settings.json`.
- Skills are linked one at a time because `~/.claude/skills/` also contains `synced/`, which Claude Code manages. A new skill goes in `claude/skills/<name>/SKILL.md`, followed by `./setup_claude`.
- Leave the rest of `~/.claude` out of the repo: sessions, history, plugins, caches and `.claude.json` are per-machine state.
- To test `setup_claude` safely, point it at a throwaway directory with `CLAUDE_CONFIG_DIR`, which it honors.

## Helper scripts (`bin/`)

- `commit-staged-changes` and `prune-git-branches` are thin bash wrappers. They exit early after cheap git checks, then `exec codex exec` with a heredoc prompt. Their behavior lives in that prompt text, so changing what they do means editing the prose. That includes the safety rules, such as which branches and worktrees `prune-git-branches` must keep.
- `deploy-canvas` is a single-file uv script: its dependencies are declared inline (PEP 723) and its shebang is `uv run --script`.

## Shared look

kitty, Neovim/Neovide and starship share the Catppuccin theme. kitty and Neovide use Iosevka at 17pt with Symbols Nerd Font for icons. Keep their font faces and OpenType features in sync.

## Commits

Subjects take the form `<area>: <lowercase summary>`. The area is the top-level directory or tool (`zsh`, `nvim`, `kitty`, `tmux`, `bin`, `eri`). Join several areas with commas (`nvim,ghostty:`), and use `misc:` or `chore:` for changes that span the repo.
