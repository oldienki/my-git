#!/usr/bin/env bash
# Autocompletion script for my-git CLI tools

_my_git_get_profiles() {
    local profiles_dir="${XDG_CONFIG_HOME:-$HOME/.config}/my-git/profiles"
    if [ -d "$profiles_dir" ]; then
        command ls -1 "$profiles_dir" 2>/dev/null
    fi
}

# Completion for git-clone
_my_git_clone_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"

    # First argument is always a profile name
    if [ "$COMP_CWORD" -eq 1 ]; then
        COMPREPLY=( $(compgen -W "$(_my_git_get_profiles)" -- "$cur") )
        return 0
    fi
}
complete -F _my_git_clone_complete git-clone

# Completion for git-init
_my_git_init_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"

    if [ "$COMP_CWORD" -eq 1 ]; then
        COMPREPLY=( $(compgen -W "$(_my_git_get_profiles)" -- "$cur") )
    elif [ "$COMP_CWORD" -eq 2 ]; then
        # Second optional argument is a target directory
        COMPREPLY=( $(compgen -d -- "$cur") )
    fi
}
complete -F _my_git_init_complete git-init

# Completion for git-set-profile
_my_git_set_profile_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"

    if [ "$COMP_CWORD" -eq 1 ]; then
        COMPREPLY=( $(compgen -W "$(_my_git_get_profiles)" -- "$cur") )
    fi
}
complete -F _my_git_set_profile_complete git-set-profile

# Completion for git-refresh
_git_refresh_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"

    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--force -f --help -h" -- "$cur") )
    fi
}
complete -F _git_refresh_complete git-refresh

# Completion for git-export-profile
_my_git_export_profile_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    local prev="${COMP_WORDS[COMP_CWORD-1]}"

    if [[ "$prev" == "-o" || "$prev" == "--output" ]]; then
        COMPREPLY=( $(compgen -f -- "$cur") )
        return 0
    fi

    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--all -a --output -o --help -h" -- "$cur") )
    else
        COMPREPLY=( $(compgen -W "$(_my_git_get_profiles)" -- "$cur") )
    fi
}
complete -F _my_git_export_profile_complete git-export-profile

# Completion for git-import-profile
_my_git_import_profile_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"

    if [ "$COMP_CWORD" -eq 1 ]; then
        # Suggest .tar.enc files first, otherwise fallback to any file
        local archives
        archives=$(compgen -f -X '!*.tar.enc' -- "$cur")
        if [ -n "$archives" ]; then
            COMPREPLY=( $archives )
        else
            COMPREPLY=( $(compgen -f -- "$cur") )
        fi
        return 0
    fi

    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--list -l --all -a --help -h" -- "$cur") )
    fi
}
complete -F _my_git_import_profile_complete git-import-profile

# Completion for install-my-git
_install_my_git_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"

    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--force -f --help -h" -- "$cur") )
    else
        COMPREPLY=( $(compgen -d -- "$cur") )
    fi
}
complete -F _install_my_git_complete install-my-git

_git_cargo_publish_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--dry-run --allow-dirty --no-verify --registry --help -h" -- "$cur") )
    fi
}
complete -F _git_cargo_publish_complete git-cargo-publish

_git_pypi_publish_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--repository --verbose --skip-existing --help -h" -- "$cur") )
    else
        COMPREPLY=( $(compgen -f -- "$cur") )
    fi
}
complete -F _git_pypi_publish_complete git-pypi-publish

# Completion for git-uv-publish
_git_uv_publish_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--dry-run --publish-url --check-url --no-progress --help -h" -- "$cur") )
    else
        COMPREPLY=( $(compgen -f -- "$cur") )
    fi
}
complete -F _git_uv_publish_complete git-uv-publish

# Completion for git-docker-publish
_git_docker_publish_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    local prev="${COMP_WORDS[COMP_CWORD-1]}"

    # Suggest popular registries after -r / --registry
    if [[ "$prev" == "-r" || "$prev" == "--registry" ]]; then
        COMPREPLY=( $(compgen -W "docker.io ghcr.io registry.gitlab.com" -- "$cur") )
        return 0
    fi

    # Do not complete username argument
    if [[ "$prev" == "-u" || "$prev" == "--user" ]]; then
        return 0
    fi

    # Suggest CLI flags
    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--registry -r --user -u --all-tags -a --quiet -q --help -h" -- "$cur") )
        return 0
    fi

    # Suggest existing local image tags from docker/podman
    local images=""
    if command -v docker >/dev/null 2>&1; then
        images=$(docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | grep -v '<none>')
    elif command -v podman >/dev/null 2>&1; then
        images=$(podman images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | grep -v '<none>')
    fi

    if [ -n "$images" ]; then
        COMPREPLY=( $(compgen -W "$images" -- "$cur") )
    fi
}
complete -F _git_docker_publish_complete git-docker-publish

# Completion for git-protect
_git_protect_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"
    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--all -a --help -h" -- "$cur") )
    else
        COMPREPLY=( $(compgen -W "$(_my_git_get_profiles)" -- "$cur") )
    fi
}
complete -F _git_protect_complete git-protect

# Completion for git-cargo-init
_git_cargo_init() {
    local cur prev
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"

    # Handle value for -p / --package and -x / --exact-package
    case "$prev" in
        -p|--package|-x|--exact-package)
            # Suggest existing crate names under crates/ as reference, or allow free text
            if [ -d "crates" ]; then
                local existing_crates
                existing_crates=$(find crates -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null || true)
                COMPREPLY=( $(compgen -W "$existing_crates" -- "$cur") )
            fi
            return 0
            ;;
    esac

    # Handle --package=<val> and --exact-package=<val>
    if [[ "$cur" == --package=* ]]; then
        local prefix="${cur#--package=}"
        if [ -d "crates" ]; then
            local existing_crates
            existing_crates=$(find crates -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null || true)
            COMPREPLY=( $(compgen -P "--package=" -W "$existing_crates" -- "$prefix") )
        fi
        return 0
    fi

    if [[ "$cur" == --exact-package=* ]]; then
        local prefix="${cur#--exact-package=}"
        if [ -d "crates" ]; then
            local existing_crates
            existing_crates=$(find crates -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null || true)
            COMPREPLY=( $(compgen -P "--exact-package=" -W "$existing_crates" -- "$prefix") )
        fi
        return 0
    fi

    # Complete flags
    if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "-p --package -x --exact-package --bin -h --help" -- "$cur") )
        return 0
    fi

    # Complete target directories for positional argument
    compopt -o dirnames 2>/dev/null || true
    COMPREPLY=( $(compgen -d -- "$cur") )
    return 0
}

complete -F _git_cargo_init git-cargo-init
