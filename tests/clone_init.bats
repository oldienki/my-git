#!/usr/bin/env bats

REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"

setup() {
    TEST_HOME="$(mktemp -d)"
    export HOME="$TEST_HOME"
    export XDG_CONFIG_HOME="$TEST_HOME/xdg"
    mkdir -p "$XDG_CONFIG_HOME/my-git/profiles" "$XDG_CONFIG_HOME/my-git/keys"

    printf 'name = Jane Doe\nemail = jane@example.com\nssh_key = work\nsigning_key = work.pub\n' \
        > "$XDG_CONFIG_HOME/my-git/profiles/work"
    printf 'name = J\nemail = j@x.com\nssh_key = plain\n' \
        > "$XDG_CONFIG_HOME/my-git/profiles/plain"
    touch "$XDG_CONFIG_HOME/my-git/keys/work" "$XDG_CONFIG_HOME/my-git/keys/work.pub" \
        "$XDG_CONFIG_HOME/my-git/keys/plain"
}

teardown() {
    rm -rf "$TEST_HOME"
}

@test "git-init writes my-git.profile" {
    run "$REPO_ROOT/git-init" work "$TEST_HOME/repo"
    [ "$status" -eq 0 ]
    [ "$(git -C "$TEST_HOME/repo" config my-git.profile)" = "work" ]
    [ "$(git -C "$TEST_HOME/repo" config user.name)" = "Jane Doe" ]
}

@test "git-init writes my-git.profile without signing_key" {
    run "$REPO_ROOT/git-init" plain "$TEST_HOME/plain-repo"
    [ "$status" -eq 0 ]
    [ "$(git -C "$TEST_HOME/plain-repo" config my-git.profile)" = "plain" ]
    [ -z "$(git -C "$TEST_HOME/plain-repo" config gpg.format 2>/dev/null || true)" ]
}

@test "git-init errors on missing profile" {
    run "$REPO_ROOT/git-init" ghost "$TEST_HOME/ghost-repo"
    [ "$status" -ne 0 ]
    [[ "$output" == *"not found"* ]]
}

@test "git-clone writes my-git.profile" {
    git init -q --bare "$TEST_HOME/remote.git"
    run "$REPO_ROOT/git-clone" work "file://$TEST_HOME/remote.git" "$TEST_HOME/clone"
    [ "$status" -eq 0 ]
    [ "$(git -C "$TEST_HOME/clone" config my-git.profile)" = "work" ]
    [ "$(git -C "$TEST_HOME/clone" config user.email)" = "jane@example.com" ]
    [ -n "$(git -C "$TEST_HOME/clone" config commit.gpgsign)" ]
}

@test "git-clone errors on missing profile" {
    run "$REPO_ROOT/git-clone" ghost "file://$TEST_HOME/remote.git" "$TEST_HOME/ghost-clone"
    [ "$status" -ne 0 ]
    [[ "$output" == *"not found"* ]]
}

# Install a git wrapper in $TEST_HOME/bin that logs clone args and rewrites
# git@github.com:<owner>/<repo> to a local bare repo under $TEST_HOME/remotes/.
setup_git_clone_stub() {
    local real_git
    real_git="$(command -v git)"
    mkdir -p "$TEST_HOME/bin" "$TEST_HOME/remotes"
    cat > "$TEST_HOME/bin/git" <<EOF
#!/usr/bin/env bash
if [ "\${1:-}" = "clone" ]; then
    printf '%s\n' "\$*" > "$TEST_HOME/git-clone.log"
    args=()
    for a in "\$@"; do
        if [[ "\$a" == git@github.com:* ]]; then
            args+=("file://$TEST_HOME/remotes/\${a#git@github.com:}")
        else
            args+=("\$a")
        fi
    done
    exec "$real_git" "\${args[@]}"
fi
exec "$real_git" "\$@"
EOF
    chmod +x "$TEST_HOME/bin/git"
    export PATH="$TEST_HOME/bin:$PATH"
}

@test "git-clone expands short repo name using github_org first" {
    setup_git_clone_stub
    printf 'github_org = acme-org\ngithub_user = janedoe\n' >> "$XDG_CONFIG_HOME/my-git/profiles/work"
    mkdir -p "$TEST_HOME/remotes/acme-org"
    git init -q --bare "$TEST_HOME/remotes/acme-org/my-service"

    mkdir -p "$TEST_HOME/workspace"
    cd "$TEST_HOME/workspace"
    run "$REPO_ROOT/git-clone" work my-service
    [ "$status" -eq 0 ]
    grep -q 'git@github.com:acme-org/my-service' "$TEST_HOME/git-clone.log"
    [ -d "$TEST_HOME/workspace/my-service/.git" ]
    [ "$(git -C "$TEST_HOME/workspace/my-service" config my-git.profile)" = "work" ]
}

@test "git-clone expands short repo name falling back to github_user" {
    setup_git_clone_stub
    printf 'github_user = octocat\n' >> "$XDG_CONFIG_HOME/my-git/profiles/plain"
    mkdir -p "$TEST_HOME/remotes/octocat"
    git init -q --bare "$TEST_HOME/remotes/octocat/hello"

    run "$REPO_ROOT/git-clone" plain hello "$TEST_HOME/custom-hello"
    [ "$status" -eq 0 ]
    grep -q 'git@github.com:octocat/hello' "$TEST_HOME/git-clone.log"
    [ "$(git -C "$TEST_HOME/custom-hello" config my-git.profile)" = "plain" ]
}

@test "git-clone errors when short repo name has no github_org or github_user" {
    run "$REPO_ROOT/git-clone" work my-service "$TEST_HOME/clone"
    [ "$status" -ne 0 ]
    [[ "$output" == *"github_org"* ]]
    [[ "$output" == *"github_user"* ]]
}

@test "git-clone does not expand repo argument containing @, /, or :" {
    setup_git_clone_stub
    printf 'github_org = acme-org\n' >> "$XDG_CONFIG_HOME/my-git/profiles/work"

    # Relative path containing '/'
    git init -q --bare "$TEST_HOME/sub/repo.git"
    cd "$TEST_HOME"
    run "$REPO_ROOT/git-clone" work "sub/repo.git" "$TEST_HOME/out-slash"
    [ "$status" -eq 0 ]
    grep -q ' sub/repo\.git ' "$TEST_HOME/git-clone.log"
}

