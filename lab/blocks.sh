#!/usr/bin/env bash
# Run guide blocks from a file in one shell, the way the guide shows them.
# A line "### NAME" starts a block; the lines up to the next one are its commands.
run_blocks() {
  local __bf=$1 __bn="" __bc="" __bl
  __flush() {
    [ -n "$__bn" ] || return 0
    echo "##[group]$__bn"
    printf '%s' "$__bc" | sed 's/^/$ /'
    eval "$__bc" </dev/null
    echo "[exit $?]"
    echo "##[endgroup]"
  }
  while IFS= read -r __bl || [ -n "$__bl" ]; do
    if [[ $__bl == '### '* ]]; then
      __flush
      __bn=${__bl#'### '}
      __bc=""
    else
      __bc+="$__bl"$'\n'
    fi
  done < "$__bf"
  __flush
}
