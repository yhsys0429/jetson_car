# jetson_car

## Windows에서 시작하기

저장소 최상위의 **run.bat**을 더블클릭하고 번호를 입력한 뒤 Enter를 누른다. Windows 탐색기에서 현재 WSL 저장소를 열려면 주소창에 `\\wsl.localhost\Ubuntu-24.04\home\ubuntu\jetson_car`를 입력한다. 계정명과 저장소 위치는 PC에 맞게 바꾼다.

1. **1번 Setup WSL**로 로컬 환경을 준비한다. 빌드와 테스트가 성공하면 Windows 바탕화면에 **Jetson Car** 바로가기가 생긴다. 이후에는 바로가기를 더블클릭하면 같은 번호 메뉴가 열린다. 저장소를 옮겼다면 새 위치에서 1번을 다시 실행한다.
2. 실기 작업이 필요하면 **2번 Setup SSH**에서 대상 계정을 설정하고 **3번 Doctor**로 확인한다.
3. 평소에는 **4번**으로 로컬 검증 후 **5번**으로 두 패키지를 배포하거나 **6번**으로 YOLO만 배포한다.

[설치 조건, 메뉴 설명과 실기 실행 방법](jetson/README.md#windows-메뉴)
