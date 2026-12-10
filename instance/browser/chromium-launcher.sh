#!/bin/sh
# With Chromium's sandbox disabled, its zygote still tries to drop capabilities.
# The runner denies capset. Launch child processes directly in this mode.
for arg in "$@"; do
    if [ "$arg" = --no-sandbox ]; then
        set -- --no-zygote "$@"
        break
    fi
done
exec "$(readlink -f "$0").bin" "$@"
