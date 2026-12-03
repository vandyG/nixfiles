# Troubleshooting

Table of contents

- [copilot skills and instructions](#copilot-skills-and-instructions)
- [rclone mount](#rclone-mount)
- [git signing](#git-signing)
- [firefox customizations](#firefox-customizations)
- [nix-vandy helper](#nix-vandy-helper)
- [wscode helper](#wscode-helper)
- [profile selection](#profile-selection)
- [zscaler certificate file](#zscaler-certificate-file)
- [wsl shell startup](#wsl-shell-startup)
- [asusd service](#asusd-service)
- [zenscreen dp alt mode](#zenscreen-dp-alt-mode)
- [flake usage](#flake-usage)
- [nixos profile](#nixos-profile)
- [vandy lan ssh](#vandy-lan-ssh)
- [full efi partition](#full-efi-partition)
- [windows terminal template](#windows-terminal-template)

## copilot skills and instructions

### Skills not appearing after `home-manager switch`

The `programs.github-copilot-cli.skills` option writes skill entries to `~/.copilot/skills/` (or `$COPILOT_HOME/skills/`). If skills are missing:

1. Confirm `~/.copilot/skills/` is not a stale symlink left over from the old `mkOutOfStoreSymlink` approach. If it is, the activation will fail with `mkdir: cannot create directory '~/.copilot/skills': File exists`. Remove the symlink and re-run:
   ```bash
   rm ~/.copilot/skills
   home-manager switch --flake .#<profile>
   ```
2. Run `home-manager switch` again — HM manages the directory exclusively and will recreate it.

### Local skill changes not picked up

Local skills (`powerbi-modeling`, `powerbi-sql`) are copied into the Nix store at activation time. Edits to files under `modules/copilot/skills/` require a `home-manager switch` to take effect — unlike the old symlink approach, live edits are not reflected immediately.

### External skill is outdated

External skills are pinned in `flake.lock`. To pull upstream changes run:

```bash
nix flake update obsidian-skills
home-manager switch --flake .#<profile>
```

### Instruction files not appearing under Copilot config

`modules/copilot/sources.nix` now drives instruction deployment. Every entry under `copilotSources.instructions` is linked to:

`<programs.github-copilot-cli.configDir>/instructions/<name>.instructions.md`

If files are missing:

1. Confirm the source path exists and uses the `.instructions.md` filename pattern.
2. Re-run Home Manager so the links are regenerated:
	```bash
	home-manager switch --flake .#<profile>
	```
3. Check where Copilot is reading config from (default is `~/.config/copilot` unless `programs.github-copilot-cli.configDir` is overridden).

### Home Manager assertion fails for Copilot `configDir`

This repository links instructions through `home.file`, which requires targets under `$HOME`.

Symptom:

- `home-manager switch` fails with an assertion mentioning `programs.github-copilot-cli.configDir must be inside $HOME`.

Fix:

- Set `programs.github-copilot-cli.configDir` to a path under your home directory (for example, `~/.config/copilot`), then apply again.

---

## rclone mount

Short guide to diagnose and fix a failing rclone mount service (user unit: `rclone-Resume.service`).

### 1. Check if the service is running

```bash
systemctl --user status rclone-Resume.service
```

- If it says **active (running)** → the mount should be present.
- If it says **failed** → there’s probably an error (wrong path, missing `user_allow_other`, bad remote name, etc.).

---

### 2. Inspect the logs

```bash
journalctl --user -u rclone-Resume.service -f
```

This will show why the mount failed (bad remote name, FUSE error, permission issues, etc.).

### Common errors

- Rclone remote not configured.
- fusermount3 error: "option allow_other only allowed if 'user_allow_other' is set in /etc/fuse.conf".
- Local mount path `%h/data/Resume` does not exist yet.

---

### Solutions

#### Enable `allow_other` globally

1. Edit the FUSE config as root:

```bash
sudo nano /etc/fuse.conf
```

2. Uncomment or add the following line:

```text
user_allow_other
```

3. Save and exit. Then reboot or restart WSL (if applicable):

```bash
#windows: wsl --shutdown (from Windows side)
# otherwise, reboot the system
```

#### Create the local mount directory

The service mounts into `%h/data/Resume`. If that directory does not exist, create it first:

```bash
mkdir -p ~/data/Resume
```

#### Verify the configured remote name

The service expects the remote path `vandy23:Resume/`. Confirm it exists:

```bash
rclone listremotes
rclone lsd vandy23:
```

## git signing

The Git module always sets `gpg.format = ssh`, `commit.gpgsign = true`, and `user.signingKey = ~/.ssh/id_ed25519.pub` — signing is unconditional, not gated on a filesystem check.

**Do not** reintroduce a `builtins.pathExists`/`builtins.getEnv "HOME"` guard here. `home-manager switch --flake .#<profile>` evaluates purely, so `builtins.getEnv` returns `""` and `builtins.pathExists` returns `false` for any real host path even when the file exists (verify with `nix eval --expr 'builtins.pathExists /etc/passwd'` vs. the same with `--impure`). A guard like that silently disables signing on every flake-based rebuild while looking correct in isolation. Use `config.home.homeDirectory` for the path instead of `builtins.getEnv`.

### Symptoms

- Commits are not signed even though Home Manager has been applied.
- `git config --list` shows no `gpg.*`, `commit.gpgsign`, or `user.signingkey` entries.
- Git errors that the SSH signing key cannot be found.

### Fix

Create the expected SSH key pair if it doesn't exist yet:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519
```

Then re-apply Home Manager so Git picks up the signing settings. To also verify signatures locally with `git log --show-signature`, set `gpg.ssh.allowedSignersFile` to a file containing `<email> <contents of id_ed25519.pub>` (not required for GitHub's own signature verification, which uses the key you upload there).

## git push asks for username/password

GitHub HTTPS remotes are rewritten to SSH by default in [modules/git.nix](modules/git.nix), and `gh` is configured to clone over SSH as well.

### Symptoms

- `git push` asks for a GitHub username and password.
- `gh repo clone` still uses `https://github.com/...`.

### Fix

Confirm the remote is a GitHub URL and re-open the shell so the rewritten Git config is active:

```bash
git remote -v
```

If the remote is already set to an HTTPS GitHub URL, Git should rewrite it automatically. If you prefer to make the change explicit for one repo, run:

```bash
git remote set-url origin git@github.com:OWNER/REPO.git
```

If you use more than one GitHub account, remember that SSH authentication keys are per account. In that case, keep the rewrite but add separate SSH auth keys and SSH host aliases for each account.

### Per-project identity and signing (direnv)

Use the `git_identity` direnv helper (defined in `modules/shells.nix`) inside a project's `.envrc` to override the committer identity and SSH-sign commits/tags for that project only:

```bash
git_identity "Vandy Goel" "vandy.goel@work.com" "$HOME/.ssh/work_ed25519.pub"
```

This exports `GIT_CONFIG_*` env vars (Git >= 2.31) that take precedence over the global config from `git.nix`. The third argument is optional and defaults to `~/.ssh/id_ed25519.pub`.

#### Symptoms

- Per-project name/email is not applied: run `direnv allow` and confirm `git config user.email` reports the expected value from inside the project directory.
- Commits are signed with the wrong key: pass an explicit signing-key path as the third argument; without it the helper falls back to the global `~/.ssh/id_ed25519.pub`.
- Commits sign locally but show "Unverified" on the git host: the public signing key must be registered as a **signing key** on the account whose verified email matches the committer email. `gh` auth stays on the personal account and does not affect this — registration is per git host.
- GUI Git tools ignore the identity: the helper only applies inside the direnv-loaded shell. Launch the tool from a terminal where direnv is active, or set a repo-local `git config` instead.

## firefox customizations

The full setup guide is in [docs/firefox.md](docs/firefox.md). This section covers the common failure modes.

### Symptoms

- The bundled Catppuccin Firefox theme does not appear after import.
- The bundled Catppuccin website styling does not apply on supported sites.
- Firefox shows the wrong profile, so the imported theme or userstyle seems to be missing.

### Fixes

Install the Firefox Color extension and import the Catppuccin theme from [modules/templates/firefox/catppuccin-theme/](modules/templates/firefox/catppuccin-theme/). The packaging and import flow are described in the Catppuccin Firefox guide.

Install the Stylus extension and import the Catppuccin userstyle from [modules/templates/firefox/import.json](modules/templates/firefox/import.json). The import flow is described in the Stylus usage guide.

If the customizations are not visible, confirm that you imported them into the Firefox profile you actually use and that the relevant extensions are enabled for that profile.

## nix-vandy helper

The `nix-vandy` helper provides `initshell`, `initff`, and `syncbranches` subcommands.

### Common errors

- `nix-vandy initshell` fails because `.envrc` or `shell.nix` already exists.
- `nix-vandy initshell` fails because the generated `<dirname>.code-workspace` file already exists.
- `nix-vandy initff` fails because the Firefox profile directory does not exist.
- `nix-vandy initff` fails because `user.js` already exists in the target profile.
- `nix-vandy syncbranches` fails because the repo has staged or unstaged changes.
- `nix-vandy syncbranches` fails because `HEAD` is detached.
- `nix-vandy syncbranches` stops on a rebase conflict in one of the local branches.
- `nix-vandy syncbranches` skips push for a branch that does not track `origin/*`.
- Fish does not offer completions for `nix-vandy` after the config was updated.

### Fixes

Overwrite shell templates intentionally:

```bash
nix-vandy initshell --force
```

The same `--force` flag also replaces the generated VS Code workspace file when it already exists.

Check Firefox profile directories before copying the template:

```bash
ls ~/.mozilla/firefox
nix-vandy initff ~/.mozilla/firefox/<profile>
```

Before running the branch sync workflow, ensure the checkout is clean:

```bash
git status --short --branch
nix-vandy syncbranches
```

If the workflow stops during a rebase conflict, resolve the conflict in the current branch and continue or abort manually:

```bash
git status
git rebase --continue
# or
git rebase --abort
```

If Fish is not showing completions for `nix-vandy`, re-apply Home Manager and start a new shell session so Fish reloads the generated completion definitions.

The custom Fish helper functions for `nix-vandy` intentionally avoid the `__fish_*` prefix so they do not collide with Fish's internal helper namespace.

## wscode helper

`wscode <drive-letter> [path]` opens a directory in VS Code via `powershell.exe`. It converts the Unix path to a Windows path by replacing `/` with `\` and prepending the drive letter.

### Common errors

- `wscode` hangs or errors because `powershell.exe` is not on `$PATH`. This command is only meaningful inside WSL — it will fail on native Linux.
- The path opened in VS Code is wrong because the drive letter mapping does not match the WSL distro root mounted in Windows.
- `wscode Z` opens the current directory but the Windows path is incorrect because the current working directory contains a UNC prefix (e.g. `/mnt/c/...`). Use the appropriate drive letter that matches the actual Windows mount.

### Fixes

Verify `powershell.exe` is reachable:

```bash
which powershell.exe
```

Check the Windows drive letter mapped to your WSL distro root in Windows Explorer or via:

```powershell
# In PowerShell or CMD:
net use
```

Call `wscode` with an explicit path to bypass any ambiguity:

```bash
wscode Z /home/vgoel/work/InsightAI
```

## profile selection

The repo now selects platform-specific configuration through a profile instead of permanent Git branches.

### Common errors

- Home Manager evaluation fails because neither `NIX_VANDY_PROFILE` nor `profiles/local.nix` is set.
- Home Manager evaluation fails because the selected profile is not one of `nixos`, `ubuntu`, `wsl`, or `wsl_work`.

### Fixes

Set the profile for one invocation:

```bash
NIX_VANDY_PROFILE=wsl_work home-manager switch -f ~/nixfiles/home.nix
```

Or create an untracked `profiles/local.nix` file in the repo so each machine keeps its own default profile:

```nix
"wsl_work"
```

## zscaler certificate file

The `wsl_work` profile expects a Zscaler root CA certificate at `/mnt/c/Users/vgoel/Downloads/cert.cer` and uses it for both `NODE_EXTRA_CA_CERTS` and `NIX_SSL_CERT_FILE`.

### Symptoms

- `nix`, `home-manager`, or `node` fail with TLS / certificate validation errors behind the corporate proxy.
- The profile applies, but HTTPS downloads still report an unknown issuer or certificate chain failure.

### Fix

Export the Zscaler root CA certificate from Windows and save it at the exact path the profile expects:

1. Open `certmgr.msc` on Windows.
2. Go to `Trusted Root Certification Authorities` > `Certificates`.
3. Find the Zscaler root CA that is installed for your machine.
4. Export it as a `Base-64 encoded X.509 (.CER)` file.
5. Save the export to `C:\Users\vgoel\Downloads\cert.cer`.

If you keep the certificate somewhere else, update both [profiles/wsl_work.nix](profiles/wsl_work.nix) session variables to point at the new path. The file must be PEM/Base-64 encoded so Node and Nix can read it.

## home-manager user mismatch

### Symptoms

- Home Manager activation fails with `USER is "<current-user>", expected "<configured-user>"`.
- The selected profile is correct, but the config is being applied from the wrong Linux account.

### Fix

Use the profile that matches the account you are logged into. In this repo, `wsl_work` is wired to the `vgoel` account and the other profiles are wired to `vandy`.

If you are on the `vgoel` account, apply the WSL work profile:

```bash
home-manager switch --flake .#vandy-wsl_work
```

If you want the profile to work for a different account, update `home.username` and `home.homeDirectory` in [home.nix](home.nix) to match that account.

The pre-migration branch state is recoverable from these local backup tags:

- `backup/pre-profile-migration-master`
- `backup/pre-profile-migration-ubuntu`
- `backup/pre-profile-migration-wsl`
- `backup/pre-profile-migration-wsl_work`

## wsl shell startup

In `profiles/base-wsl.nix`, the `programs.bash` block may be commented out. That leaves bash as the default shell in WSL, so fish will only start if the terminal app profile is configured to launch it directly.

### Symptoms

- WSL starts in bash instead of fish.
- VS Code integrated terminal or Windows Terminal open bash because their profile/default shell still points at bash.
- Bash sessions no longer source `~/.nix-profile/etc/profile.d/nix.sh` from that Home Manager hook.

### Fixes

Set the terminal app to launch fish directly if you want fish on startup. VS Code integrated terminal and Windows Terminal need their default profile or shell command updated separately.

If you want the old behavior back inside WSL itself, uncomment the `programs.bash` stanza in `profiles/base-wsl.nix` and re-apply Home Manager so bash can hand off to fish again.

If you prefer keeping it disabled, leave bash as the WSL default and rely on the terminal app profile to start fish.

## windows terminal template

Windows Terminal appearance settings are split between the machine-specific [modules/templates/windows-terminal/settings.json](modules/templates/windows-terminal/settings.json) file and the shared [modules/templates/windows-terminal/appearance.json](modules/templates/windows-terminal/appearance.json) fragment.

### Symptoms

- Catppuccin schemes or themes are missing after copying the template.
- Windows Terminal reports that it cannot load the imported appearance fragment.
- The profile list looks wrong on a new machine, but the shared colors still match.

### Fix

Keep both files together so the relative `import` path in [modules/templates/windows-terminal/settings.json](modules/templates/windows-terminal/settings.json) still resolves to [modules/templates/windows-terminal/appearance.json](modules/templates/windows-terminal/appearance.json).

If the profiles differ on a machine, edit only the profile list and GUIDs in [modules/templates/windows-terminal/settings.json](modules/templates/windows-terminal/settings.json); the shared fragment is meant to stay unchanged.

If you are on an older Windows Terminal build, make sure it supports preview themes before assuming the fragment import failed.

## asusd service

### Symptoms

- `asusd.service` fails with `status=226/NAMESPACE`.
- `systemctl status asusd` shows `Failed to set up mount namespacing: /etc/asusd: No such file or directory`.
- `asusctl` reports that `asusd.service` is not running.

### Fix

Create the `/etc/asusd` directory before the daemon starts. On this repo, the NixOS hardware module does that with a tmpfiles rule in [system/vandy/hardware/asus.nix](system/vandy/hardware/asus.nix).

If you are adapting the config elsewhere, add a rule like this:

```nix
systemd.tmpfiles.rules = [
	"d /etc/asusd 0755 root root -"
];
```

After applying the change, restart the service or reboot:

```bash
sudo systemctl restart asusd
```

The `ExecStartPre` `sleep` line in the unit is not the real problem here. It is just where systemd reports the sandbox failure after `/etc/asusd` is missing.

## zenscreen dp alt mode

### Symptoms

- The ASUS ZenScreen MB16ACV shows `Your device does not support DP Alt Mode, please install the latest driver and try again.`
- `lsusb` / kernel log shows `MB16ACV` (vendor `17e9`, DisplayLink) plus a Realtek `BillBoard Device` on a USB 2.0 hub.
- No new connector turns `connected` under `/sys/class/drm/*/status`.
- `/sys/class/typec/port*-partner/supports_usb_power_delivery` is `no` and the port has no DisplayPort (`ff01`) alt mode.

### Cause

DP Alt Mode was never negotiated (the Billboard device is what USB-C exposes when alt mode fails), so the monitor falls back to its DisplayLink USB graphics chip, which needs a host driver. This is not caused by `asus.nix`, Cardwire (`cardwire get` reports `Hybrid`, nothing blocked) or NVIDIA runtime power management; forcing the dGPU on and trying both USB-C ports does not help.

An occasional `ucsi_acpi USBC000:00: error -ETIMEDOUT: PPM init failed` at boot only hides `/sys/class/typec` for that boot; it is not the root cause.

Confirmed again on 2026-12-03 (kernel 7.3.5, BIOS GA403UV.311) on the USB4 port (`usb7`/`usb8`, xHCI `67:00.4`): the partner shows `supports_usb_power_delivery: no` and the port's `power_operation_mode` is `default`, so no PD contract (and therefore no DP alt mode) is ever made. The monitor's USB side runs at USB 2.0 only, with the DisplayLink device and the Billboard device. With no DP sink, the amdgpu `DP-*` connectors stay `disconnected` and GNOME has nothing to show. The ZenScreen message ("please install the latest driver") refers to the DisplayLink driver.

### Fix

[system/vandy/hardware/nvidia.nix](system/vandy/hardware/nvidia.nix) enables the `displaylink` video driver (DisplayLink Manager + `evdi` kernel module) and starts `dlm.service` at boot (needed on GNOME Wayland). The driver is unfree and must be added to the Nix store manually after accepting the EULA. Download "DisplayLink USB Graphics Software for Ubuntu 6.3" from https://www.synaptics.com/products/displaylink-graphics/downloads/ubuntu, then:

```bash
mv ~/Downloads/"DisplayLink USB Graphics Software for Ubuntu6.3-EXE.zip" ~/Downloads/displaylink-630.zip
nix-prefetch-url file://$HOME/Downloads/displaylink-630.zip
sudo nixos-rebuild switch --flake .#vandy
```

Reboot (so `evdi` loads), then replug the monitor and check:

```bash
systemctl status dlm.service
lsmod | grep evdi
grep -H . /sys/class/drm/card*-DVI-I-*/status
```

If `card*-DVI-I-1` is `connected` but the screen stays blank and `journalctl --user -b | grep gnome-shell` shows `Page flip failed: drmModeAtomicCommit: Invalid argument`, you have hit the Mutter 51.0/51.1 + evdi bug: mutter picks a 10-bit (AR30) buffer that evdi accepts but its planes reject, so every frame fails ([evdi#597](https://github.com/DisplayLink/evdi/issues/597), [evdi#610](https://github.com/DisplayLink/evdi/issues/610)). `MUTTER_DEBUG_FORCE_KMS_MODE=simple` does not fix it; the error only changes to `no mode set available`. `nvidia.nix` sets `MUTTER_DEBUG_USE_FBOS=0`, the workaround reported for stock evdi 1.15.1 + mutter 51.1. Log out and back in (or reboot) after the rebuild so gnome-shell picks it up; check with `tr '\0' '\n' < /proc/$(pgrep -x gnome-shell)/environ | grep MUTTER`. Mutter 51.2 fixes the bug; once nixpkgs has it (`nix eval --raw nixpkgs#mutter.version`), remove the variable.

If nixpkgs bumps the DisplayLink version, the rebuild fails with a `requireFile` message naming the new zip; repeat the download with that name.

To use real DP Alt Mode instead, test the monitor on Windows or another machine with the bundled USB-C cable; if it works there, try a BIOS update and a different full-featured USB-C (DP-capable) cable on Linux.

## mcp-nixos server not found in VS Code WSL

When VS Code is opened via Remote WSL, the MCP server process does not inherit the terminal's `nix-shell` PATH. Even if you launched VS Code from a shell where `mcp-nixos` is available, the server will fail with `spawn mcp-nixos ENOENT`.

A second cause is that the `mcp.json` on the **Windows side** (`C:/Users/<user>/AppData/Roaming/Code/User/mcp.json`) is picked up by the Windows VS Code process, not the WSL VS Code server, so commands that only exist in WSL/Nix are never found.

### Fix

Create a WSL-side MCP config at `~/.vscode-server/data/User/mcp.json` that uses `nix-shell --run` to launch `mcp-nixos` inside the correct Nix environment:

```json
{
	"servers": {
		"nixos": {
			"command": "/nix/var/nix/profiles/default/bin/nix-shell",
			"args": [
				"/home/vandy/nixfiles/shell.nix",
				"--run",
				"mcp-nixos"
			]
		}
	}
}
```

- The full path to `nix-shell` (`/nix/var/nix/profiles/default/bin/nix-shell`) is used because the VS Code server environment may not include the Nix profile in `PATH`.
- Using `nix-shell --run` ensures `mcp-nixos` runs with all `buildInputs` from `shell.nix` on its `PATH`.
- The Windows-side `mcp.json` can remain as-is; the WSL-side file takes precedence for WSL workspace windows.

---

## flake usage

The repo includes a `flake.nix` that exposes `homeConfigurations` and `nixosConfigurations`.

### Bootstrapping flakes on a new machine

Flakes must be enabled before `home-manager switch --flake` works. On Ubuntu/WSL, add the following to `~/.config/nix/nix.conf` (create the file if it does not exist):

```
experimental-features = nix-command flakes
```

On NixOS, the `system/example-nixos/configuration.nix` template already includes:

```nix
nix.settings.experimental-features = [ "nix-command" "flakes" ];
```

Apply that via `sudo nixos-rebuild switch --flake .#<hostname>` once, then subsequent Home Manager runs can use the flake too.

### First-time flake lock generation

After cloning the repo on a new machine, run the following once to generate `flake.lock`:

```bash
nix flake update
```

Commit the resulting `flake.lock` so all machines stay on the same pinned nixpkgs.

### `home-manager switch --flake` picks the wrong nixpkgs version

If Home Manager evaluates against a different nixpkgs than expected, check that `flake.lock` is committed and up to date. The `inputs.nixpkgs.follows = "nixpkgs"` line in `flake.nix` ensures Home Manager uses the same nixpkgs pin as the system config.

### Adding a new NixOS machine

1. Copy `system/example-nixos/` to `system/<hostname>/`.
2. Generate the hardware config on the target machine:

	```bash
	sudo nixos-generate-config --show-hardware-config > system/<hostname>/hardware-configuration.nix
	```

3. Edit `system/<hostname>/configuration.nix` — set `networking.hostName` and `time.timeZone` at minimum.
4. Register the host in `flake.nix` under `nixosConfigurations`:

	```nix
	"<hostname>" = nixpkgs.lib.nixosSystem {
	  inherit system;
	  modules = [ ./system/<hostname>/configuration.nix ];
	};
	```

5. Apply: `sudo nixos-rebuild switch --flake .#<hostname>`

### Non-flake workflow still works

If you need to apply without flakes (e.g., before bootstrapping flake support), the legacy command still works:

```bash
NIX_VANDY_PROFILE=wsl home-manager switch -f ~/nixfiles/home.nix
```

The `profile ? null` argument in `home.nix` falls back to `NIX_VANDY_PROFILE` / `profiles/local.nix` when the flake does not pass it.

---

## nixos profile

The `nixos` profile (`profiles/nixos.nix`) allows using this repo on a NixOS machine with standalone Home Manager.

### How it differs from ubuntu/wsl

- `targets.genericLinux.enable` is intentionally **not set** on the `nixos` profile. NixOS manages `XDG_DATA_DIRS`, fontconfig, and locale natively via the system environment. Setting it to `true` on NixOS would conflict with the system's own setup.
- System-level configuration for vandy (kernel, services, networking, hardware, users) is managed by `system/vandy/configuration.nix` via the `.#vandy` system flake; Home Manager manages the user layer separately.

### Applying on NixOS

1. Clone the repo and create `profiles/local.nix` returning `"nixos"`:

	```nix
	"nixos"
	```

2. Install standalone Home Manager if not already installed:

	```bash
	nix-channel --add https://github.com/nix-community/home-manager/archive/release-25.05.tar.gz home-manager
	nix-channel --update
	nix-shell '<home-manager>' -A install
	```

3. Apply with:

	```bash
	home-manager switch -f ~/nixfiles/home.nix
	```

### Fish not registered as a login shell on NixOS

On NixOS, `home-manager switch` installs fish into the Nix store but does **not** add it to `/etc/shells` — that is controlled by the NixOS system configuration. Without it being in `/etc/shells`, `chsh` and login shells will refuse to use it.

#### Fix

Add the following to `/etc/nixos/configuration.nix` (or your system flake's NixOS module):

```nix
programs.fish.enable = true;
```

This registers fish in `/etc/shells` and generates the Fish system-level completions. After that, run `sudo nixos-rebuild switch` and then set fish as your login shell:

```bash
chsh -s /run/current-system/sw/bin/fish
```

### `targets.genericLinux.enable` set to true on NixOS (accidental)

If you accidentally apply a profile that has `targets.genericLinux.enable = true` on NixOS, you may see duplicate or incorrect entries in `XDG_DATA_DIRS` and broken fontconfig lookups because the option tries to inject paths that NixOS already manages.

#### Fix

Ensure `profiles/local.nix` returns `"nixos"` (not `"ubuntu"`) and re-apply Home Manager.

## vandy lan ssh

On Windows, check reachability with `Test-NetConnection 192.168.1.165 -Port 22`. On NixOS, check `sudo systemctl status sshd` and confirm that `ip -br -4 addr` still shows `192.168.1.165` on `wlp3s0`. The SSH listener is bound to that address and the firewall rule is scoped to that interface, so an address or interface change requires updating `system/vandy/configuration.nix` locally and rebuilding. Reserve the address in your router's DHCP settings to avoid unexpected changes.

If the port test fails while SSH is running and both devices can otherwise reach the same LAN, check for Wi-Fi client isolation or a Zscaler/managed-Windows policy blocking local-subnet connections. Request an approved local-LAN exception from IT if needed; do not forward port 22 on the router. Password login is disabled, so connect using the Windows private key at `%USERPROFILE%\.ssh\id_ed25519_nixos`.

## full efi partition

### Symptoms

- `nixos-rebuild switch` fails while running `systemd-boot` with `No space left on device`.
- The traceback mentions copying an initrd into `/boot/EFI/nixos`.

### Cause

systemd-boot stores copied kernels and initrds on the EFI system partition. On a triple-boot machine with a small shared ESP, a few generations can fill the partition before the bootloader gets a chance to prune old files.

### Fixes

Keep `boot.loader.limine.maxGenerations` (the host boots with limine, so `systemd-boot.configurationLimit` has no effect) low on this host so future rebuilds only retain a small number of generations.

If the ESP is already full, free space once by deleting obsolete NixOS boot files from the ESP, then re-run `sudo nixos-rebuild switch --flake .#vandy`. After that, the generation limit keeps the partition from filling up again.

### rclone systemd user service on NixOS

The rclone service in `modules/rclone.nix` is a `systemd.user` service and works on NixOS. However, NixOS does not enable user lingering by default, which means the service will only run while you are logged in.

#### Fix (optional, for headless / always-on mounts)

Add the following to `/etc/nixos/configuration.nix`:

```nix
users.users.vandy.linger = true;
```

Then run `sudo nixos-rebuild switch` and restart the user service:

```bash
systemctl --user restart rclone-Resume.service
```
