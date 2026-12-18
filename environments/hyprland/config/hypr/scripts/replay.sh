#!/usr/bin/env bash
set -euo pipefail

action=${1:-start}
case "$action" in
    start|restart) ;;
    *) printf 'Usage: %s [start|restart]\n' "$0" >&2; exit 2 ;;
esac

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/hyprland"
mkdir -p "$HOME/clips" "$cache_dir"
replay_log="$cache_dir/replay.log"
exec >>"$replay_log" 2>&1

restart_feedback() {
    if [[ "$action" == restart ]]; then
        notify-send -a 'GPU Screen Recorder' -i camera-video "$@" || true
    fi
}

# Serialize launches; the recorder must not inherit this lock.
exec 9>"${XDG_RUNTIME_DIR:-$cache_dir}/gsr-replay.lock"
if ! flock -n 9; then
    restart_feedback 'Replay busy' 'Another replay launch is in progress.'
    exit 0
fi

recorder_pattern='^([^[:space:]]*/)?gpu-screen-recorder([[:space:]]|$)'
is_running() {
    pgrep -u "$UID" -f "$recorder_pattern" >/dev/null
}

if [[ "$action" == restart ]]; then
    pkill -SIGINT -u "$UID" -f "$recorder_pattern" || true
    for attempt in {1..50}; do
        if ! is_running; then break; fi
        sleep 0.1
    done
    if is_running; then
        printf 'Replay restart failed: the previous recorder did not stop.\n' >&2
        restart_feedback 'Replay restart failed' 'The previous recorder did not stop.'
        exit 1
    fi
elif is_running; then
    exit 0
fi

replay_log_start=$(( $(stat -c %s "$replay_log") + 1 ))
gpu-screen-recorder -w portal -restore-portal-session yes -f 60 -r 60 -c mp4 -k h264 \
    -a default_output -ac aac -o "$HOME/clips" -bm cbr -q 12000 9>&- &
recorder_pid=$!

# Keep the launch lock until the new executable is visible to the next call.
for attempt in {1..50}; do
    if ! kill -0 "$recorder_pid" 2>/dev/null; then
        break
    fi
    if is_running; then
        if [[ "$action" == start ]]; then exit 0; fi
        # The process starts before the portal grants capture. Wait for its first FPS report.
        for capture_attempt in {1..100}; do
            if ! kill -0 "$recorder_pid" 2>/dev/null; then break; fi
            if tail -c "+$replay_log_start" "$replay_log" | grep -F 'gsr info: update fps:' >/dev/null; then
                restart_feedback 'Replay restarted' 'The replay buffer is recording again.'
                exit 0
            fi
            sleep 0.2
        done
        break
    fi
    sleep 0.1
done
printf 'Replay launch could not be confirmed.\n' >&2
restart_feedback 'Replay capture unconfirmed' "Check $replay_log for details."
exit 1
