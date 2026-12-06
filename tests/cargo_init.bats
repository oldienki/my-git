#!/usr/bin/env bats

REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"

setup() {
    TEST_HOME="$(mktemp -d)"
    export HOME="$TEST_HOME"
    export XDG_CONFIG_HOME="$TEST_HOME/xdg"
    mkdir -p "$XDG_CONFIG_HOME/my-git/profiles" "$XDG_CONFIG_HOME/my-git/keys"

    printf 'name = Jane Doe\nemail = jane@example.com\nssh_key = work\n' \
        > "$XDG_CONFIG_HOME/my-git/profiles/work"
    touch "$XDG_CONFIG_HOME/my-git/keys/work"

    REPO_DIR="$TEST_HOME/my-app-rs"
    "$REPO_ROOT/git-init" work "$REPO_DIR" >/dev/null
}

teardown() {
    rm -rf "$TEST_HOME"
}

@test "git-cargo-init falls back to name and email when author is not set" {
    run "$REPO_ROOT/git-cargo-init" "$REPO_DIR"
    [ "$status" -eq 0 ]
    grep -qF 'authors = ["Jane Doe <jane@example.com>"]' "$REPO_DIR/Cargo.toml"
}

@test "git-cargo-init uses author field from profile when defined" {
    printf 'author = Acme Corp <oss@acme.example>\n' >> "$XDG_CONFIG_HOME/my-git/profiles/work"
    run "$REPO_ROOT/git-cargo-init" "$REPO_DIR"
    [ "$status" -eq 0 ]
    grep -qF 'authors = ["Acme Corp <oss@acme.example>"]' "$REPO_DIR/Cargo.toml"
}

@test "git-cargo-init uses author field without email when defined" {
    printf 'author = "Acme Corp"\n' >> "$XDG_CONFIG_HOME/my-git/profiles/work"
    run "$REPO_ROOT/git-cargo-init" "$REPO_DIR"
    [ "$status" -eq 0 ]
    grep -qF 'authors = ["Acme Corp"]' "$REPO_DIR/Cargo.toml"
}

@test "git-cargo-init falls back to name and email when author is empty" {
    printf 'author = \n' >> "$XDG_CONFIG_HOME/my-git/profiles/work"
    run "$REPO_ROOT/git-cargo-init" "$REPO_DIR"
    [ "$status" -eq 0 ]
    grep -qF 'authors = ["Jane Doe <jane@example.com>"]' "$REPO_DIR/Cargo.toml"
}
