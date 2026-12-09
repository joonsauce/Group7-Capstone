#!/bin/bash

temp=$(dirname "$(realpath ${BASH_SOURCE[0]})")

export REPO_ROOT="$temp"

(
    case "${1-}" in
        antigravity|codex) link_path="$REPO_ROOT/.agents" ;;
        claude) link_path="$REPO_ROOT/.claude" ;;
        *) exit 0 ;;
    esac

    if [[ -e "$link_path" && ! -L "$link_path" ]]; then
        printf 'Cannot create symlink because %s already exists.\n' "$link_path" >&2
        exit 1
    fi

    ln -sfn ".skills/$1" "$link_path"
)
