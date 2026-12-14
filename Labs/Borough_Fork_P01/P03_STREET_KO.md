# 삼거리 상점과 도로 · 2026-12-14

[직접 플레이](Play_Street_Detail.cmd) · [기본 코스](Play_Borough.cmd) · [군중 코스](Play_Borough_600.cmd)

전용 코스는 상점 옆에서 시작하며 도로 파손 세 곳을 미리 표시한다. W로 계속 밀고 S로 후진한다. Space로 정지하고 R로 초기화한다. C로 카메라를 조정할 수 있다. 일반 코스는 원래 위치를 유지한다.

## 화면 비교
|항목|기존|수정본|
|---|---|---|
|저장된 플레이 시점|[기존](_qa/street_before_play.png)|[수정](_qa/street_check_play.png)|
|포장 파손|[기존](_qa/street_before_road.png)|[수정](_qa/street_check_road.png)|
|벽과 기둥|[기존](_qa/street_before_wall.png)|[수정](_qa/street_check_wall.png) · [저속 충돌 뒤](_qa/street_column.png)|
|위층과 지붕|[기존](_qa/street_before_roof.png)|[수정](_qa/street_check_roof.png)|

- 파인 면은 무광이며 노출된 골재, 갈라진 아스팔트, 두께가 있는 조각으로 구성한다. 높이 격자는 Jolt 충돌과 공유한다. 조각 자체는 시각용이다. 균열 및 표면 노멀 데이터는 [직접 생성한 텍스처](Borough_Source/fracture.py)로 재사용한다.
- 삼각형 상점의 위층과 지붕창에 커튼, 블라인드, 물끊기, 판금과 환기구를 추가했다. 유리에는 각도에 따른 반사와 실내 깊이를 근사해 표시한다. [Blender 모델](Borough_Source/Borough_Apex.blend)은 유리 단계별 교체용 모델을 포함해 42개 오브젝트, 57,371개 삼각형이다. [파손 단면](scripts/broken_masonry.gd)은 별도 게임 메시로 만든 벽돌, 모르타르, 석재, 회벽과 철물이다. 원래 바닥 잔해는 유지했다. 백업은 Borough_Source/before_street에 있다.

## 동작 확인
- [저속 접촉](_qa/press_final.txt)에서 중앙 상점의 둥근 정면과 양 측면을 각각 약 1.89km/h로 밀었다. 각 방향에서 약 0.87m까지 파손됐다. 제동·정차 중 진행 멈춤, 비스듬한 접촉의 제외 판정과 후진을 검사했다. 외벽의 게임용 파손 규칙이며 주변 블록아웃은 포함하지 않는다.
- [실행 위치 재현](_qa/street_preview2.txt)에서 전진 입력 후 42, 63, 91번째 물리 틱에 균열, 유리 파손, 외벽 붕괴를 확인했다. [고속 접촉과 재진입](_qa/street_fast2.txt), [측면](_qa/street_bays.txt), [가림 42부품](_qa/street_fade2.txt), [연석](_qa/street_curb.txt)도 통과했다. 후진 뒤 정지 회전 검사는 먼저 제동해 속도 0을 확인하도록 수정했다.
- [도로 7회 변경](_qa/street_check.txt) 뒤 4,375개 지점의 도로 높이와 수직 충돌 탐침 간 최대 오차는 약 0.014mm였다.

## 성능
Godot 4.8 Forward+ Vulkan, RTX 3060, i5-10400F. 1920×1080, 높이 32m, 화각 34.5°, 내려다보는 각도 47°, 회전 12.5°. 수직동기와 오디오는 껐다. 270 물리 틱 동안 도로 7회 변형과 4칸의 외벽 파손을 직접 호출했다. 별도의 폭발 연출은 제외했다. 600은 맵의 활성 개체 수다.

|조건|평균 FPS|1% low FPS|렌더 CPU ms|GPU ms|물리 표본 ms|최장 프레임 ms|
|---|---:|---:|---:|---:|---:|---:|
|[군중 없음](_qa/street_check_rush.csv)|154.91|57.57|0.89|6.23|10.20|19.23|
|[600명](_qa/street_check600_rush.csv)|119.28|33.92|0.85|7.77|21.38|42.78|
|[600명 반복](_qa/street_repeat600_rush.csv)|119.79|37.94|0.86|7.77|15.84|28.47|

짧은 부하 시험이다. 엔진의 물리 표본과 렌더링 시간은 측정 주기가 달라 합산하지 않는다. [첫 측정](_qa/street_check600.txt)의 도로 첫 갱신에 27.23ms가 걸렸으며 [재측정](_qa/street_repeat600.txt)에서는 8.76ms였다. 군중과 연속 파괴가 겹치면 60 FPS를 밑도는 프레임이 남는다.
