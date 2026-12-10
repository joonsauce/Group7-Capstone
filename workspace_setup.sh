#!/bin/bash

temp=$(dirname "$(realpath ${BASH_SOURCE[0]})")

export REPO_ROOT="$temp"

(
    case "${1-}" in
        antigravity|codex) link_path="$REPO_ROOT/.agents" ;;
        claude) link_path="$REPO_ROOT/.claude" ;;
        *) exit 0 ;;
    esac

    provider_skills="$REPO_ROOT/.skills/$1/skills"
    common_skills="$REPO_ROOT/.skills/common/skills"
    if [[ ! -d "$provider_skills" || ! -d "$common_skills" ]]; then
        printf 'Provider or common skills directory is missing.\n' >&2
        exit 1
    fi

    if [[ -L "$link_path" ]]; then
        rm -- "$link_path" || exit 1
    fi
    if [[ -e "$link_path" && ! -d "$link_path" ]]; then
        printf 'Cannot use %s because it is not a directory.\n' "$link_path" >&2
        exit 1
    fi
    mkdir -p "$link_path" || exit 1

    skills_path="$link_path/skills"
    if [[ -L "$skills_path" ]]; then
        printf 'Workspace skills path must not be a symlink: %s\n' "$skills_path" >&2
        exit 1
    fi
    mkdir -p "$skills_path" || exit 1

    shopt -s dotglob nullglob
    for existing in "$skills_path"/*; do
        [[ -e "$existing" || -L "$existing" ]] || continue
        if [[ -L "$existing" ]]; then
            rm -- "$existing" || exit 1
        fi
    done

    for source in "$provider_skills" "$common_skills"; do
        for skill in "$source"/*; do
            [[ -d "$skill" ]] || continue
            skill_link="$skills_path/${skill##*/}"
            if [[ -e "$skill_link" || -L "$skill_link" ]]; then
                if [[ "$source" == "$common_skills" && -L "$skill_link" ]]; then
                    continue
                fi
                printf 'Skill name conflicts with existing workspace content: %s\n' "$skill_link" >&2
                exit 1
            fi
            ln -s "$skill" "$skill_link" || exit 1
        done
    done

)
