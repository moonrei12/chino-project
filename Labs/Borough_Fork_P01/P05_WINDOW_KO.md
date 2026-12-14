# 삼각형 상점의 창문과 조명 · 2026-12-14

[테스트 시작](Play_Window.cmd) · [저장된 시점](_qa/window_perf_view.png) · [창문](_qa/window_final_window.png) · [다른 순간](_qa/window_final_wave.png) · [바닥 종이](_qa/window_final_rest.png) · [종이가 흩날리는 장면](_qa/window_final_gust.png)

[전구 표면만 밝은 상태](_qa/window_final_off.png) · [실내 조명 추가](_qa/window_final_pendant.png) · [벽등 포함](_qa/window_final_day.png) · [야간](_qa/window_final_night.png)

## 바뀐 동작

- 원래 모서리의 깨진 창문에만 움직이는 커튼을 적용한다. 위쪽은 고정하고 아래로 갈수록 바람의 영향을 받는다. [셰이더](scripts/window_wind.gdshader)로 구현하며 천 충돌 시뮬레이션은 사용하지 않는다.
- [종이 처리](scripts/window_pages.gd)는 보도에 있던 37장과 창에서 떨어지는 7장에 하나의 MultiMesh를 쓴다. 떨어진 종이는 공통 바람 반응에 등록하고 움직이는 동안만 갱신한다. 7장은 주기적으로 순환한다. 62m 밖에서는 창문 바람 연출을 멈춘다. 테스트 중 발견한 물리 보간 경고는 물리 프레임에서 위치를 갱신하고 재사용 순간 보간을 초기화해 해결했다.
- [Blender 생성기](Borough_Source/apex.py)가 기록한 [34개 등 위치](assets/borough/ShopLights.json)에 벽등 10개, 실내 펜던트 19개, 카운터 등 5개를 배치했다. 광원별 실시간 그림자는 생략했다. 44~58m에서 광원이 점차 사라지며 파손된 상점 칸의 광원만 끈다. 직접광을 사용하므로 차폐가 완벽하지 않다. 변경 전 모델은 Borough_Source/before_wind에 보관했다.
- 둥근 모서리 뒤편에 있는 실제 외벽 충돌을 평면 거리 검사에서 걸러내던 현상을 수정했다. [수정 전](_qa/corner_before.txt)과 [수정 후](_qa/window_arc.txt)를 비교했다. 옆 칸을 먼저 연 상태에서 곡면에 대한 물리 질의로 외벽 이벤트를 재현했다. 이전에는 깊이 0m, 변경 후 1.92m, 반복 후 한도 3m다. 인접 칸의 가림 검사와 구조물의 충돌 한도는 그대로 둔다.
- [조명 및 종이](_qa/window_final.txt) · [정면과 양쪽 저속 충돌](_qa/window_slow.txt) · [투명화와 복원](_qa/window_cover.txt). 실제 사용자 입력과 전체 발사 연출을 동반한 검사는 하지 않았다.

## 성능

[테스트](tests/wind_bench.gd)는 Godot 4.8 Vulkan Forward+, RTX 3060, 1920×1080, 높이 32m, 화각 34.5°, 하향 47°, 회전 12.5°에서 측정했다. 군중, 수직동기, 오디오는 제외했다. 각 설정을 126 물리 틱씩 두 번 측정했다. 기존 조명과 메시를 유지하고 이번에 추가한 광원과 바람만 전환했다. 마지막 행은 전부 켠 상태에서 187 물리 틱에 걸쳐 바람 이벤트를 세 번 적용했다.

|조건|평균 FPS|1% low FPS|렌더 CPU ms|GPU ms|물리 표본 ms|드로 콜|
|---|---:|---:|---:|---:|---:|---:|
|[모두 끔](_qa/window_perf_off_0.csv) · [반복](_qa/window_perf_off_5.csv)|167.17|81.87|0.83|5.78|4.76|391|
|[바람](_qa/window_perf_wind_1.csv) · [반복](_qa/window_perf_wind_4.csv)|165.84|79.19|0.80|5.86|4.85|391|
|[바람과 조명](_qa/window_perf_both_2.csv) · [반복](_qa/window_perf_both_3.csv)|162.80|95.92|0.88|6.05|4.33|399|
|[종이 재비산](_qa/window_perf_gust.csv)|159.34|74.60|0.83|6.10|4.03|399|

평균 GPU 시간 차이는 약 0.27ms다. 짧은 구간을 비교한 값이며, GPU의 다른 작업이나 게임 내 군중 및 동시 파괴에 따라 결과가 달라질 수 있다.