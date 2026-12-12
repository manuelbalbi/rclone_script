# rclone_script
## Simple fish script to automate bisync on cloud services from Terminal

_rclone_script_ is a simple script written in *fish* with the help of `Gemini` and `OpenCode/Qwen` that uses `rclone` remotes previously configured via `rclone config`; for now it is launched manually.<br>
Initial versions of _rclone_script_ were written in *bash*.
The goal is to make it a useful generic script _in the future_.

## Usage
_rclone_script_ parses some arguments:<br>
-h, --help        Show help message<br>
-d, --debug       Set DEBUG verbosity in rclone<br>
-i, --info        Set INFO verbosity in rclone<br>
-p, --progress    Show progress instead of DEBUG or INFO verbosity<br>
-r, --resync      Set resync on bisync in rclone<br>
-t, --time=VALUE  Set max life of files (e.g., -t 90d or --time=1y default is 90 years)<br>
-n, --no-dry-run  Run the script without dry-run safety<br>
--no-inhibit      Disable sleep/hibernate inhibition during rclone<br>

## Features

- [X] Fish functions *rclone_script*
- [X] Auto update the script
- [X] Auto fetch remote list from rclone config
- [X] Guided configuration (*partial*) (via `installer.fish`)
- [X] Avoid suspend/hibernation during rclone (via `systemd-inhibit`)

## Notes

> [!IMPORTANT]
> The rclone_script requires at least one remote configured by using `rclone config` from a shell terminal

## Disclaimer

This script was developed with assistance from AI technologies. While efforts have been made to ensure accuracy and functionality, users should verify all operations and understand the implications of using this script with their cloud storage services.
