#!/usr/bin/env bash
set -eo pipefail
cd "$(dirname "$0")/.."
source /etc/os-release
if [[ $ID != ubuntu || $VERSION_ID != 24.04 || $(uname -m) != x86_64 ]]; then
    echo 'Setup requires Ubuntu 24.04 x86_64 (WSL2).' >&2
    exit 1
fi
packages=(build-essential git rsync openssh-client python3-venv python3-pip
    python3-colcon-common-extensions python3-numpy python3-opencv
    ros-jazzy-ros-base ros-jazzy-cv-bridge ros-jazzy-message-filters
    ros-jazzy-rosbag2 ros-jazzy-rosbag2-storage-mcap)
if [[ ! -f .venv/ros-debs/opt/ros/jazzy/share/vision_msgs/local_setup.bash ]]; then
    packages+=(ros-jazzy-vision-msgs)
fi
missing=()
for pkg in "${packages[@]}"; do
    if [[ $(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null) != 'install ok installed' ]]; then
        missing+=("$pkg")
    fi
done
if (( ${#missing[@]} )); then
    echo "Installing ${missing[*]}"
    sudo apt-get update
    if ! apt-cache show ros-jazzy-ros-base >/dev/null 2>&1; then
        sudo apt-get install -y ca-certificates curl software-properties-common
        sudo add-apt-repository -y universe
        tmp=$(mktemp -d)
        trap 'rm -f "$tmp/ros2-apt-source.deb"; rmdir "$tmp"' EXIT
        version=1.3.0
        curl -fsSL "https://github.com/ros-infrastructure/ros-apt-source/releases/download/$version/ros2-apt-source_${version}.noble_all.deb" \
            -o "$tmp/ros2-apt-source.deb"
        echo "f31d84adf5054c7d60ded0e82c0f776a77ea33af53d08f40b9ad7c94cca55296  $tmp/ros2-apt-source.deb" | sha256sum -c -
        sudo dpkg -i "$tmp/ros2-apt-source.deb"
        sudo apt-get update
    fi
    sudo apt-get install -y "${missing[@]}"
fi
if [[ ! -x .venv/bin/python ]]; then
    /usr/bin/python3 -m venv --system-site-packages .venv
fi
if ! .venv/bin/python -c 'import torch, torchvision, ultralytics, cv2, numpy; assert numpy.__version__.startswith("1.")' 2>/dev/null; then
    .venv/bin/python -m pip install 'numpy<2' torch torchvision --index-url https://download.pytorch.org/whl/cpu
    .venv/bin/python -m pip install 'numpy<2' opencv-python==4.11.0.86 ultralytics==8.3.203
fi
bash run.sh build
bash run.sh test
