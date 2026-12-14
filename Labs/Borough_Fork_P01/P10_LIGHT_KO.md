# P10 런던 상가 그래픽 검토
2026-12-15 · Borough_Fork_P01 독립판. 그래픽을 우선한다. 기존 카메라와 도로 폭을 유지했다. [수정 전 파일](Borough_Source/before_p10)

## 기준
사용자가 제공한 런던 컨셉 아트와 [Historic England의 Borough High Street 101번지 기록](https://historicengland.org.uk/listing/the-list/list-entry/1378360)에서 벽돌 아치, 목재 상하창과 가는 유리살의 비례를 참고했다. 실제 특정 건물의 정밀 실측 복원은 아니다. [norio의 게시물](https://x.com/norio/status/2131837319884013804)에서 연결한 [고엔지 역 데모](https://norio.github.io/tokyo-platform/)의 첫 화면을 직접 확인했다. 낮은 옆빛과 구조물 사이 그림자, 금속의 좁은 반사광을 참고했다. X 영상은 재생할 수 없었고 데모의 코드나 자산은 사용하지 않았다.

## 화면 비교
- [기존 플레이 화면](_qa/glass_before_play.png) · [수정 플레이 화면](_qa/sun12_play.png) · [시장](_qa/city12_market.png)
- [기존 상가](_qa/glass_before_street.png) · [수정 상가](_qa/sun12_street.png) · [야간](_qa/sun12_night.png)
- [기존 창틀](_qa/glass_before_detail.png) · [수정 창틀](_qa/sun12_detail.png)
- [기존 굴뚝](_qa/glass_before_row.png) · [수정 굴뚝](_qa/sun12_row.png) · [중앙동 굴뚝](_qa/sun12_apex_side.png)

플레이 화면은 높이 32, 화각 34.5°, 기울기 47°, 방위 12.5°다. 창과 굴뚝 근접 사진은 가림을 끄고 따로 찍었다. 태양 각도와 하늘 에너지 조합을 두 구도에서 비교했다. 최종 햇빛은 X -34°, Y 217°이며 야간 광원은 X -36°, Y 21°다. 런던의 특정 시각을 재현한 천문 각도는 아니다.

## 작업
- [상가](Borough_Source/rows.py) 굴뚝은 10각, [중앙동](Borough_Source/apex.py)은 14각에서 각 24각으로 세분화했다. 회전 단면의 기울기에 따라 면 모서리 노멀을 설정해 원주를 매끄럽게 이으면서 단차를 보존했다.
- 창 좌표를 반 칸 잘못 계산해 한 창이 두 조명 구역에 걸리던 현상을 수정했다. 개구부와 안쪽 유리, 높이가 다른 창짝, 겹친 살, 잠금쇠, 인방과 돌출 창턱을 만들었다. 위층 커튼과 내부 실루엣은 셰이더 표현이다. 창가 조명은 점광원이다.
- [마감 재질](scripts/borough_rows.gdshader)에서 목재·석재·벽돌·유리를 구분하고 면 방향, 습기와 마모에 따라 거칠기와 반사 강도를 달리했다. 지붕의 채광창과 홈통, 간이 입간판과 버려진 인쇄물, [노면](scripts/fork_road.gdshader)의 물기와 보도블록을 보강했다.
- [일광 환경](scripts/street_daylight.gd)에 방향광, 하늘광, 4096 그림자 아틀라스, 화면 공간 간접광·반사·주변광 차폐, 옅은 볼륨 안개와 ACES를 적용했다. [Godot 반사 프로브 문서](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/reflection_probes.html)를 따라 4개 영역을 박스 투영으로 처리했다. 실시간 화면 반사 밖의 프로브는 매 프레임 갱신하지 않아 움직이는 물체의 모습과 다를 수 있다.

## 반복 무늬
[Variation 생성기](Borough_Source/weather.py)의 녹색 채널은 가로 32, 세로 3의 노이즈로 길쭉한 물때를 표현한다. 이를 그을음과 석재, 젖은 표면에 공통으로 쓰면서 같은 방향으로 긴 띠가 생겼다. 물받이 주변 외벽과 다른 재질의 샘플링을 분리했다. 유리 안쪽의 블라인드와 커튼 주름, 지붕 슬레이트 줄눈은 설계 요소로 남겼다.
[줄무늬 조정 전](_qa/glass_london_apex_side.png) · [조정 후](_qa/sun12_apex_side.png)

보도 원본에 있는 4×4 줄눈은 보도블록 안쪽만 샘플링해 제외했다. 셰이더의 엇갈린 줄눈만 남기고 돌의 색상 편차를 줄였다. 도로의 긴 타이어 자국은 불규칙하게 끊었다. [보도 변경 전](_qa/glass_finish_street.png) · [변경 후 같은 빛](_qa/patina_street.png)

## 자연광 검토
기존 볼류메트릭 안개는 실행 로그에서 켜져 있었으며 밀도는 0.00068이었다. 기존 조명에서 전역 밀도를 0.004까지 올린 결과 전체 화면이 탁해졌다. 따뜻한 하늘 수평선, 정면에서 비추던 태양과 물기 반사 방향이 겹쳐 벽과 도로가 평평해 보였다.
- [안개 끔](_qa/tone10_no_fog_0.png) · [기존](_qa/tone10_current_0.png) · [짙은 안개](_qa/tone10_dense_0.png) · [정반사 과다](_qa/range10_cross_0.png) · [최종](_qa/sun12_play.png)
- 낮에는 [Godot PhysicalSkyMaterial](https://docs.godotengine.org/en/stable/classes/class_physicalskymaterial.html)로 태양 방향에 따라 하늘 복사광을 계산한다. 하늘빛에 차가운 환경광을 혼합하고 따뜻한 측후방 햇빛과 화면 공간 간접광을 사용한다. 광량은 게임 화면에서 조정한 값이다.
- [안개](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html) 전역 밀도를 0.00047로 줄이고 높이 9m의 국부 안개를 거리에 배치했다. 지붕 금속과 슬레이트, 젖은 노면의 과도한 반사를 줄였다. [반사 조정 전](_qa/city11_market.png) · [조정 후](_qa/city12_market.png)
- 런타임 비교는 [조명 변경 직전 파일](Borough_Source/p10_sky) 기준이다. 조명 비교용 스크립트는 당시 설정에서 촬영했다. 현재 설정의 검증은 [상가](tests/pot_view.gd)와 [시장](tests/borough_view.gd)을 사용한다.

## 검증
Godot 4.8 Forward+ Vulkan, RTX 3060, 1920×1080. 수직동기와 오디오를 끄고 군중 없이 측정했다. 측정 시 다른 GPU 작업을 통제하지 못했다. 하위 1%는 가장 오래 걸린 1%의 프레임 시간 평균을 FPS로 환산했다. 성능 최적화 완료 판정이 아니다.


|장면|프레임|평균 FPS|하위 1% FPS|렌더 CPU ms|렌더 GPU ms|물리 ms|드로 콜|최장 ms|16.67 ms 초과|
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
|상가 근접|169|69.50|57.25|0.775|14.24|0.862|336|17.54|4|
|시장 게임 시점|326|67.16|58.37|0.995|14.78|2.482|453|17.48|6|

엔진 집계 최대 비디오 메모리 1328.6 MiB. [상가 로그](_qa/sun12.txt) · [시장 로그](_qa/city12.txt) · [상가 CSV](_qa/sun12_street.csv) · [시장 1](_qa/city12_0.csv) · [시장 2](_qa/city12_1.csv)
두 검사 실패 0. 낮→밤→낮 하늘 전환, 상가 창가 조명, 가림 복원과 굴뚝 원주 노멀을 확인했다. 초기 중간판 측정 중 GPU 사용률 100%가 관측됐고 한 차례 상가가 1.85 FPS까지 하락했다. 정확한 원인은 확인되지 않았다. 재실행에서 회복됐으나 고정 60 FPS는 보장하지 않는다. 파괴 기능의 추가 개발 및 변경 이후 파괴 부하 검증은 보류했다.
[플레이 시작](Play_Borough.cmd) · N 키로 낮과 밤을 전환한다.
