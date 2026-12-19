#!/bin/bash
set -uo pipefail
umask 0027

pids=()
declare -A roles=()

start() {
    local role=$1
    shift
    "$@" &
    pids+=("$!")
    roles[$!]=$role
}

shutdown() {
    local rc=$1 pid
    trap '' TERM QUIT INT
    # Stop accepting traffic, then drain requests while backends are live.
    if [[ -n ${nginx_pid:-} ]]; then
        kill -QUIT "$nginx_pid" 2>/dev/null || :
        wait "$nginx_pid" 2>/dev/null || :
    fi
    for pid in "${pids[@]}"; do
        case ${roles[$pid]} in
            nginx) ;;
            http-svgo) kill -TERM "$pid" 2>/dev/null || : ;;
            *) kill -QUIT "$pid" 2>/dev/null || : ;;
        esac
    done
    wait 2>/dev/null || :
    exit "$rc"
}

# Record termination as a flag, including if a signal arrives while starting a child.
stopping=0
ready=0
trap 'stopping=1; if ((ready)); then shutdown 0; fi' TERM QUIT INT
start php-fpm php-fpm8.4 -F --fpm-config /etc/php/8.4/fpm/pool.d/www.conf
start php-tex-fpm php-fpm8.4 -F --fpm-config /etc/php/8.4/fpm/pool.d/www-tex.conf
start http-svgo /usr/bin/setpriv --reuid=www-data --regid=www-data --init-groups \
    /usr/bin/env -i PATH=/usr/local/bin:/usr/bin:/bin NODE_ENV=production NODE_PORT=8800 \
    /usr/bin/node /var/www/i.upmath.me/src/http-svgo.js
start nginx nginx -g 'daemon off;'
nginx_pid=${pids[-1]}
ready=1
if ((stopping)); then shutdown 0; fi
# Bash's wait -n can skip a worker already reaped before the first wait.
# Check all original worker PIDs, including services that fail on startup.
while :; do
    for pid in "${pids[@]}"; do
        if ! kill -0 "$pid" 2>/dev/null; then
            wait "$pid"
            rc=$?
            printf 'Required service %s exited (status %d); stopping container.\n' "${roles[$pid]}" "$rc" >&2
            shutdown 1
        fi
    done
    sleep 1
done
