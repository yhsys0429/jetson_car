#!/usr/bin/env bash
cd "$(dirname "$0")/.." || exit 1
config=.env.jetson-host
if [[ -z $JETSON_HOST && -s $config ]]; then
    JETSON_HOST=$(<"$config")
fi
export JETSON_HOST
desktop_shortcut() {
    if ! command -v powershell.exe >/dev/null; then
        echo 'Windows PowerShell unavailable. Skipping desktop shortcut.' >&2
        return
    fi
    JETSON_MENU_ROOT="$(dirname "$PWD")" WSLENV="JETSON_MENU_ROOT/w:${WSLENV:-}" \
        powershell.exe -NoProfile -NonInteractive -Command "$(<tools/desktop.ps1)"
}
while true; do
    printf '\n========== Jetson Car | %s ==========\n' "${JETSON_HOST:-jetson@10.10.16.180}"
    cat <<'MENU'
  1. Setup WSL + build + test     7. Start YOLO
  2. Setup SSH / change host      8. Stop YOLO
  3. Doctor                       9. Status
  4. Local build + test          10. Live logs (Ctrl+C)
  5. Deploy both packages        11. Collect logs
  6. Deploy YOLO only            12. SSH terminal
  0. Exit
MENU
    read -rp 'Select > ' number || exit 0
    case $number in
        0) exit 0 ;;
        1) bash run.sh setup && desktop_shortcut ;;
        2)
            read -rp 'user@host (Enter to keep current) > ' host || exit 0
            if [[ -n $host ]]; then
                if [[ ! $host =~ ^[a-zA-Z0-9_.-]+@[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ || $host == -* ]]; then
                    echo 'Expected user@host'
                    continue
                fi
                JETSON_HOST=$host
                printf '%s\n' "$host" > "$config" || continue
            fi
            bash run.sh setup-ssh ;;
        3) bash run.sh doctor ;;
        4) bash run.sh build && bash run.sh test ;;
        5) bash run.sh deploy ;;
        6) bash run.sh deploy yolo ;;
        7) bash run.sh start yolo ;;
        8) bash run.sh stop yolo ;;
        9) bash run.sh status ;;
        10) trap ':' INT; bash run.sh logs; trap - INT; continue ;;
        11) bash run.sh collect ;;
        12) bash run.sh ssh ;;
        *) continue ;;
    esac
    result=$?
    if (( result == 0 )); then echo '[OK]'; else echo "[Failed] exit $result"; fi
done
