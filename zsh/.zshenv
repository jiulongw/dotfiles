if [[ -o interactive ]]; then
  # Debian's system zshrc checks this before running compinit with its default path.
  skip_global_compinit=1
  ZSH_CACHE_DIR="$HOME/.cache/zsh"
  ZSH_COMPDUMP="$ZSH_CACHE_DIR/zcompdump"
  [[ -d $ZSH_CACHE_DIR ]] || mkdir -p "$ZSH_CACHE_DIR"
fi
