# P07 · 중앙 지붕과 커튼, 주변 상가와 시장

독립판 Borough_Fork_P01에서 작업했다. [모서리에서 시작](Play_Window.cmd) · [일반 플레이](Play_Borough.cmd) · [실제 게임 카메라](_qa/street_roof_play.png)

## 제작과 변경 범위

- [지붕 이전](_qa/roof_off_roof.png) · [현재](_qa/roof_final_roof.png) · [굴뚝](_qa/roof_final_stack.png). 건물 좌표로 구운 RoofAge 마스크 한 장에 때, 물자국, 먼지와 접촉 음영을 담았다. 기존 슬레이트, 벽돌, 석재 노멀과 AO를 유지했다. 굴뚝 내부와 테두리, 그을음, 금속 방수판을 만들었다. 낙엽은 처마, 채광창, 굴뚝 밑에 모아 하나의 메시로 묶었다. 별도 충돌체는 없다. 중앙동은 43개에서 44개 메시, 82,591개에서 89,611개 삼각형으로 늘었다. [Blender 원본](Borough_Source/Borough_Apex.blend)과 [마스크 생성기](Borough_Source/roof_age.py), [모델 생성기](Borough_Source/apex.py)를 함께 보관했다.
- [커튼 동작 영상](_qa/hem_final.mp4) · [발사 효과](_qa/hemfinal_launch.png) · [폭발 효과](_qa/hemfinal_impact.png) · [검사 기록](_qa/hem_final.txt). 중앙동 2층 깨진 창의 실제 커튼 메시가 대상이다. 기존 바닥 종이와 폭발 효과의 수평 범위를 사용한다. 상단은 고정하고 자락에 거리와 방향에 따른 흔들림을 더한 후 1.7초에 걸쳐 평소 바람으로 돌아간다. 동시 반응은 네 건으로 제한한다. 시험은 게임의 효과 이벤트를 직접 호출했다. 영상에서는 자락이 보이도록 먼지 효과만 숨겼다. 범위 밖, 경계 부근, 근접, 연속, 비활성화 검사를 통과했다.
- [시장 전](_qa/arcade_off_canopy.png) · [시장 후](_qa/arcade_v2_canopy.png) · [철골 아치](_qa/arcade_v2_iron.png) · [상가](_qa/arcade_v2_row.png) · [진열장](_qa/arcade_v2_shopfront.png). 기존 상가 31개 배치에 6종 모듈을 재사용했다. 넓은 도로 끝 두 동에는 모듈 두 개씩 사용했다. 시장 천창, 철골, 상품 매대와 조명, 중앙 후면동도 교체했다. [Blender 원본](Borough_Source/Borough_Rows.blend) · [생성 코드](Borough_Source/rows.py) · [간판과 진열장](Borough_Source/signs.ps1). 외부 에셋과 플러그인은 추가하지 않았다. 실내 상품은 대부분 텍스처다. 주변 건물은 기존 고정 충돌체를 사용하고 중앙동의 구간별 파손과 실내 진입을 추가하지 않았다. 시장 지붕은 반사를 표현하는 불투명 재질이다. 교차로 양쪽의 맞물린 건물, 도로 끝 차단물, 더미 차량은 후속 미술 검수 대상이다.
- [창틀 비교 기록](_qa/sash_check.txt)에서 중앙동 목재 그룹 10,023픽셀의 표시 밝기 평균은 [기존](_qa/sash_current.png) 153.8, [자체 발광 제거](_qa/sash_no_glow.png) 135.6, [추가로 선형 도색값 75%](_qa/sash_paint.png) 119.9였다. 창살 외 목재도 포함한 0~255 기준이다. 이 비교는 배경 교체 전 렌더이며 중앙동 목재 설정은 유지했다.

## 실행 및 성능

Godot 4.8 Forward+ Vulkan, i5-10400F, RTX 3060, 1920×1080. 저장된 높이 32, 화각 34.5°, 기울기 47°, 방위 12.5°. 아래 수치는 군중, 수직동기, 오디오를 제외한 짧은 자동 실행이다. 1% low는 가장 긴 1%의 프레임 시간 평균에서 계산했다. 물리 시간은 엔진의 표본값이다.

| 구간 | 프레임 | 평균 FPS | 1% low FPS | 렌더 CPU ms | GPU ms | 물리 ms | 평균 드로 콜 |
|---|---:|---:|---:|---:|---:|---:|---:|
| [중앙동](_qa/roof_final_0.csv) [2회차](_qa/roof_final_1.csv) | 518 |104.06|80.11|0.83|9.53|2.92|384|
| [시장 교체 전](_qa/arcade_off_0.csv) [2회차](_qa/arcade_off_1.csv) |648|133.55|96.23|0.85|7.38|2.94|364|
| [시장 교체 후](_qa/arcade_v2_0.csv) [2회차](_qa/arcade_v2_1.csv) |439|90.50|70.01|0.84|10.94|2.88|343|
| [도로 7곳과 외벽 4구간 파손](_qa/street_roof_rush.csv) |445|99.12|45.06|0.97|9.87|10.72|483|

시장 시점의 GPU 시간은 교체 전보다 3.56ms 길었다. 드로 콜은 21회 줄었다. 실행 간 변동이 있어 개별 효과의 비용을 분리한 수치는 아니다. 파손 시험에서 16.67ms를 넘긴 프레임은 7개, 최장 27.98ms다. [도로 표면과 실제 충돌 높이](_qa/street_roof.txt)는 최대 차이 0.000014m 이내였다.

[양방향 주행과 후진](_qa/rowdrive.txt), [저속 접촉](_qa/roof_low.txt)은 헤드리스 자동 시험이다. [가림과 복원](_qa/arcade_v2.txt), [중앙동 파손 상태 유지](_qa/roof_fade.txt)는 실제 렌더러에서 재검사했다. 수동 주행, 600명 군중, 야간 장시간 부하를 이번에 재검증하지 않았다. 변경 전 사본은 Borough_Source/before_roof 및 Borough_Source/before_arcade에 있다.
