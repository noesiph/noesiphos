if status is-interactive
    if pgrep -f -- 'Hyprland.*--safe-mode' >/dev/null
        set_color --bold red; echo "Hyprland crashed and is in safe mode."
        set_color normal; echo "Type  rice-rescue  to find the cause and fix it (or just restart if it was a one-off)."
    end
end
set -g fish_greeting
set -gx SUDO_ASKPASS $HOME/.local/bin/qs-askpass
set -g fish_greeting
set -gx SUDO_ASKPASS $HOME/.local/bin/qs-askpass

set -gx QUOTING_STYLE literal
