#!/usr/bin/env fish
# Isolated unit tests for install.fish (never modifies the real $HOME).

set -l script_dir (path resolve -- (status dirname))
set -l install_script "$script_dir/install.fish"
set -g _pass_count 0
set -g _fail_count 0
set -g _tmp_dir (mktemp -d)

function _cleanup --on-event fish_exit
    if test -n "$_tmp_dir"; and test -d "$_tmp_dir"
        rm -rf "$_tmp_dir"
    end
end

function assert_ok -a desc rc
    if test $rc -eq 0
        set _pass_count (math "$_pass_count + 1")
        echo "PASS: $desc"
    else
        set _fail_count (math "$_fail_count + 1")
        echo "FAIL: $desc (exit=$rc)" >&2
    end
end

function assert_fail -a desc rc
    if test $rc -ne 0
        set _pass_count (math "$_pass_count + 1")
        echo "PASS: $desc"
    else
        set _fail_count (math "$_fail_count + 1")
        echo "FAIL: $desc (expected non-zero exit)" >&2
    end
end

function assert_eq -a desc expected actual
    if test "$expected" = "$actual"
        set _pass_count (math "$_pass_count + 1")
        echo "PASS: $desc"
    else
        set _fail_count (math "$_fail_count + 1")
        echo "FAIL: $desc (expected='$expected', actual='$actual')" >&2
    end
end

function new_home -a label
    set -l h "$_tmp_dir/$label"
    mkdir -p "$h"
    echo "$h"
end

# 1. No args exits non-zero and prints usage
set -l h1 (new_home no-args)
set -l no_args_out (env HOME="$h1" fish "$install_script" 2>&1)
assert_fail "no args exits non-zero" $status
string match -q '*Usage:*' -- "$no_args_out"
assert_ok "no args prints Usage" $status

# 2. Single target installs only that config
set -l h2 (new_home single-jj)
env HOME="$h2" fish "$install_script" jj >/dev/null
assert_ok "install.fish jj exits 0" $status
assert_eq "jj config symlink target" "$script_dir/.config/jj/config.toml" (readlink "$h2/.config/jj/config.toml")
test ! -e "$h2/.config/ghostty"
assert_ok "single target leaves ghostty untouched" $status

# 3. Collision backs up existing file with original contents
set -l h3 (new_home backup)
mkdir -p "$h3/.config/jj"
echo "original-content" > "$h3/.config/jj/config.toml"
env HOME="$h3" fish "$install_script" jj >/dev/null
assert_ok "backup collision install exits 0" $status
assert_eq "replaced with symlink" "$script_dir/.config/jj/config.toml" (readlink "$h3/.config/jj/config.toml")
set -l backed_up $h3/.config-backup/*/.config/jj/config.toml
assert_eq "backup file created" "1" (count $backed_up)
assert_eq "backup preserves content" "original-content" (cat "$backed_up[1]")

# 4. Re-running is idempotent (no new backup dir created)
rm -rf "$h3/.config-backup"
env HOME="$h3" fish "$install_script" jj >/dev/null
assert_ok "idempotent re-run exits 0" $status
test ! -e "$h3/.config-backup"
assert_ok "idempotent re-run creates no backup" $status
assert_eq "symlink still intact" "$script_dir/.config/jj/config.toml" (readlink "$h3/.config/jj/config.toml")

# 5. Dangling symlink cleanup removes only dangling links into this repo
set -l h5 (new_home dangling)
mkdir -p "$h5/.config/jj"
ln -s "$script_dir/.config/jj/OLD.toml" "$h5/.config/jj/OLD.toml"
ln -s "/nonexistent/outside-dotfiles" "$h5/.config/jj/OUTSIDE.toml"
env HOME="$h5" fish "$install_script" jj >/dev/null
assert_ok "dangling cleanup run exits 0" $status
test ! -L "$h5/.config/jj/OLD.toml"
assert_ok "dangling symlink into repo removed" $status
test -L "$h5/.config/jj/OUTSIDE.toml"
assert_ok "dangling symlink outside repo preserved" $status
test -L "$h5/.config/jj/config.toml"
assert_ok "valid symlink into repo preserved" $status

# 6. install.fish all symlinks nested .config/* files
set -l h6 (new_home all)
env HOME="$h6" fish "$install_script" all >/dev/null
assert_ok "install.fish all exits 0" $status
for rel in \
    .config/fish/config.fish \
    .config/fish/functions/fish_prompt.fish \
    .config/ghostty/config \
    .config/jj/config.toml \
    .config/zellij/config.kdl
    assert_eq "all symlinks $rel" "$script_dir/$rel" (readlink "$h6/$rel")
end

# 7. Unknown config logs an error message and exits non-zero
set -l h7 (new_home unknown)
set -l unknown_out (env HOME="$h7" fish "$install_script" nonexistent 2>&1)
assert_fail "unknown config exits non-zero" $status
string match -q '*Error:*' -- "$unknown_out"
assert_ok "unknown config logs Error" $status

# 8. Top-level dot-directory (.gemini): backup, symlink, unbounded cleanup, idempotency
set -l h8 (new_home gemini)
mkdir -p "$h8/.gemini/old-subdir" "$h8/.gemini/antigravity-cli"
echo "old-agents" > "$h8/.gemini/AGENTS.md"
ln -s "$script_dir/.gemini/old-subdir/OLD.md" "$h8/.gemini/old-subdir/OLD.md"
ln -s "/nonexistent/outside-dotfiles" "$h8/.gemini/antigravity-cli/external"
env HOME="$h8" fish "$install_script" gemini >/dev/null
assert_ok "install.fish gemini exits 0" $status
assert_eq "gemini AGENTS.md symlink target" "$script_dir/.gemini/AGENTS.md" (readlink "$h8/.gemini/AGENTS.md")
set -l gemini_backup $h8/.config-backup/*/.gemini/AGENTS.md
assert_eq "gemini backup created" "1" (count $gemini_backup)
test ! -L "$h8/.gemini/old-subdir/OLD.md"
assert_ok "nested dangling symlink into repo removed" $status
test -L "$h8/.gemini/antigravity-cli/external"
assert_ok "external symlink in antigravity-cli preserved" $status
rm -rf "$h8/.config-backup"
env HOME="$h8" fish "$install_script" gemini >/dev/null
assert_ok "gemini re-run exits 0" $status
test ! -e "$h8/.config-backup"
assert_ok "gemini re-run is idempotent" $status

# 9. install.fish all includes .gemini/AGENTS.md; repo metadata dot-dirs are excluded
assert_eq "all symlinks .gemini/AGENTS.md" "$script_dir/.gemini/AGENTS.md" (readlink "$h6/.gemini/AGENTS.md")
test ! -e "$h6/.github"
assert_ok "all does not install .github" $status
env HOME="$h7" fish "$install_script" git >/dev/null 2>&1
assert_fail "git dot-dir is excluded" $status
env HOME="$h7" fish "$install_script" github >/dev/null 2>&1
assert_fail "github dot-dir is excluded" $status

echo ""
echo "Results: $_pass_count passed, $_fail_count failed"
test $_fail_count -eq 0
