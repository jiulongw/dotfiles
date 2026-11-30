if [[ -o interactive ]]; then
  # Debian's system zshrc checks this before running compinit with its default path.
  skip_global_compinit=1
fi
