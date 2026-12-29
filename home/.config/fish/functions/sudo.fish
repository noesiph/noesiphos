function sudo --wraps sudo --description 'sudo, asking for the password in the Quickshell panel'
    if set -q WAYLAND_DISPLAY; and test -x "$SUDO_ASKPASS"
        command sudo -A $argv
    else
        command sudo $argv
    end
end
