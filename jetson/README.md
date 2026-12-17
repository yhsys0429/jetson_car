# Jetson ROS 2 작업공간

`src/yolo_perception`은 Intel RealSense D435의 RGB 영상과 정렬된 깊이 영상에서 YOLO11n으로 물체를 검출하고 카메라 기준 XYZ를 계산한다. 입력과 출력 토픽은 [패키지 문서](src/yolo_perception/README.md)에, Jetson에서 확인한 동작은 [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md)에 있다.

Jetson에서 `~/ros2_ws`는 기존 센서 환경을 사용하는 YOLO 실기 검증용이고, `~/jetson_car/jetson`은 STM32 브리지·SSH 키보드 릴레이와 팀 ROS 2 패키지의 빌드용이다. 팀 작업공간에서 YOLO를 직접 빌드하는 절차도 아래에 있다. 각 터미널에서 먼저 `source /opt/ros/jazzy/setup.bash`를 실행한 뒤, 해당 작업공간의 `install/setup.bash`를 불러온다.

## Windows 메뉴

Windows x64에서 저장소 루트의 `run.bat`을 더블클릭한다. WSL2 배포판 이름은 `Ubuntu-24.04`를 사용한다. Windows 드라이브에서도 실행할 수 있도록 경로를 변환한다. WSL 홈에 저장소를 두면 Linux 파일 권한과 심볼릭 링크를 그대로 사용할 수 있다. CMD가 UNC 작업 경로를 지원하지 않는다고 표시해도 메뉴가 나오면 정상이다.

Ubuntu가 없으면 설치 질문에 Y를 입력한다. Windows 관리자 권한, 재부팅, Ubuntu 사용자 생성이 필요할 수 있다. 완료 후 다시 실행한다. 최초 설정에는 인터넷과 Ubuntu sudo 권한이 필요하다.

| 번호 | 작업 |
|---|---|
| 1 | 누락된 apt 패키지와 ROS 2 Jazzy 설치, 프로젝트 .venv 및 CPU용 PyTorch·YOLO 준비, 로컬 빌드와 테스트 |
| 2 | SSH 대상 설정 및 공개키 등록. 주소는 Git에서 제외된 jetson/.env.jetson-host에 저장 |
| 3 | WSL과 Jetson 환경 진단 |
| 4 | 로컬 두 패키지 빌드와 YOLO 단위 테스트 |
| 5 / 6 | 두 패키지 배포 / YOLO만 배포 |
| 7 / 8 / 9 | 개발용 YOLO 시작 / 중지 / 상태 |
| 10 / 11 | 실시간 로그 보기 / 로그 파일 저장 |
| 12 / 0 | SSH 터미널 열기 / 메뉴 종료 |

1번을 완료하면 Windows PowerShell로 현재 사용자 바탕화면에 Jetson Car 바로가기를 생성하거나 갱신한다. 같은 이름의 다른 바로가기는 덮어쓰지 않는다.

2번에서 대상이 맞으면 Enter를 누른다. 새 키에 암호를 설정하면 자동 접속을 위해 WSL의 ssh-agent에 키를 등록해야 한다. 첫 연결에서는 호스트 지문을 확인하고 Jetson 암호를 입력한다. 메뉴에는 암호를 저장하지 않는다. 1번은 Jetson에 패키지를 설치하거나 모델과 녹화 데이터를 내려받지 않는다.

## WSL에서 Jetson으로 개발 버전 배포

WSL에서 아래 명령을 실행한다. 기존 WSL 환경의 `.venv`와 ROS 2 Jazzy를 사용한다. 새로 구성할 때는 아래 설치 예시에서 Python 가상환경 경로를 `$PWD/.venv`로 지정한다.

```bash
cd ~/jetson_car/jetson
./run.sh setup-ssh    # 최초 한 번만 Jetson 계정 암호 입력
./run.sh doctor       # 로컬 Python과 원격 ROS, CUDA, 사용자 서비스 점검
./run.sh build
./run.sh test         # YOLO 깊이 계산 단위 테스트
./run.sh deploy yolo  # 소스 동기화 후 Jetson에서 선택 빌드
./run.sh start yolo
./run.sh status
./run.sh logs         # Ctrl+C로 로그 보기 종료
./run.sh stop yolo
./run.sh collect      # 사용자 서비스 로그를 WSL의 jetson/log/에 저장
```

기본 접속 대상은 `jetson@10.10.16.180`이며 주소가 바뀌면 WSL에서 `export JETSON_HOST=jetson@새주소`로 지정한다. 키는 `~/.ssh/jetson_car_ed25519`를 사용한다. `./run.sh ssh`로 접속할 수 있다.

`build`, `sync`, `deploy` 뒤에 `yolo` 또는 `stm32`를 붙인다. 생략하면 두 패키지를 처리한다. `sync`는 전송만 한다. **원격 ~/jetson_car_dev/src 아래 선택한 패키지에서 WSL에 없는 파일은 삭제될 수 있다.** 원격 개발 복사본은 직접 편집하지 않는다. 기존 Git 클론과 ~/ros2_ws는 유지한다. 모델과 녹화 파일은 별도로 관리한다.

Jetson에는 rsync, colcon, ROS 2 의존성, 사용자 systemd 세션이 필요하다. YOLO 실행에는 ~/yolo_venv/bin/python과 ~/yolo_venv/yolo11n.pt가 필요하다. 카메라 노드는 별도로 실행한다. 실행 중인 개발용 YOLO는 재배포 전에 중지한다. STM32는 빌드까지만 지원한다. 기존 키보드 릴레이는 팀 저장소 경로를 계속 사용한다.

## Windows VS Code와 WSL2

WSL2 Ubuntu 24.04에 [ROS 2 Jazzy](https://docs.ros.org/en/jazzy/Installation/Ubuntu-Install-Debs.html)를 준비한다. 개인 Fork 클론의 `jetson/` 디렉터리를 VS Code WSL 확장으로 연다. 이미 클론했다면 기존 디렉터리를 사용한다.

```bash
git clone --branch feature/jetson-vision https://github.com/yhsys0429-create/jetson_car.git ~/jetson_car
cd ~/jetson_car/jetson
code .
```

팀 원본에서 직접 작업하는 경우에는 `git clone https://github.com/LeeKiBeom1/jetson_car.git ~/jetson_car`로 클론할 수 있다. 개인 Fork를 클론한 경우 `origin`은 개인 Fork이고, 팀 원본은 `upstream`으로 등록해 사용한다.

ROS 2 Jazzy 설치 후 빌드와 녹화 재생에 필요한 패키지를 확인하고, 아래 목록에서 빠진 항목만 설치한다.

```bash
sudo apt install python3-colcon-common-extensions python3-venv \
  python3-numpy python3-opencv ros-jazzy-cv-bridge \
  ros-jazzy-message-filters ros-jazzy-vision-msgs \
  ros-jazzy-rosbag2 ros-jazzy-rosbag2-storage-mcap
source /opt/ros/jazzy/setup.bash
colcon build --symlink-install --packages-select yolo_perception
source install/setup.bash
```

WSL에서는 ROS 2 모듈, `cv_bridge`, PyTorch, Ultralytics를 함께 사용할 수 있는 기존 Python 환경을 우선 사용한다. 아래는 호환되는 환경이 없을 때 프로젝트 전용 CPU 환경을 만드는 예다.

```bash
python3 -m venv --system-site-packages "$HOME/.venvs/jetson-car"
yolo_python="$HOME/.venvs/jetson-car/bin/python"
"$yolo_python" -m pip install torch torchvision --index-url https://download.pytorch.org/whl/cpu
"$yolo_python" -m pip install 'numpy<2' 'opencv-python==4.11.0.86' ultralytics
"$yolo_python" -m unittest discover -s src/yolo_perception/test
```

위 경로는 새 환경을 만드는 예시다. 기존에 검증한 `jetson/.venv`와 시스템 OpenCV 구성은 [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md#wsl2-개발-환경-및-cpu-검증)에 기록돼 있다.

## 센서 없이 YOLO 확인

YOLO11n 가중치와 MCAP 녹화 폴더를 별도로 준비한다. 녹화 폴더에는 `metadata.yaml`과 `.mcap` 파일이 필요하다. 녹화에 RGB, 정렬 깊이, 정렬 깊이의 CameraInfo 토픽이 포함돼 있어야 한다.

```bash
source /opt/ros/jazzy/setup.bash
source install/setup.bash
ros2 run --prefix "$HOME/.venvs/jetson-car/bin/python" yolo_perception yolo_node \
  --ros-args -p device:=cpu -p model_path:="$HOME/models/yolo11n.pt" -p use_sim_time:=true
```

기존 환경을 사용하는 경우 위 명령의 Python과 `model_path`를 실제 경로로 바꾼다.

별도 WSL 터미널에서 `source /opt/ros/jazzy/setup.bash`를 실행한 뒤 `ros2 bag play /path/to/bag --clock --rate 0.5`로 녹화를 재생한다. `/perception/detections`와 `/perception/annotated_image`에서 결과를 확인한다.

## Jetson에서 실기 확인

### 기존 Jetson 작업공간에서 YOLO 배포

WSL에서 검증한 커밋을 개인 Fork에 Push한다. Jetson에 SSH로 접속한 뒤 Git 클론에서 작업 트리와 브랜치를 확인하고 Pull한다. 아래 예시는 클론이 `~/jetson_car`에 있고, `origin`이 개인 Fork이며, 현재 브랜치가 `feature/jetson-vision`인 경우다.

```bash
cd ~/jetson_car
git status --short --branch
```

작업 트리가 깨끗하고 브랜치가 맞으면 다음을 실행한다.

```bash
git pull --ff-only origin feature/jetson-vision
git rev-parse HEAD
```

Pull 결과가 WSL에서 검증한 커밋인지 확인한다. 첫 배포 전에 `~/ros2_ws/src`에서 기존 `yolo_perception` 소스와 로컬 변경을 확인한다. 기존 패키지가 있으면 변경 내용을 비교하고 보존한 뒤 연결 방식을 결정한다. 같은 이름의 패키지가 없고 대상 경로가 비어 있으면 다음과 같이 패키지 폴더를 연결할 수 있다.

```bash
ln -sT "$HOME/jetson_car/jetson/src/yolo_perception" "$HOME/ros2_ws/src/yolo_perception"
```

이 링크는 최초 연결 시 사용한다. 이후 Pull은 링크 대상 소스를 갱신한다. `~/ros2_ws`에서 `colcon list --base-paths src`를 실행해 `yolo_perception`이 한 번만 발견되는지 확인하고, 기존 빌드 옵션으로 해당 패키지만 빌드한다. 기본 colcon 설치 레이아웃을 사용하는 예시는 다음과 같다.

```bash
cd ~/ros2_ws
source /opt/ros/jazzy/setup.bash
colcon build --packages-select yolo_perception
```

새 실행 터미널에서 Jazzy를 불러온 뒤 `source ~/ros2_ws/install/setup.bash`를 실행한다.

### 팀 저장소 작업공간에서 YOLO 직접 빌드

팀 저장소의 작업공간에서 YOLO를 직접 사용한다면 다음과 같이 빌드한다.

```bash
cd ~/jetson_car/jetson
source /opt/ros/jazzy/setup.bash
colcon build --symlink-install --packages-select yolo_perception
```

새 실행 터미널에서 Jazzy를 불러온 뒤 `source ~/jetson_car/jetson/install/setup.bash`를 실행한다. 공용 브랜치의 패키지 문서에는 빌드 전 `source ~/yolo_venv/bin/activate`도 포함돼 있었다. 아래 패키지 문서의 실행 명령은 `--prefix`로 Jetson용 Python을 지정한다.

두 작업공간 모두 [패키지 문서](src/yolo_perception/README.md)에 따라 D435 정렬 깊이를 활성화하고, Jetson용 PyTorch가 설치된 Python과 로컬 YOLO11n 가중치로 노드를 실행한 뒤 두 출력 토픽을 확인한다.

## Jetson에서 STM32 브리지 실행

ROS 2 소스는 팀 저장소의 `jetson/src/`에서 수정한다. Jetson에서 STM32 브리지를 빌드하고 실행한다.

```bash
cd ~/jetson_car/jetson
source /opt/ros/jazzy/setup.bash
colcon build --symlink-install --packages-select stm32_bridge
source install/setup.bash
ros2 run stm32_bridge serial_bridge
```

맥의 무선 키보드 조작 도구는 이 작업공간에서 빌드한 `keyboard_relay`를 SSH로 실행한다. SSH 릴레이는 `~/jetson_car/jetson/install/setup.bash`와 `~/jetson_car/jetson/install/stm32_bridge/lib/stm32_bridge/keyboard_relay`를 사용하므로 이 작업공간의 패키지별 설치 경로를 사용한다. 브리지는 STM32의 기본 USB 포트 `/dev/ttyACM0`을 사용한다.

## LiDAR와 레이저 오도메트리 의존성

LiDAR 드라이버(`sllidar_ros2`)와 레이저 오도메트리(`rf2o_laser_odometry`)는 `src/`에 포함돼 있다. 원본 저장소 주소와 포함한 버전은 [third_party.repos](third_party.repos)에 기록한다.

ROS 2 Jazzy 환경과 패키지의 시스템 의존성을 준비한 뒤, 작업공간 루트에서 네 패키지를 함께 빌드한다.

```bash
cd ~/jetson_car/jetson
source /opt/ros/jazzy/setup.bash
colcon build --symlink-install
source install/setup.bash
```
