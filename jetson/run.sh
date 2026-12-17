#!/usr/bin/env bash
set -eo pipefail
cd "$(dirname "$(realpath "$0")")"
target=${JETSON_HOST:-jetson@10.10.16.180}
key="$HOME/.ssh/jetson_car_ed25519"
[[ $target =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.@-]*$ ]] || exit 2
ssh_opts=(-i "$key" -o IdentitiesOnly=yes -o ConnectTimeout=5 -o BatchMode=yes)
remote() { ssh "${ssh_opts[@]}" "$target" "$@"; }
local_ros() {
    source /opt/ros/jazzy/setup.bash
    [[ $1 == build ]] && return 0
    local AMENT_CURRENT_PREFIX="$PWD/.venv/ros-debs/opt/ros/jazzy"
    local msgs="$AMENT_CURRENT_PREFIX/share/vision_msgs/local_setup.bash"
    if [[ -f $msgs ]]; then source "$msgs"; fi
}
packages=(yolo_perception stm32_bridge)
[[ $# -le 2 ]] || exit 2
case ${2:-} in
    yolo|yolo_perception) packages=(yolo_perception) ;;
    stm32|stm32_bridge) packages=(stm32_bridge) ;;
    '') ;;
    *) echo "Unknown package: $2" >&2; exit 2 ;;
esac
sync_src() {
    remote 'set -e
        cd "$HOME"
        d=jetson_car_dev
        if mkdir "$d" 2>/dev/null; then touch "$d/.jetson-car-dev"; fi
        test ! -L "$d" && test -f "$d/.jetson-car-dev" || exit 1
        cd "$d"
        test ! -L src && test ! -e .git || exit 1
        for p in src/yolo_perception src/stm32_bridge; do
            test ! -L "$p" && test ! -e "$p/.git" || exit 1
        done
        mkdir -p src'
    local pkg
    for pkg in "${packages[@]}"; do
        rsync -az --safe-links --delete-delay --itemize-changes \
            --exclude=__pycache__ --exclude='*.pyc' --exclude=.git --exclude='.env*' \
            --exclude='*.pt' --exclude='*.engine' --exclude='*.onnx' --exclude='*.mcap' \
            -e "ssh ${ssh_opts[*]}" "src/$pkg" "$target:jetson_car_dev/src/"
    done
}
case ${1:-help} in
    setup) exec bash tools/setup.sh ;;
    setup-ssh)
        if [[ ! -f $key ]]; then
            mkdir -p "$HOME/.ssh"
            ssh-keygen -t ed25519 -C jetson-car-wsl -f "$key"
        fi
        ssh-copy-id -i "$key.pub" "$target"
        remote hostname ;;
    doctor)
        local_ros "$1"
        for cmd in colcon rsync ssh; do command -v "$cmd"; done
        colcon list --base-paths src
        .venv/bin/python -c 'import vision_msgs.msg, cv_bridge, torch, ultralytics; print("WSL Python OK")'
        remote 'bash -se' <<'REMOTE'
hostname
source /opt/ros/jazzy/setup.bash
for cmd in colcon rsync ros2 systemd-run; do command -v "$cmd"; done
systemctl --user show-environment >/dev/null
test -r "$HOME/yolo_venv/yolo11n.pt" || echo "Missing ~/yolo_venv/yolo11n.pt" >&2
"$HOME/yolo_venv/bin/python" -c 'import torch, ultralytics, vision_msgs.msg; print("CUDA:", torch.cuda.is_available())'
REMOTE
        ;;
    build)
        local_ros "$1"
        colcon build --base-paths src --symlink-install --packages-select "${packages[@]}" ;;
    test)
        local_ros "$1"
        PYTHONPATH="$PWD/src/yolo_perception:$PYTHONPATH" .venv/bin/python -m unittest discover -s src/yolo_perception/test ;;
    ssh) ssh -i "$key" -o IdentitiesOnly=yes "$target" ;;
    sync) sync_src ;;
    deploy)
        sync_src
        remote "bash -se -- ${packages[*]}" <<'REMOTE'
cd "$HOME/jetson_car_dev"
source /opt/ros/jazzy/setup.bash
colcon build --base-paths src --symlink-install --packages-select "$@"
REMOTE
        ;;
    start|stop|status|logs|collect)
        [[ ${2:-yolo} == yolo ]] || exit 2
        unit=jetson-car-dev-yolo
        case $1 in
            start)
                remote 'cd "$HOME/jetson_car_dev" && systemd-run --user --collect --unit=jetson-car-dev-yolo --working-directory="$PWD" bash -ec '\''source /opt/ros/jazzy/setup.bash
source install/local_setup.bash
exec "$HOME/yolo_venv/bin/python" install/yolo_perception/lib/yolo_perception/yolo_node'\''' ;;
            stop) remote systemctl --user stop "$unit" ;;
            status) remote systemctl --user status --no-pager "$unit" ;;
            logs) remote journalctl --user -fu "$unit" ;;
            collect)
                mkdir -p log
                out=$(mktemp log/yolo-XXXXXXXX.log)
                remote journalctl --user --no-pager -u "$unit" > "$out"
                echo "$PWD/$out" ;;
        esac ;;
    help|-h|--help)
        echo "Usage: ./run.sh {setup|setup-ssh|doctor|ssh|test|collect}"
        echo "       ./run.sh {build|sync|deploy} [yolo|stm32]"
        echo "       ./run.sh {start|stop|status|logs} yolo" ;;
    *) exit 2 ;;
esac
