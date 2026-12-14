# 모서리 상점과 주행 연출 · 2026-12-14

[10.6초 게임 화면]( _qa/corner_show.mp4 ) · [플레이](Play_Window.cmd)

- [창문](_qa/window_recheck_window.png)은 실제 화면을 렌더링하는 카메라를 기준으로 거리를 판단한다. 촬영 시 멀리 있는 비활성 카메라 때문에 커튼과 종이가 멈추는 문제를 고쳤다. 첫 장면에서 3장의 종이가 나오며 창틀의 기존 도색은 유지했다. [테스트]( _qa/window_recheck.txt )
- [파손 전용 메시](scripts/broken_masonry.gd)는 모서리의 천장, 안쪽 벽, 처마 단면과 잔해를 곡면에 맞춘다. [기존](_qa/arc_old_light_high.png) · [0.87m](_qa/arc_final_light_high.png) · [1.92m](_qa/arc_final_hit_high.png) · [3m](_qa/arc_final_deep_edge.png). 게임의 충돌 판정과 깊이 한도는 변경하지 않았다. [모서리 접촉](_qa/arc_contact.txt), [가림 복원](_qa/arc_fade.txt), [저속 접촉](_qa/arc_slow.txt)을 재검사했다. 영상 마지막은 단계별 모델 확인을 위해 파손 상태를 직접 설정했다.
- [배기연](scripts/rear_vapour.gd)은 기존 게임의 부하와 엔진음 회전 값을 사용한다. 차체 움직임에서 분리된 연기는 천천히 떠오르며 사라진다. 최대 80개를 하나의 MultiMesh로 처리한다. [정차](_qa/vapour_check_rear.png) · [가속](_qa/vapour_check_moving.png) · [선회](_qa/vapour_check_turn.png) · [검사 기록](_qa/vapour_check.txt)

## 성능

Godot 4.8 Forward+ Vulkan, RTX 3060, 1920×1080, 기본 카메라, 군중·오디오·수직동기 제외. [정차 중 비교](tests/vapour_view.gd)는 끔·켬·켬·끔 순서로 매회 120 물리 틱씩 측정했다. 영상은 성능 시험과 별도로 1152×648, 30fps로 캡처했다.

|배기연|평균 FPS|1% low FPS|렌더 CPU ms|GPU ms|물리 표본 ms|
|---|---:|---:|---:|---:|---:|
|[끔 1](_qa/vapour_check_off_0.csv) · [2](_qa/vapour_check_off_3.csv)|270.72|129.54|0.635|3.542|5.342|
|[켬 1](_qa/vapour_check_on_1.csv) · [2](_qa/vapour_check_on_2.csv)|268.08|145.33|0.655|3.571|4.028|

정차 중 평균 GPU 시간은 약 0.03ms 늘었다. 짧은 측정이며 가속·군중·파괴가 겹칠 때의 성능은 별도다. 변경 전 파일은 Borough_Source/before_curve에 있다.