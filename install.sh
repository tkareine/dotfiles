#!/usr/bin/env bash

set -euo pipefail

# Needed for determining $SOURCE_DIR and expanding pattern bin/*
cd "${0%/*}" || exit 1
SOURCE_DIR=$(pwd -P)

INSTALL_DOTFILES_BY_COPYING_DARWIN=(
    # XCode preferences must be copied instead of symlinking, because
    # modifying them in XCode replaces the symlink with a new copy.
    Library/Developer/Xcode/UserData/KeyBindings/tkareine.idekeybindings

    # Must be copied, symlinked file has no effect.
    Library/KeyBindings/DefaultKeyBinding.dict
)

INSTALL_DOTFILES_BY_SYMLINKING_COMMON=(
    .bash_profile
    .bashrc
    .bashrc-common.sh
    .bashrc-ps1.sh
    .bashrc-support.sh
    .bundle/config
    .cargo/config.toml
    .config/colima/_templates/default.yaml
    .config/delta/config
    .config/git/config
    .config/git/ignore
    .config/ghostty/config.ghostty
    .config/homebrew/Brewfile
    .config/homebrew/brew.env
    .config/k9s/config.yaml
    .config/lazygit/config.yml
    .config/pgcli/config
    .config/rubocop/config.yml
    .config/tmux/tmux.conf
    .config/vim/vimrc
    .ctags.d/custom.ctags
    .dircolors
    .eslintrc.json
    .gemrc
    .globalrc
    .inputrc
    .irbrc
    .lein/profiles.clj
    .npmrc
    .prettierrc.mjs
    .psqlrc
    .ripgreprc
    .rustfmt.toml
    bin/ansi-colors.sh
    bin/curl-time
    bin/git-short-rev
    bin/psql-jq
    bin/ssl-tool
    bin/teebug
    bin/tools-update
    bin/yaml2json
)

INSTALL_DOTFILES_BY_SYMLINKING_DARWIN=(
    .macos.sh
    'Library/Application Support/Firefox/Profiles/tkareine/user.js'
    'Library/Application Support/Firefox/profiles.ini.example'
    'Library/Application Support/JetBrains/IntelliJIdea2026.3/idea.vmoptions'
    'Library/Application Support/iTerm2/DynamicProfiles/dynamic-profiles.json'
    Library/Thunderbird/Profiles/tkareine/user.js
    Library/Thunderbird/profiles.ini.example
)

# shellcheck disable=2034
declare -A INSTALL_SYMLINKS_DARWIN=(
    ["$HOME/.nodes/node-26"]=/opt/homebrew/opt/node@26
    ["$HOME/.rubies/ruby-4"]=/opt/homebrew/opt/ruby@4
)

print_error() {
    echo "$@" >&2
}

print_usage() {
    cat <<EOF
Usage: ${0##*/} [-f] [-h]
Install dotfiles by copying or symlinking to user's home directory.

    -h, --help      display this help and exit
    -f, --force     overwrite existing installed files
EOF
}

install_copy() {
    local source=$1 destination=$2

    if [[ $# -le 1 || -z $source || -z $destination ]]; then
        print_error "install_copy(): expect source and destination as parameters"
        return 1
    fi

    if [[ -f $destination ]] && cmp -s "$source" "$destination"; then
        echo "installed already, skipping: $destination"
    elif [[ ! -e $destination || $FORCE_INSTALL ]]; then
        echo "copying: $source -> $destination"
        mkdir -p "$(dirname "$destination")"
        # Delete potential destination file that is a symlink to avoid
        # following it
        rm -f "$destination"
        cp "$source" "$destination"
    else
        echo "exists already, skipping: $destination"
    fi
}

install_symlink() {
    local source=$1 target=$2

    if [[ $# -le 1 || -z $source || -z $target ]]; then
        print_error "install_symlink(): expect source and target as parameters"
        return 1
    fi

    if [[ -L $target && $(readlink "$target") = "$source" ]]; then
        echo "installed already, skipping: $target"
    elif [[ ! -e $target || $FORCE_INSTALL ]]; then
        echo "symlinking: $target -> $source"
        mkdir -p "$(dirname "$target")"
        # Delete potential target file to force using the expected
        # source. At least on macOS, `ln -sf` does not unlink the target
        # if source is a symlink which differs from the expected source.
        rm -f "$target"
        ln -s "$source" "$target"
    else
        echo "exists already, skipping: $target"
    fi
}

install_dotfiles_by_copying() {
    if [[ $# -le 0 ]]; then
        print_error "install_dotfiles_by_copying(): expect file paths as parameters"
        return 1
    fi

    local file
    for file in "$@"; do
        install_copy "$SOURCE_DIR/$file" ~/"$file"
    done
}

install_dotfiles_by_symlinking() {
    if [[ $# -le 0 ]]; then
        print_error "install_dotfiles_by_symlinking(): expect file paths as parameters"
        return 1
    fi

    local file
    for file in "$@"; do
        install_symlink "$SOURCE_DIR/$file" ~/"$file"
    done
}

install_symlinks() {
    if [[ $# -le 0 || -z $1 ]]; then
        print_error "install_symlinks(): expects reference to associated array name, where the array maps destination file paths to source file paths"
        return 1
    fi

    local -n asso_array_ref
    asso_array_ref=$1

    local destination
    for destination in "${!asso_array_ref[@]}"; do
        install_symlink "${asso_array_ref[$destination]}" "$destination"
    done
}

FORCE_INSTALL=

while :; do
    case ${1:-} in
        -h | -\? | --help)
            print_usage
            exit
            ;;
        -f | --force)
            FORCE_INSTALL=1
            ;;
        *)
            break
            ;;
    esac

    shift
done

install_dotfiles_by_symlinking "${INSTALL_DOTFILES_BY_SYMLINKING_COMMON[@]}"

if [[ $OSTYPE == darwin* ]]; then
    install_dotfiles_by_copying "${INSTALL_DOTFILES_BY_COPYING_DARWIN[@]}"
    install_dotfiles_by_symlinking "${INSTALL_DOTFILES_BY_SYMLINKING_DARWIN[@]}"
    install_symlinks INSTALL_SYMLINKS_DARWIN
fi
