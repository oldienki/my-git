# my-git: Multi-Profile Git Manager

A lightweight CLI toolset for seamless management of multiple Git identities (e.g., personal, work, freelance) on a single workstation without polluting global Git configurations.

Each profile maintains its own dedicated SSH key pair, commit metadata (`user.name`, `user.email`), and SSH cryptographic signing configuration (`gpg.format ssh`), applied strictly at the repository level.

---

## Key Features

* **Strict Repository Isolation**: Profile attributes are written exclusively to the local `.git/config`. Your global `~/.gitconfig` remains clean and unaffected.
* **Dedicated SSH Keys**: Bypasses SSH-agent key collisions via `core.sshCommand="ssh -i ... -o IdentitiesOnly=yes"`.
* **Zero-Friction SSH Signing**: Built-in support for native Git SSH commit and tag signing.
* **Automatic Permissions Management**: Automatically enforces strict POSIX permissions (`700` for directories, `600` for private keys, `644` for public keys).
* **Local Verification**: Centralized `allowed_signers` management eliminates `No principal matched` errors when running `git log --show-signature`.
* **System Keyring Integration**: `git-protect` migrates plaintext publish tokens into the system keyring; all tools resolve `secret-tool:` references at runtime via the shared `my-git-core.inc.sh` library.


---

## Installation

Clone the repository and run the `install-my-git` installer:

```bash
git clone https://github.com/oldienki/my-git.git
cd my-git
./install-my-git

```

### What the installer does:

1. **Installs executables**: Copies all CLI tools and the shared library `my-git-core.inc.sh` (sourced by the tools at runtime) to `~/.local/bin` (or a specified directory).
2. **Initializes config directories**: Creates `~/.config/my-git/profiles` and `~/.config/my-git/keys` with strict `700` POSIX permissions.
3. **Installs shell completion**: Places `my-git-completion.bash` into `~/.config/my-git/`.
4. **Collision safety**: Checks for existing files or symlinks before writing. If collisions exist, it safely aborts unless forced.

### Installation Options:

* **Install to a custom path:**
```bash
./install-my-git /usr/local/bin

```


* **Force overwrite existing versions/symlinks:**
```bash
./install-my-git -f

```

---

## Shell Autocompletion Setup

Enable instant `<TAB>` completion for profile names, flags, and directories by adding the following snippet to your shell configuration:

### For Bash (`~/.bashrc`)

```bash
source ~/.config/my-git/my-git-completion.bash

```

### For Zsh (`~/.zshrc`)

```zsh
autoload -Uz compinit bashcompinit
compinit && bashcompinit
source ~/.config/my-git/my-git-completion.bash

```

---

## Shell Prompt Integration (Starship)

Every repository bound by `git-clone`, `git-init`, or `git-set-profile` records its
owning profile in the local Git config as `my-git.profile`. The name can be read
with zero latency via `git config --local --get my-git.profile`, which makes it
ideal for a [Starship](https://starship.rs) custom module that shows the active
identity next to the branch name.

### Starship configuration (`~/.config/starship.toml`)

```toml
format = "$directory$git_branch${custom.git_profile}$git_status$character"

[custom.git_profile]
description = "Displays the active my-git profile"
command = "git config --local --get my-git.profile"
when = "git rev-parse --is-inside-work-tree 2>/dev/null && git config --local --get my-git.profile"
shell = ["bash", "--noprofile", "--norc", "-c"]
style = "bold yellow"
symbol = "🔑 "
format = "[$symbol$output]($style) "
```

### How it works

* **`when`** — the module renders only inside a Git working tree **and** only
  when `my-git.profile` is set, so repositories not managed by `my-git` stay clean.
* **`command`** — a plain `git config` lookup; no extra processes, agents, or
  file parsing, so the prompt stays fast.
* **Bound vs. unbound repos** — repositories cloned before adopting `my-git`
  show nothing until you run `git-set-profile <profile>` or `git-refresh`
  inside them to write `my-git.profile`.

If you keep an existing `format` string, simply insert `${custom.git_profile}`
next to `$git_branch` instead of replacing the whole line.

---

## Directory Structure

All profiles, keys, and signer records reside under `${XDG_CONFIG_HOME:-~/.config}/my-git`:

```text
~/.config/my-git/
├── keys/
│   ├── work               # Private Ed25519 key (chmod 600)
│   ├── work.pub           # Public Ed25519 key (chmod 644)
│   ├── personal           # Private Ed25519 key (chmod 600)
│   └── personal.pub       # Public Ed25519 key (chmod 644)
├── profiles/
│   ├── work               # Profile config
│   └── personal           # Profile config
└── allowed_signers        # Public key registry for local signature verification

```

### Profile Configuration Format

Profiles are simple key-value files located in `~/.config/my-git/profiles/<profile_name>`:

```ini
name = Jane Doe
email = jane.doe@company.com
ssh_key = work
signing_key = work.pub

```

* Paths for `ssh_key` and `signing_key` can be relative to `~/.config/my-git/keys/`, `~/.ssh/`, or specified as absolute paths.
* Optional `github_org` and `github_user` allow `git-clone` to expand a bare repository name (without `@`, `/`, or `:`) to `git@github.com:<github_org|github_user>/<repo>` (checking `github_org` first, then `github_user`).
* Optional `author` is used by `git-cargo-init` for `authors` in `Cargo.toml` (falling back to `<name> <<email>>` when unset).
* Optional `github_user` (or `git_user`) is also used by `git-cargo-init` as the fallback owner when constructing the workspace `repository` URL if `remote.origin.url` is not configured.

### Publish Token Fields

Profiles may carry registry credentials used by `git-cargo-publish`, `git-pypi-publish`, `git-uv-publish`, and `git-docker-publish`:

```ini
cargo_token = secret-tool:service=my-git,profile=work,token=cargo_token
pypi_token = pass:my-git/work/pypi
docker_user = jane
docker_token = secret-tool:service=my-git,profile=work,token=docker_token
docker_registry = ghcr.io
```

* **Plaintext** values are used verbatim.
* **`secret-tool:` references** are resolved at publish time from the system keyring via `resolve_token` (see `my-git-core.inc.sh`). `git-protect` writes these references automatically when migrating plaintext tokens.
* **`pass:` references** are treated as already secured and passed through unchanged.

#### Per-Registry Docker Credentials

A single profile can hold credentials for multiple container registries via
`[docker:<registry>]` sections. The flat `docker_user` / `docker_token` /
`docker_registry` keys remain the default credential set:

```ini
docker_user = jane
docker_token = secret-tool:service=my-git,profile=work,token=docker_token
docker_registry = docker.io

[docker:ghcr.io]
user = janedoe
token = secret-tool:service=my-git,profile=work,token=docker_ghcr_io
```

When `git-docker-publish` pushes to a registry (derived from the image prefix,
`-r` flag, or `docker_registry`), it reads `user` and `token` from the matching
`[docker:<registry>]` section first. Missing values — or a missing section —
fall back to the flat `docker_user` / `docker_token` keys. `git-protect`
migrates section `token` values to the keyring under the attribute
`docker_<registry>` (dots replaced by underscores, e.g. `docker_ghcr_io`).

---

## Utilities

### 1. `git-add-profile`

Initializes a new profile scaffold and handles cryptographic setup.

```bash
git-add-profile <profile>

```

#### What it does:

1. Generates an Ed25519 SSH key pair in `~/.config/my-git/keys/<profile>` (if one does not already exist).
2. Appends the public key to `~/.config/my-git/allowed_signers` with `namespaces="git"`.
3. Ensures `gpg.ssh.allowedSignersFile` is configured globally in Git.
4. Generates a template file at `~/.config/my-git/profiles/<profile>` with pre-filled key paths, leaving `name` and `email` for you to define.

---

### 2. `git-clone`

Clones a remote repository using the designated profile's SSH key and automatically configures repository-level identity and signing settings.

```bash
git-clone <profile> <git-url|repo-name> [target_directory] [git_flags...]

```

If `<repo-name>` does not contain `@`, `/`, or `:`, it is treated as a bare repository name and automatically expanded to `git@github.com:<owner>/<repo-name>`, looking up `github_org` in the profile first and falling back to `github_user`.

#### Examples:

```bash
# Clone into default folder
git-clone work git@github.com:company/project.git

# Clone by repository name using profile's github_org / github_user
git-clone work project

# Clone into a custom directory with additional Git arguments
git-clone personal git@github.com:octocat/hello-world.git my-app --depth 1

```

#### What it does:

1. Expands bare repository names (without `@`, `/`, or `:`) to `git@github.com:<github_org|github_user>/<repo-name>`.
2. Resolves and validates SSH key paths and permissions.
3. Clones the remote repository using `-c core.sshCommand="ssh -i <key> -o IdentitiesOnly=yes"`.
4. Navigates into the repository and writes local configurations:
* `core.sshCommand`
* `user.name` & `user.email`
* `gpg.format = ssh`
* `user.signingkey = <path_to_key>`
* `commit.gpgsign = true` & `tag.gpgsign = true`



---

### 3. `git-init`

Initializes a new local Git repository or configures an existing directory according to the selected profile.

```bash
git-init <profile> [path]

```

#### Examples:

```bash
# Initialize inside the current working directory
git-init work

# Initialize in a new directory
git-init personal ./new-service

```

#### What it does:

1. Runs `git init` on the target directory.
2. Applies the specified profile's identity, SSH transport configuration, and commit signing flags directly to `.git/config`.


---

### 4. `git-set-profile`

Applies or switches profile settings directly inside an existing Git repository or submodule.

```bash
git-set-profile <profile>

```

#### Examples:

```bash
# Apply a profile to an existing repository
cd ~/projects/legacy-repo
git-set-profile work

# Switch an active repository to a different identity
git-set-profile personal

# Configure a newly added submodule
cd libs/nested-module
git-set-profile freelance

```

#### What it does:

1. Verifies that the current directory is an active Git working tree (works transparently for regular repositories and submodules pointing to `.git/modules/...`).
2. Reads the profile settings from `~/.config/my-git/profiles/<profile>`.
3. Validates and enforces correct POSIX permissions on keys and directories.
4. Updates local repository configurations:
* Sets `my-git.profile = <profile>` to record which profile owns the repository.
* Sets `core.sshCommand = ssh -i <key> -o IdentitiesOnly=yes` to ensure network actions (`pull`, `fetch`, `push`) use the correct key.
* Updates `user.name` and `user.email`.
* Configures SSH commit/tag signing (`gpg.format = ssh`, `user.signingkey`, `commit.gpgsign = true`).



#### Common Use Cases:

* **Nested Repositories & Submodules**: Safely apply an alternate identity to a sub-project or submodule residing inside a parent project without risking key or author leaks.
* **Migrating Existing Projects**: Adopt profiles across projects cloned prior to using `my-git` without needing to re-clone them.
* **Instant Profile Switching**: Reassign the commit identity and SSH key of an existing workspace in place.


---

### 5. `git-refresh`

Synchronizes the current repository's Git configuration with its linked profile.
Resolves the profile via `my-git.profile` (written by `git-clone`, `git-init`,
and `git-set-profile`) or by matching `user.email` against the profiles directory.

```bash
git-refresh [--force]
```

#### Options:

* `-f`, `--force`: Re-apply all settings even when values already match.
* `-h`, `--help`: Show usage instructions.

#### What it does:

1. Detects the bound profile and binds legacy repositories by writing `my-git.profile`.
2. Updates `user.name`, `user.email`, `core.sshCommand`, and the SSH signing group
   (`gpg.format`, `user.signingkey`, `commit.gpgsign`, `tag.gpgsign`,
   `gpg.ssh.allowedSignersFile`) when the profile changed.
3. Removes `core.sshCommand` and signing keys the profile no longer defines,
   e.g. after a key was rotated out.
4. Reports each action as `[ADDED]`, `[UPDATED]`, `[OK]`, or `[REMOVED]`.

#### Shell prompt integration (Starship)

The bound profile name is readable with zero-latency via `git config`:

```toml
[custom.git_profile]
description = "Displays the active my-git profile"
command = "git config --local --get my-git.profile"
when = "git rev-parse --is-inside-work-tree 2>/dev/null && git config --local --get my-git.profile"
style = "bold yellow"
format = "[$symbol$output]($style) "
```

Add `${custom.git_profile}` to your `format` string next to `$git_branch`.

---

### 6. `git-export-profile`

Bundles specified Git profiles and their associated private/public SSH keys into a password-protected, AES-256-CBC encrypted tar archive.

```bash
git-export-profile [--all | <profile1> [profile2 ...]] [-o <output_file>]

```

#### Options:

* `-a`, `--all`: Export all profiles present in `~/.config/my-git/profiles`.
* `-o`, `--output <file>`: Target archive path (defaults to `./my-git-export-<timestamp>.tar.enc`).
* `-h`, `--help`: Show usage instructions.

#### Examples:

```bash
# Export specific profiles
git-export-profile work personal

# Export all profiles to a custom backup path
git-export-profile --all -o ~/Desktop/my-git-backup.tar.enc

```

#### What it does:

1. Prompts for an encryption passphrase with non-echoed input and confirmation.
2. Isolates profile configurations and discovers all referenced SSH private and public keys.
3. Resolves `secret-tool:` token references back to plaintext in the staged copies, so the archive is portable across machines.
4. Stages the files into a clean temporary directory.
5. Creates a compressed `tar` archive and encrypts it using OpenSSL (`aes-256-cbc`, `-salt`, `-pbkdf2`, `100,000` iterations).
6. Clears sensitive passphrase variables from memory upon completion.

---

### 7. `git-import-profile`

Inspects or restores profiles and SSH keys from an encrypted archive created by `git-export-profile`.

```bash
git-import-profile <archive.tar.enc> [options | <profile1> [profile2 ...]]

```

#### Options:

* `-l`, `--list`: Display a table of all profiles in the archive (including names and emails) without importing anything.
* `-a`, `--all`: Import all profiles and keys stored in the archive.
* `--protect`: After import, migrate plaintext tokens into the system keyring and rewrite profile fields to `secret-tool:` references (same migration as `git-protect`).
* `<profile...>`: Import only the designated profile(s).
* `-h`, `--help`: Show usage instructions.

#### Examples:

```bash
# Preview archive contents (Profile name, Git User Name, Git Email)
git-import-profile backup.tar.enc --list

# Import every profile and key found in the archive
git-import-profile backup.tar.enc --all

# Selectively import specific profiles
git-import-profile backup.tar.enc work freelance

```

#### What it does:

1. Prompts for the archive decryption passphrase and unpacks contents into a secure temporary workspace.
2. In `--list` mode: parses and formats profile metadata into a terminal overview table.
3. In import mode:
* Restores profile configurations into `~/.config/my-git/profiles/`.
* Restores SSH private and public keys to `~/.config/my-git/keys/`, enforcing strict POSIX permissions (`600` for private keys, `644` for public keys, `700` for directories).
* Automatically extracts public signing keys and registers them in `~/.config/my-git/allowed_signers` (skipping duplicates).
* Configures Git's global `gpg.ssh.allowedSignersFile` setting if not already present.

---

### 8. `git-protect`

Audits profiles for plaintext credentials and insecure SSH keys, then hardens them.

```bash
git-protect <profile>
git-protect --all
```

#### What it does:

1. Migrates plaintext `cargo_token`, `pypi_token`, and `docker_token` values into the system keyring via `secret-tool` (requires `libsecret-tools`, e.g. `sudo apt install libsecret-tools`).
2. Rewrites the profile fields to `secret-tool:service=my-git,profile=<p>,token=<k>` references, leaving `pass:` references and already-protected fields untouched.
3. Preserves comments, blank lines, and field order in the profile file.
4. Enforces strict permissions (`600` profiles/private keys, `644` public keys, `700` directories).
5. Warns when a referenced SSH private key has an empty passphrase.

---

### 9. `git-cargo-init`

Scaffolds a Rust Cargo workspace—or adds a new crate to an existing workspace—inside an initialized Git repository bound to a `my-git` profile.

```bash
git-cargo-init [-p <package> | -x <package>] [--bin] [directory]
```

#### Options:

* `-p`, `--package <name>`: Create a crate under `crates/<name>` with Cargo package name `<project>-<name>` (or `<project>` when `<name>` matches `<project>`). If root `Cargo.toml` exists, adds the crate to the workspace. Defaults to `shared` when scaffolding a new workspace.
* `-x`, `--exact-package <name>`: Like `-p`, but sets the Cargo package name to `<name>` directly without adding the `<project>-` prefix.
* `--bin`: Generate a binary crate (`src/main.rs` with a `[[bin]]` target) instead of a library crate (`src/lib.rs`).
* `-h`, `--help`: Show usage instructions.

#### Examples:

```bash
# Initialize a new workspace with default library crate crates/shared
git-cargo-init

# Add a binary crate crates/cli (package: <project>-cli) to an existing workspace
git-cargo-init -p cli --bin

# Add a binary crate crates/mytool (package: mytool, without <project>- prefix)
git-cargo-init -x mytool --bin

# Add a library crate crates/api inside ./app-rs
git-cargo-init ./app-rs -p api
```

#### What it does:

1. Verifies the target directory (default `.`) is inside a Git working tree and resolves the bound `my-git` profile via `my-git.profile` or `user.email`.
2. Extracts `name`, `email`, and optional `author` and `github_user` / `git_user` from the profile; derives the project name and `repository` URL from `remote.origin.url` (or the repository folder name), normalizing to lowercase and stripping any trailing `-rs` suffix.
3. **New workspace mode** (when root `Cargo.toml` does not exist):
   * Generates root `Cargo.toml` with `[workspace]` (`resolver = "2"`), `[workspace.package]` (`edition = "2024"`, `rust-version = "1.85"`, `license = "MIT OR Apache-2.0"`, `authors` from `author` or `"<name> <<email>>"`, and `repository`), and `[workspace.dependencies]`.
   * Scaffolds the initial crate under `crates/<name>/` (default `crates/shared`) with starter code and unit tests, registering library crates in `[workspace.dependencies]`.
   * Creates `.gitignore`, `run-tests.sh`, `Justfile` (including `test`, `fmt`, `fmt-check`, `lint`, `bump-version`, `check`, and a `publish` recipe using `git-cargo-publish`), `LICENSE-MIT`, `LICENSE-APACHE`, and `docs/.gitkeep`.
4. **Add-crate mode** (when root `Cargo.toml` exists; requires `-p <package>` or `-x <package>`):
   * Scaffolds `crates/<name>/` as a library or binary crate and registers it in `[workspace].members` (and `[workspace.dependencies]` for library crates).

---

### 10. `git-cargo-publish`

Publishes a Rust crate with `cargo publish` using the `cargo_token` of the profile matching the repository's `user.email`.

```bash
git-cargo-publish [cargo_publish_options...]
```

Reads `git config user.email`, finds the matching profile, resolves `cargo_token` via `resolve_token`, and exports it as `CARGO_REGISTRY_TOKEN`. Forwards all arguments to `cargo publish`.

---

### 11. `git-pypi-publish`

Uploads a Python package to PyPI with `twine` using the profile's `pypi_token`.

```bash
git-pypi-publish [twine_options...] [dist_files...]
```

Resolves the token into `TWINE_PASSWORD` with `TWINE_USERNAME=__token__`, then runs `twine upload`. Defaults to `./dist/*` when no files are given.

---

### 12. `git-uv-publish`

Publishes a Python package with `uv publish` using the profile's `pypi_token`.

```bash
git-uv-publish [uv_publish_options...]
```

Resolves the token into `UV_PUBLISH_TOKEN` and forwards all arguments.

---

### 13. `git-docker-publish`

Pushes a Docker/OCI image using the profile's `docker_token`, with authentication isolated in an ephemeral `DOCKER_CONFIG` (leaves `~/.docker/config.json` untouched).

```bash
git-docker-publish [options] <image_name[:tag]> [docker_push_options...]
```

#### Options:

* `-r`, `--registry <url>`: Override the target registry (default from profile `docker_registry`, else `docker.io`).
* `-u`, `--user <username>`: Override the registry username.
* `-h`, `--help`: Show usage instructions.

Resolves the target registry, then looks up credentials in the profile's
`[docker:<registry>]` section, falling back to the flat `docker_user` /
`docker_token` keys. The resolved token is piped to
`docker login --password-stdin`, the image is pushed, and the temporary auth
session is cleaned up. See *Per-Registry Docker Credentials* in the profile
format section.

---

## Quickstart

### 1. Installation

Place the scripts in a directory included in your `$PATH` (e.g., `~/.local/bin`):

```bash
install -m 755 git-add-profile git-clone git-init ~/.local/bin/

```

### 2. Create a Profile

```bash
git-add-profile work

```

Edit `~/.config/my-git/profiles/work` to set your credentials:

```ini
name = Jane Doe
email = jane.doe@company.com
ssh_key = work
signing_key = work.pub

```

### 3. Register the Key with GitHub / GitLab

Copy your public key:

```bash
cat ~/.config/my-git/keys/work.pub

```

* **GitHub**: Go to **Settings** $\to$ **SSH and GPG keys** $\to$ **New SSH key**.
* Add as **Authentication Key** (for git clone/push access).
* Add again as **Signing Key** (to display the **Verified** badge on commits).



### 4. Clone or Initialize

```bash
# Clone an existing repository
git-clone work git@github.com:company/repo.git

# Or start a fresh one
git-init work my-app

```

Verify your configuration inside the repository:

```bash
git config --local --list

```

