#!/bin/sh
# Claude Code status line: directory, git, model, context used,
# 5-hour and weekly usage. Icons are Nerd Font v3 glyphs.
input=$(cat)

# One jq call; fields are joined with the unit separator (\037) so empty
# fields keep their position.
us=$(printf '\037')
IFS="$us" read -r cwd model used five week <<EOF
$(printf '%s' "$input" | jq -r '[
  (.workspace.current_dir // .cwd // ""),
  (.model.display_name // ""),
  (.context_window.used_percentage // "" | tostring),
  (.rate_limits.five_hour.used_percentage // "" | tostring),
  (.rate_limits.seven_day.used_percentage // "" | tostring)
] | join("\u001f")')
EOF

i_dir=$(printf '\357\201\274')       # U+F07C  folder open
i_branch=$(printf '\357\204\246')    # U+F126  code fork (same as p10k VCS_BRANCH_ICON)
i_model=$(printf '\363\260\232\251') # U+F06A9 robot
i_ctx=$(printf '\363\260\215\233')   # U+F035B memory chip
i_five=$(printf '\357\200\227')      # U+F017  clock
i_week=$(printf '\357\201\263')      # U+F073  calendar

# Directory, with $HOME shown as ~
dir="$cwd"
case "$dir" in
    "$HOME") dir="~" ;;
    "$HOME"/*) dir="~${dir#"$HOME"}" ;;
esac

# Git branch and state; no optional locks
branch=""; flags=""; color="32"
if git --no-optional-locks -C "$cwd" rev-parse --git-dir > /dev/null 2>&1; then
    branch=$(git --no-optional-locks -C "$cwd" symbolic-ref --short HEAD 2>/dev/null || git --no-optional-locks -C "$cwd" rev-parse --short HEAD 2>/dev/null)
    st=$(git --no-optional-locks -C "$cwd" status --porcelain 2>/dev/null)
    if [ -n "$st" ]; then
        color="33"  # yellow when dirty
        echo "$st" | grep -q '^??' && flags="$flags?"
        echo "$st" | grep -q '^[MADRC]' && flags="$flags+"
        echo "$st" | grep -q '^.[MD]' && flags="$flags!"
    fi
fi

printf "\033[34m%s %s\033[0m" "$i_dir" "$dir"
[ -n "$branch" ] && printf " \033[%sm%s %s%s\033[0m" "$color" "$i_branch" "$branch" "${flags:+ $flags}"
[ -n "$model" ] && printf " \033[36m%s %s\033[0m" "$i_model" "$model"
[ -n "$used" ] && printf " \033[90m%s %.0f%%\033[0m" "$i_ctx" "$used"
# Usage segment: grey, red when the shown percentage is over 80
usage() {
    pct=$(printf '%.0f' "$3")
    c=90; [ "$pct" -gt 80 ] && c=31
    printf " \033[%sm%s %s %s%%\033[0m" "$c" "$1" "$2" "$pct"
}
[ -n "$five" ] && usage "$i_five" 5h "$five"
[ -n "$week" ] && usage "$i_week" 7d "$week"
printf "\n"
