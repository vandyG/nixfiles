{ ... }:

{
  # Fix XDG_DATA_DIRS, fontconfig, and locale on non-NixOS Linux (WSL Ubuntu).
  targets.genericLinux.enable = true;

  # WSL-only fish helpers: they shell out to powershell.exe, so they are
  # only defined on WSL profiles.
  programs.fish = {
    functions = {
      wscode.argumentNames = [ "drive" "path" ];
      wscode.description = "Open a directory in VSCode via Windows PowerShell using a Windows drive mapping.";
      wscode.body = ''
        if test (count $argv) -eq 0 -o "$argv[1]" = "-h" -o "$argv[1]" = "--help"
          echo "Usage: wscode <drive-letter> [path]"
          echo ""
          echo "Opens a directory in VSCode via Windows PowerShell using a Windows drive mapping."
          echo ""
          echo "Arguments:"
          echo "  drive-letter  Windows drive letter (e.g. Z)"
          echo "  path          Directory path to open (default: current directory)"
          echo ""
          echo "Example:"
          echo "  wscode Z /home/vgoel/work/InsightAI"
          return 0
        end

        set -l drive (string upper $argv[1])
        set -l dir_path $PWD
        if test (count $argv) -ge 2
          set dir_path $argv[2]
        end

        # Resolve to absolute path so relative paths (e.g. ".") expand correctly
        set dir_path (realpath $dir_path)

        # Convert Unix path separators to Windows backslashes
        set -l win_path (string replace -a "/" "\\" $dir_path)
        set -l full_path "$drive:$win_path"

        powershell.exe -Command "code '$full_path'"
      '';
    };

    completions = {
      wscode = ''
        complete -c wscode -f
        complete -c wscode -s h -l help -d 'Show help'
        complete -c wscode -n 'test (count (commandline -opc)) -eq 1' -a 'C D E F G H I J K L M N O P Q R S T U V W X Y Z' -d 'Windows drive letter'
        complete -c wscode -n 'test (count (commandline -opc)) -eq 2' -F -d 'Directory path to open in VSCode'
      '';
    };

    interactiveShellInit = ''
      # PowerToys workspace launchers: prefix with `ptw-` for PowerToys Workspace
      # Standardized nomenclature: ptw-<short-name>
      # Example: `ptw-jobs` launches the Job Applications PowerToys workspace
      abbr -a ptw-jobs 'powershell.exe -Command "Invoke-Item \"C:\\Users\\vandy\\OneDrive\\Desktop\\Job Applications.lnk\""'
      abbr -a ptw-work 'powershell.exe -Command "Invoke-Item \"C:\\Users\\vandy\\OneDrive\\Desktop\\Work.lnk\""'
    '';
  };

  # programs.bash = {
  #   enable = true;
  #   initExtra = ''
  #     # If not running interactively, don't do anything
  #     if [[ $- != *i* ]]; then
  #         return
  #     fi
  #
  #     if [ -e ~/.nix-profile/etc/profile.d/nix.sh ]; then
  #       . ~/.nix-profile/etc/profile.d/nix.sh
  #     fi
  #
  #     # If we are not already in fish, start it
  #     # The check for FISH_VERSION prevents a loop if fish ever starts a bash shell
  #     if command -v fish >/dev/null 2>&1; then
  #       exec fish -i
  #     fi
  #
  #   '';
  # };
}
