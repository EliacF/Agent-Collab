#!/usr/bin/env bash

# Convert Windows drive paths passed as CLI arguments into the current Bash
# environment's native path format. Git Bash provides cygpath; WSL provides
# wslpath. POSIX paths are returned unchanged.
agent_collab_normalize_path() {
  local input="${1:-}"

  if [[ "$input" =~ ^[A-Za-z]:[\\/].* ]]; then
    if [[ -n "${WSL_DISTRO_NAME:-}${WSL_INTEROP:-}" ]] && command -v wslpath >/dev/null 2>&1; then
      wslpath -u "$input"
    elif command -v cygpath >/dev/null 2>&1; then
      cygpath -u "$input"
    elif command -v wslpath >/dev/null 2>&1; then
      wslpath -u "$input"
    else
      printf '[Agent-Collab] ERROR: Windows path cannot be converted in this Bash environment: %s\n' "$input" >&2
      printf '[Agent-Collab] Install Git for Windows (Git Bash) or use the environment native path.\n' >&2
      return 2
    fi
  elif [[ "$input" =~ ^[A-Za-z]:[^\\/].* ]]; then
    printf '[Agent-Collab] ERROR: Windows drive path is missing the separator after the drive: %s\n' "$input" >&2
    printf '[Agent-Collab] Use an absolute form such as C:/Users/name/project.\n' >&2
    return 2
  else
    printf '%s\n' "$input"
  fi
}
