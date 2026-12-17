# 실내 주행 비전 요구사항과 ROS 2 인터페이스

2026-12-17 초안 · 팀 main `204b433`과 공유된 시스템 아키텍처 본문 기준

## 담당 경계

비전 담당은 D435 입력, YOLO 검출, 중앙선 인식, 객체 추적, 지도 라벨링을 구현한다. 추후 웹 대시보드에서 영상과 판단 근거를 확인한다. A는 LiDAR와 SLAM, B는 STM32 구동부, C는 프레임과 센서 장착을 담당한다. 경로 계획, 최종 명령 선택, CAN, 터치 UI의 담당자는 팀에서 확정한다.

비전은 관측 결과와 유효 여부를 제공한다. 최종 주행 제어기가 수동·자율 모드와 보호 정지를 함께 판단한다. 비전 노드는 STM32에 직접 주행 명령을 보내지 않는다. 현재 브리지는 USB 시리얼과 바퀴별 PWM을 사용한다. 설계상의 CAN 차체 속도 명령은 별도 통합 과제다.

## 현재 구현

[YOLO 노드](../jetson/src/yolo_perception/yolo_perception/yolo_node.py)의 기본값이다. 실행 시 토픽과 모델 경로를 바꿀 수 있다.

| 방향 | 토픽 | 메시지 | 사용 방법 |
|---|---|---|---|
| 입력 | `/camera/camera/color/image_raw` | `sensor_msgs/msg/Image` | 검출 원본과 기준 시각 |
| 입력 | `/camera/camera/aligned_depth_to_color/image_raw` | `sensor_msgs/msg/Image` | 컬러에 정렬된 깊이 |
| 입력 | `/camera/camera/aligned_depth_to_color/camera_info` | `sensor_msgs/msg/CameraInfo` | 카메라 내부 파라미터 |
| 출력 | `/perception/detections` | `vision_msgs/msg/Detection2DArray` | 클래스명, 신뢰도, 픽셀 상자, 카메라 기준 XYZ |
| 출력 | `/perception/annotated_image` | `sensor_msgs/msg/Image` | 디버깅 영상 |

RGB와 깊이는 Best Effort, 깊이 1로 구독하고 최대 시각 차이 기본값 0.1초로 근사 동기화한다. CameraInfo는 별도로 수신한다. 검출 배열은 기본 Reliable 큐 10, 디버깅 영상은 Best Effort 큐 1이다. 검출 헤더는 RGB 헤더를 따른다. 검출 임계값 기본값은 0.25다.

`detections[].results[0].hypothesis.class_id`는 모델의 클래스 이름이다. 같은 결과의 `pose.pose.position`은 박스 중앙 5×5 유효 깊이 중앙값을 이용한 미터 좌표다. 광학 프레임에서 X는 오른쪽, Y는 아래, Z는 전방이다. Z는 차체 전단과 물체 사이의 여유 거리가 아니다. XYZ가 모두 0이거나 Z가 유효하지 않으면 거리 미측정으로 처리한다. 빈 검출 배열과 메시지 수신 중단을 구분한다. 현재 검출에는 지속적인 추적 ID가 없다.

## 추가 인터페이스 제안

아래 메시지는 설계안이다. 팀 합의 후 `vision_interfaces/msg`에 정의한다. 모든 관측에는 원본 시각과 좌표계를 담은 `std_msgs/Header`를 둔다. 실시간 상태는 최신값 위주로 소비하고 각 소비자가 수신 시각과 원본 시각을 함께 검사한다. 만료 시간은 실기 지연 측정 후 정한다.

| 토픽 | 제안 메시지 | 주요 필드와 의미 | 소비자 |
|---|---|---|---|
| `/perception/tracks` | TrackedObjectArray | 객체별 uint64 track_id, string class_name, float32 score, Point position_m, bool depth_valid | 주행 판단, 지도, 웹 |
| `/perception/lane` | LaneEstimate | bool valid, float32 lateral_error_m, float32 heading_error_rad, float32 confidence | 경로 추종, 웹 |
| `/perception/traffic_light` | TrafficLightState | uint64 track_id, 상태 UNKNOWN/RED/YELLOW/GREEN, float32 confidence, bool relevant | 주행 판단, 웹 |
| `/perception/semantic_objects` | SemanticObjectArray | 지도별 string map_id, 객체별 string object_id, string label, Point position_m, uint32 observations | 지도 저장, UI, 웹 |

- 추적 ID는 실행 세션 안에서만 유효하다. 연속 영상의 동일 객체에 같은 ID를 부여한다. 추적 종료와 재등장 규칙은 가림 실험으로 정한다.
- 중앙선 오차는 `base_link` 기준으로 목표선이 왼쪽이면 양수, 목표 진행 방향이 반시계 방향이면 양수로 제안한다. 전방 기준 지점과 카메라 외부 파라미터를 확정한 뒤 미터로 환산한다. 보정 전에는 픽셀을 미터 필드에 넣지 않는다.
- 녹색은 신호 정지 사유만 해제한다. 보행자, LiDAR 보호 정지, 자율주행 취소 등 다른 사유를 해제하지 않는다. 신호 미검출과 오래된 입력을 녹색으로 해석하지 않는다.
- 차량과 방지턱은 후보 기능이다. 모형 차량 검출률과 시연 범위를 확인한 뒤 확정한다. 차량 추종이나 추월은 이 초안에 포함하지 않는다.

## 매핑과 모드 연동

[RF2O 기본 설정](../jetson/src/rf2o_laser_odometry/launch/rf2o_laser_odometry.launch.py)은 `/scan`을 입력받아 `/odom_rf2o`와 `odom → base_link` TF를 제공한다. 실제 로봇의 프레임 이름과 중복 발행 여부를 확인한다.

1. A와 `map → odom`의 발행 주체, 지도 ID, 매핑 시작·저장·불러오기 이벤트를 합의한다. C와 `base_link → camera_link` 장착 변환을 실측한다. 카메라 드라이버가 제공하는 광학 프레임까지 연결을 확인한다.
2. 매핑 중 검출 시각의 TF로 유효한 3D 점을 `map` 좌표로 변환한다. 변환이 없거나 깊이가 무효면 해당 관측의 지도 등록을 건너뛰고 원인을 기록한다.
3. 고정 객체만 클래스와 지도상 근접성으로 묶고 여러 시점에서 확인한 뒤 등록한다. 신호등은 위치만 저장한다. 사람과 이동 차량은 실시간 표시 대상으로 둔다.
4. 지도와 객체 목록에 같은 지도 ID를 기록한다. 저장 실패 시 세션을 유지하고 재시도한다. 다른 지도 ID의 객체 목록은 불러오지 않는다. 보호 정지 중에도 매핑 세션을 유지한다.

## 통합 시험과 미결 사항

| 시험 | 확인할 결과 |
|---|---|
| 합성 RGB-D와 빈 깊이 재생 | 유효 XYZ와 미측정 상태를 구별하고 무효 좌표가 지도에 쌓이지 않는다 |
| 모형 신호등 전환과 보행자 동시 진입 | 녹색으로 바뀌어도 다른 정지 사유가 유지된다 |
| 중앙선 좌우 이동·가림 | 오차 부호가 맞고 선을 잃으면 valid가 false로 바뀐다 |
| 같은 고정 객체 재관측 및 지도 재로드 | 중복 없이 같은 지도에 복원된다 |
| 입력 중단·TF 누락·조이스틱 개입 | 오래된 판단을 재사용하지 않고 자율주행 취소 후 자동 재시작하지 않는다 |

실기 전 합의할 항목은 주행 방향별 보호 구역과 제동 거리, 인식 만료 시 동작, 신호등 적용 구역과 정지 위치, 중앙선 추종과 지도 경로의 우선순위다. 실측 전에는 정지 거리나 지연 기준을 확정하지 않는다. 웹 대시보드는 우선 읽기 전용으로 영상, ID, 거리 유효성, 지도, 지연, 정지 사유를 표시한다.
