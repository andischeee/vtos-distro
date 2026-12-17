# Start VTOS full-screen on the first console for the live user.
if [ -z "$VTOS_SESSION" ] && [ "$(tty 2>/dev/null)" = "/dev/tty1" ] && [ "$(id -un)" = "vtos" ]; then
    export VTOS_SESSION=1
    exec /usr/local/bin/vtos-session
fi
