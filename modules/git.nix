{ config, pkgs, lib, ... }:

let
  # NOTE: builtins.pathExists/getEnv are impure and always resolve to false
  # under flake (pure) evaluation, so the signing key path must not be
  # conditioned on a filesystem check at build time.
  sshKey = "${config.home.homeDirectory}/.ssh/id_ed25519.pub";

  # Public keys that have signed commits in the past and are still trusted,
  # so `git log --show-signature` keeps verifying older history after a key
  # rotation. The key at `sshKey` is added at activation time (see below).
  pinnedSigners = [
    # Previous key (replaced 2026-12-03); signed commits up to a8953ab.
    "vandy.goel23@gmail.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINWcmCa2L5W3hLry+wjPqpjTa+EbeSBb52L0zyTv3lpr"
  ];

  allowedSignersFile = "${config.xdg.configHome}/git/allowed_signers";

  # GitHub's published SSH host keys (https://api.github.com/meta), so a fresh
  # ~/.ssh never fails with "Host key verification failed" on push/pull.
  githubKnownHosts = pkgs.writeText "github_known_hosts" ''
    github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl
    github.com ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBEmKSENjQEezOmxkZMy7opKgwFB9nkt5YRrYMjNuG5N87uRgg6CLrbo5wAdT/y6v0mKV0U2w0WZ2YB/++Tpockg=
    github.com ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQCj7ndNxQowgcQnjshcLrqPEiiphnt+VTTvDP6mHBL9j1aNUkY4Ue1gvwnGLVlOhGeYrnZaMgRK6+PKCUXaDbC7qtbW8gIkhL7aGCsOr/C56SJMy/BCZfxd1nWzAOxSDPgVsmerOBYfNqltV9/hWCqBywINIR+5dIg6JTJ72pcEpEjcYgXkE2YEFXV1JHnsKgbLWNlhScqb2UmyRkQyytRLtL+38TGxkxCflmO+5Z8CSSNY7GidjMIZ7Q4zMjA2n1nGrlTDkzwDCsw+wqFPGQA179cnfGWOWRVruj16z6XyvxvjJwbz0wQZ75XK5tKSb7FNyeIEs4TT4jk+S4dhPeAUC5y+bDYirYgM4GC7uEnztnZyaVWQ7B381AK4Qdrwt51ZqExKbQpTUNn+EjqoTwvqNj4kqx5QUCI0ThS/YkOxJCXmPUWZbhjpCg56i+2aB6CmK2JGhn57K5mj0MNdBXA4/WnwH6XoPWJzK5Nyu2zB3nAZp+S5hpQs+p1vN1/wsjk=
  '';
in

{
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "vandyG";
        email = "vandy.goel23@gmail.com";
        signingKey = sshKey;
      };

      url = {
        "git@github.com:" = {
          insteadOf = "https://github.com/";
        };
      };

      core = {
        editor = "code --wait";
        pager = "delta";
        # Trust GitHub's pinned host keys in addition to ~/.ssh/known_hosts.
        sshCommand = "ssh -o 'UserKnownHostsFile=~/.ssh/known_hosts ${githubKnownHosts}'";
      };

      # TODO: only enable commit.gpgsign when the signing key exists (commits
      # fail on machines without ~/.ssh/id_ed25519.pub).
      gpg = {
        format = "ssh";
        ssh.allowedSignersFile = allowedSignersFile;
      };

      commit = {
        gpgsign = true;
      };
    };
  };

  # Written at activation (not via home.file) because the local signing key
  # cannot be read during pure flake evaluation. Uses the profile's git email,
  # so work profiles that override user.email trust their own key too.
  home.activation.gitAllowedSigners = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ -n "''${DRY_RUN:-}" ]; then
      verboseEcho "Would write ${allowedSignersFile}"
    else
    mkdir -p "$(dirname ${lib.escapeShellArg allowedSignersFile})"
    {
      ${lib.concatMapStringsSep "\n      " (s: "printf '%s\\n' ${lib.escapeShellArg s}") pinnedSigners}
      if [ -r ${lib.escapeShellArg sshKey} ]; then
        printf '%s %s\n' ${lib.escapeShellArg config.programs.git.settings.user.email} \
          "$(${pkgs.gawk}/bin/awk '{print $1, $2}' ${lib.escapeShellArg sshKey})"
      fi
    } > ${lib.escapeShellArg allowedSignersFile}.tmp
    mv ${lib.escapeShellArg allowedSignersFile}.tmp ${lib.escapeShellArg allowedSignersFile}
    fi
  '';

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
  };
}
