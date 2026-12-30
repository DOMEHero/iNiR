#!/usr/bin/env bash

# Library file: intended to be sourced by other scripts.
# Do not set shell options here; callers own execution mode.

# Canonical iNiR config directory is ~/.config/inir.
# Legacy installs used ~/.config/illogical-impulse.
#
# Compatibility policy:
# - If legacy dir exists as a real directory, keep using it.
# - If legacy is a symlink and new dir exists, use new dir.
# - If only one exists, use that one.
# - If none exists, default to new dir.

XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

INIR_CONFIG_DIR_NEW="${XDG_CONFIG_HOME}/inir"
INIR_CONFIG_DIR_OLD="${XDG_CONFIG_HOME}/illogical-impulse"

inir_config_dir() {
    # Legacy symlink -> new (post-migration steady state)
    if [[ -L "$INIR_CONFIG_DIR_OLD" && -d "$INIR_CONFIG_DIR_NEW" ]]; then
        printf '%s\n' "$INIR_CONFIG_DIR_NEW"
        return
    fi

    # Legacy real directory wins for backwards compatibility.
    if [[ -d "$INIR_CONFIG_DIR_OLD" ]]; then
        printf '%s\n' "$INIR_CONFIG_DIR_OLD"
        return
    fi

    # New path when legacy is absent.
    if [[ -d "$INIR_CONFIG_DIR_NEW" ]]; then
        printf '%s\n' "$INIR_CONFIG_DIR_NEW"
        return
    fi

    # Fresh install default.
    printf '%s\n' "$INIR_CONFIG_DIR_NEW"
}

inir_config_file() {
    printf '%s/config.json\n' "$(inir_config_dir)"
}

# A package (Nix, `make install`) ships the base read-only and the shell runs the person's copy of it
# (~/.config/quickshell/inir). The stamp names the payload that copy came from: the launcher syncs it again only
# when the package moved.
inir_package_stamp_file() {
    printf '%s/inir/package\n' "${XDG_STATE_HOME:-$HOME/.local/state}"
}

inir_package_stamp() {
    local dir sum
    dir="$(readlink -f "$1" 2>/dev/null || printf '%s' "$1")"
    sum="$(cksum < "$dir/version.json" 2>/dev/null)"
    printf '%s %s\n' "$dir" "${sum%% *}"
}

inir_write_package_stamp() {
    local file
    file="$(inir_package_stamp_file)"
    mkdir -p "${file%/*}" && inir_package_stamp "$1" > "$file"
}


# The prebuilt CLI and accelerator look for $XDG_CONFIG_HOME/niri/config.kdl.
# Scope the alternate view to one command, never to the whole desktop.
inir_with_niri_config() (
    local config_home="$XDG_CONFIG_HOME" config="${NIRI_CONFIG:-}" dir view name
    if [[ -z "$config" || "$config" == "$config_home/niri/config.kdl" ]]; then
        "$@"
        exit $?
    fi
    [[ $config == /* ]] || config="$PWD/$config"
    view=$(mktemp -d "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/inir-niri.XXXXXXXX") || exit 1
    trap 'rm -rf -- "$view"' EXIT
    for name in inir illogical-impulse quickshell; do
        ln -s -- "$config_home/$name" "$view/$name" || exit 1
    done
    dir=${config%/*}
    if [[ ${config##*/} == config.kdl ]]; then
        ln -s -- "$dir" "$view/niri" || exit 1
    else
        mkdir "$view/niri" || exit 1
        ln -s -- "$config" "$view/niri/config.kdl" || exit 1
        ln -s -- "$dir/config.d" "$view/niri/config.d" || exit 1
    fi
    export XDG_CONFIG_HOME="$view"
    "$@"
)
