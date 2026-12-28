#!/usr/bin/env fish

set DOTFILES_DIR (cd (dirname (status filename)); and pwd)
set BACKUP_DIR "$HOME/.config-backup/"(date +'%Y-%m-%d_%H%M%S')

function usage
    echo "Usage: ./install.fish <config-name> | all"
    echo "Installs configurations from the dotfiles repo into ~/.config and top-level dot-directories (e.g. ~/.gemini) by symlinking individual files"
    echo "Example: ./install.fish jj"
    echo "         ./install.fish gemini"
    echo "         ./install.fish all"
    exit 1
end

if test (count $argv) -lt 1
    usage
end

set TARGET $argv[1]

# Log helpers
function log_header -a title
    set -l color_cyan (set_color cyan)
    set -l color_bold (set_color --bold)
    set -l color_normal (set_color normal)
    echo ""
    echo "$color_bold$color_cyan==> Installing: $title$color_normal"
end

function log_success -a msg
    set -l color_green (set_color green)
    set -l color_normal (set_color normal)
    echo "  $color_green✔$color_normal $msg"
end

function log_backup -a msg
    set -l color_yellow (set_color yellow)
    set -l color_normal (set_color normal)
    echo "  $color_yellow↺$color_normal $msg"
end

function log_info -a msg
    set -l color_cyan (set_color cyan)
    set -l color_normal (set_color normal)
    echo "  $color_cyanℹ$color_normal $msg"
end

function log_error -a msg
    set -l color_red (set_color red)
    set -l color_normal (set_color normal)
    echo "  $color_red✘$color_normal Error: $msg"
end

function cleanup_dangling_symlinks -a dest_dir
    if not test -d "$dest_dir"
        return 0
    end

    # Find all symlinks in the destination directory
    for link in (find "$dest_dir" -type l)
        # Skip if the symlink is NOT dangling (target exists)
        if test -e "$link"
            continue
        end

        # Verify the symlink points to our dotfiles directory before deleting
        set target (readlink "$link")
        if not string match -q "$DOTFILES_DIR*" "$target"
            continue
        end

        log_info "Removing dangling symlink: $link"
        rm "$link"
    end
end

function install_file -a src dest
    set dest_parent (dirname "$dest")

    # Ensure parent directory of the destination exists
    mkdir -p "$dest_parent"

    # If destination exists
    if test -e "$dest"; or test -L "$dest"
        # If it's already a symlink pointing to the correct place, do nothing
        if test -L "$dest"; and test (readlink "$dest") = "$src"
            return 0
        end

        # Compute relative backup path based on home directory structure
        set rel_from_home (string replace "$HOME/" "" "$dest")
        set backup_dest "$BACKUP_DIR/$rel_from_home"

        log_backup "Backing up existing file: $rel_from_home"
        mkdir -p (dirname "$backup_dest")
        mv "$dest" "$backup_dest"
    end

    # Create the symlink
    # Display relative path for cleaner output
    set rel_dest (string replace "$HOME/" "~/" "$dest")
    set rel_src (string replace "$DOTFILES_DIR/" "" "$src")
    log_success "Symlinked $rel_dest -> $rel_src"
    ln -s "$src" "$dest"
end

function install_config -a name
    set -l src_dir ""
    set -l dest_dir ""

    if test -d "$DOTFILES_DIR/.config/$name"; or test -f "$DOTFILES_DIR/.config/$name"
        set src_dir "$DOTFILES_DIR/.config/$name"
        set dest_dir "$HOME/.config/$name"
    else if not contains -- "$name" git github jj config; and begin; test -d "$DOTFILES_DIR/.$name"; or test -f "$DOTFILES_DIR/.$name"; end
        set src_dir "$DOTFILES_DIR/.$name"
        set dest_dir "$HOME/.$name"
    else
        log_error "Configuration '$name' does not exist in dotfiles/.config or dotfiles/."
        return 1
    end

    log_header "$name"

    # If source is an individual file, install it directly
    if test -f "$src_dir"
        install_file "$src_dir" "$dest_dir"
        return 0
    end

    # Recreate directory structure and symlink each file individually
    find "$src_dir" -type f | while read -l src_file
        # Compute relative path from src_dir
        set rel_path (string replace "$src_dir/" "" "$src_file")
        set dest_file "$dest_dir/$rel_path"

        install_file "$src_file" "$dest_file"
    end

    # Clean up any dangling symlinks inside this configuration directory
    cleanup_dangling_symlinks "$dest_dir"
end

if test "$TARGET" != "all"
    install_config "$TARGET"
    exit $status
end

# Install all items inside .config/
for item in $DOTFILES_DIR/.config/*
    if test -d "$item"; or test -f "$item"
        set name (basename "$item")
        install_config "$name"
    end
end

# Install top-level dot-directories (e.g. .gemini/)
for item in $DOTFILES_DIR/.*
    set name (basename "$item")
    if contains -- "$name" . .. .git .github .jj .config
        continue
    end
    if test -d "$item"
        install_config (string sub -s 2 -- "$name")
    end
end
echo ""
