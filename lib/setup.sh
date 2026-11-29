# Shared helpers for the setup_* scripts. Source this file; don't run it.

# link SRC DEST
#
# Make DEST a symlink to SRC, replacing a link or file already at DEST, and
# create DEST's parent directory if it is missing. An empty directory at DEST
# is removed first. A non-empty one is left alone and the script stops.
#
# Uses `ln -sfn`, which behaves the same with BSD (macOS) and GNU (Linux) ln.
# Avoid `ln -F`: it means different things in the two.
link() {
  local src=$1 dest=$2

  mkdir -p -- "$(dirname -- "$dest")"

  if [[ -d $dest && ! -L $dest ]]; then
    if ! rmdir -- "$dest" 2>/dev/null; then
      echo "error: $dest is a non-empty directory. Move it out of the way and run this again." >&2
      exit 1
    fi
  fi

  ln -sfn -- "$src" "$dest"
}
