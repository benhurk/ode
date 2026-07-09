#!/usr/bin/env bash

set -e

cmd="$(basename "$0")"

data_dir="$HOME/.local/share/ode"
term_cache="$data_dir/.term"

mkdir -p "$data_dir"
touch "$term_cache"

tr_path() {
    echo "$1" | tr -d '[:punct:]'
}

get_term() {
    cached="$(cat "$term_cache")"

    if [ -n "$cached" ]; then
        term="$cached"
    else
        # https://github.com/i3/i3/blob/next/i3-sensible-terminal
        # Give priority to non default distro/DE terminal emulators as those can be installed but not used
        for terminal in "$TERMINAL" x-terminal-emulator kitty alacritty ghostty foot guake tilda hyper wezterm rio urxvt termite terminology qterminal mate-terminal gnome-terminal konsole terminator xfce4-terminal rxvt termit Eterm aterm uxterm xterm roxterm lxterminal st lilyterm tilix terminix; do
            if command -v "$terminal" > /dev/null 2>&1; then
                term="$terminal"
                echo "$term" > "$term_cache"
            fi
        done
    fi

    if [ -z "$term" ]; then
        echo "Could not find a terminal emulator." >/dev/stderr && exit 1
    fi

    echo "$term"
}

print_usage() {
    echo -e "Usage: $cmd <dir?>
Opens a new terminal window in the specified directory and executes the command assigned to it. Call without arguments to fzf select.

Usage: $cmd <option>
Options:

-a <command?> <dir?>          create an entry for the current directory. Use quotes if the command includes spaces. If no dir is passed, the current working directory is used.
-h                            print the help message.
-l                            print available entries.
-r <dir?>                     remove the entry for the specified directory. Call without arguments to pass the current working directory."
}

list() {
    for data_file in $(ls "$data_dir");
    do
        entry_path=$(sed -n "1p" "$data_dir/$data_file")
        entry_cmd=$(sed -n "2p" "$data_dir/$data_file")

        if [ -z "$entry_cmd" ]; then
            entry_cmd="\$"
        fi

        if [ ! -d "$entry_path" ]; then   # remove entries for directories that don't exist
            rm "$data_dir/$(tr_path "$entry_path").txt"
            continue
        fi

        echo "${entry_path/#$HOME/\~} -> $entry_cmd"
    done
}

add() {
    command="$1"

    if [ -n "$2" ]; then dir="${2/#\~/$HOME}"; else dir="$PWD"; fi
    no_slash_path=$(tr_path "$dir")

    if [ "$(ls "$data_dir" | grep -e "$no_slash_path.txt")" ]; then
        echo "An entry for '$dir' already exists." && exit 1
    fi

    data_file="$data_dir/$no_slash_path.txt"
    touch "$data_file"
    echo -e "$dir\n$command" >> "$data_file"

    echo "Entry successfully created."
}

remove() {
    if [ -n "$1" ]; then
        data_file="$data_dir/$(tr_path "$1").txt"

        if [ -f "$data_file" ]; then
            rm "$data_file"
            echo "Entry for '$1' successfully removed."
        else
            echo "Entry for '$1' not found." && exit 1
        fi
    else
        data_file="$data_dir/$(tr_path "$PWD").txt"

        if [ -f "$data_file" ]; then
            rm "$data_file"
            echo "Entry for '$PWD' successfully removed."
        else
            echo "Entry for '$PWD' not found." && exit 1
        fi
    fi
}

open() {
    if [ -n "$1" ]; then
        data_file="$data_dir/$(tr_path "${1/#\~/$HOME}").txt"

        if [ -f "$data_file" ]; then
            entry_dir=$(sed -n "1p" "$data_file")
            entry_cmd=$(sed -n "2p" "$data_file")
        else
            echo "Entry for '$1' not found." && exit 1
        fi
    elif fzf --version >/dev/null; then
        fzf_result="$(list | fzf)"

        if [ -n "$fzf_result" ]; then
            result_dir="$(echo "$fzf_result" | awk -F ' -> ' '{print $1}')"
            data_file="$data_dir/$(tr_path "${result_dir/#\~/$HOME}").txt"

            entry_dir=$(sed -n "1p" "$data_file")
            entry_cmd=$(sed -n "2p" "$data_file")
        fi
    else
        echo "Please specify a directory to open. (fzf not found)" && exit 1
    fi

    term="$(get_term)"

    # open
    "$term" --working-directory "$entry_dir" --hold sh -c "$entry_cmd" &
}

if getopts "ahlr" opt; then
    case "$opt" in
        a) add "${@:2}" ;;
        h) print_usage ;;
        l) list ;;
        r) remove "${@:2}" ;;
        \?) exit 1 ;;
    esac
else
    open "$@"
fi
