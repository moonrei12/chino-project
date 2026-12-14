# P08 런던 상가와 시장
[배경 제작 규칙 25개](BACKGROUND_RULES_KO.md) · 독립판 Borough_Fork_P01 · 2026-12-15

## 제작 범위
컨셉 아트에서 선정한 녹색 시장 철골과 아치, 따뜻한 진열창, 석재와 벽돌이 겹치는 런던 상가를 기준으로 잡았다. [Borough Market 사진](https://www.timeout.com/london/news/join-borough-markets-virtual-cookbook-club-021821)의 높은 채광부와 밝은 주두, [Borough High Street 사진](https://alondoninheritance.com/londonpubs/george-inn-borough-high-street-southwark/)의 어두운 간판, 벽체와 꽃 장식을 참고했다. 해당 사진은 모델에 사용하지 않았다.

- [Blender 모델](Borough_Source/Borough_Rows.blend)과 [생성 코드](Borough_Source/rows.py)에서 철골 장식, 지붕 이음, 과일 진열대, 창틀, 돌출 간판, 난간, 꽃바구니를 추가했다. [기존 파일 사본](Borough_Source/before_p08)에 변경 전 상태를 보존했다.
- [재질](scripts/borough_rows.gdshader)에 지붕 물때, 목재와 금속 마모, 창가 음영을 반영했다. 6종 [실내 이미지](assets/borough/RoomsDay01.png)를 창 너머 시차 표현에 사용했다. 시장 채광부는 불투명 반사로 표현한다. 실내 전체를 입체화하거나 모든 신규 부품을 하이폴에서 개별 베이크한 단계까지 진행하지 않았다.
- [새 외벽](scripts/row_frontage.gd)에 기존의 저속 접촉, 외벽 누적 파손, 2층 유리, 먼지와 잔해, 가림 복원 처리를 연결했다. 추가 전면 170구간과 기존 중앙동 17구간이다. 시장은 입구와 양측 깊이를 구분했다. 측후면과 상층 구조, 코어는 고정이다. 모든 건물에 커튼과 종이, 실내 진입이 제공되는 것은 아니다.

## 화면과 판정
[저장 시점 시작 지점](_qa/london_repeat_start.png) · [시장 방향](_qa/london_repeat_market.png) · [상가 방향](_qa/london_repeat_shop.png)

[보조 시점 지붕](_qa/london_repeat_canopy.png) · [시장 입구](_qa/london_repeat_iron.png) · [상가](_qa/london_repeat_row.png) · [진열창](_qa/london_repeat_shopfront.png)

게임 시점에서는 지붕과 상부 벽이 넓게 보이고, 참고 그림보다 시장 입구가 가려진다. 젖은 도로 반사, 먼 배경의 건물 반복과 테스트용 차단 시설은 추가 작업이 필요하다. 근접 구도와 플레이 화면을 별도로 기록했다.

- [상가·시장 검사](_qa/p08_rerun.txt)에서 저속 접촉으로 유리 균열과 파손, 외벽 약 0.87m 파임, 정지와 3.27m 후진을 확인했다. 첫 회는 정지 전 판정과 촬영 시 가림 잔류가 있어 정지 관찰 시간과 카메라 복원 절차를 고쳐 다시 검사했다.
- 별도로 파손 이벤트를 직접 호출해 상가와 시장 각 3구간 잔해와 3m 코어, 가림 복원, 시장 조명 소등을 확인했다. 모든 지점을 수동 플레이로 검수한 결과는 아니다.
- [상가 전](_qa/p08_rerun_row_before.png) → [먼지](_qa/p08_rerun_row_dust.png) → [복원 후](_qa/p08_rerun_row_returned.png). [시장 전](_qa/p08_rerun_hall_before.png) → [먼지](_qa/p08_rerun_hall_dust.png) → [복원 후](_qa/p08_rerun_hall_returned.png).
- [양쪽 도로와 중앙동 접촉](_qa/p08_drive.txt)은 헤드리스 검사로 좌측 54.44m, 우측 54.26m 전진과 복귀, 중첩 0건을 기록했다. [중앙동 가림](_qa/p08_fade.txt)도 실제 렌더러에서 복원 후 파손을 유지했다.

## 성능
Godot 4.8 Vulkan Forward+, RTX 3060, 1920×1080. 저장 카메라 높이 32, 화각 34.5°, 기울기 47°, 방위 12.5°. 수직동기와 오디오를 끄고 군중 없이 자동 실행했다. 하위 1%는 가장 긴 1% 프레임의 평균 시간으로 환산했다. 물리는 엔진의 표본값이다.

| 구간 | 프레임 | 평균 FPS | 하위 1% FPS | 렌더 CPU ms | GPU ms | 물리 ms | 평균 드로 콜 | 최장 ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [시장 변경 전](_qa/london_before_0.csv) [후반](_qa/london_before_1.csv) |429|88.33|63.89|0.85|11.21|2.83|343|17.50|
| [변경 후](_qa/london_art_0.csv) [후반](_qa/london_art_1.csv) |318|65.43|55.49|0.81|15.17|2.43|344|18.48|
| [재측정](_qa/london_repeat_0.csv) [후반](_qa/london_repeat_1.csv) |329|67.78|47.94|0.89|14.64|2.83|344|25.41|
| [도로 7곳과 중앙동 4구간 파손](_qa/street_p08_rush.csv) |356|79.30|36.05|1.06|12.41|11.58|482|32.41|
| [동일 파손 재측정](_qa/street_p08repeat_rush.csv) |333|74.05|20.91|1.08|12.97|19.32|481|72.64|

시장의 드로 콜은 1회 늘었고 GPU 시간이 약 3.4~4.0ms 늘었다. 두 파손 시험에서 16.67ms를 넘긴 프레임은 각각 11개와 17개였다. [도로 높이 검사](_qa/street_p08repeat.txt)는 통과했으나 동시 파손의 하위 1% 목표인 45 FPS에는 두 번 모두 미달했다. 도로 갱신과 파편 생성을 따로 측정해 원인을 좁힐 필요가 있다. 장시간 플레이와 대규모 군중 동시 부하는 이번 시험에 포함하지 않았다.
