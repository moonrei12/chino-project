# London Tank Lab v19.1 · 노면별 접지력 보정

[파손과 탄착 연출 2종 · Q 임시 하각 · 차체 먼지](_qa/variants/README_KO.md) · [신규와 기존 동시 비교](_qa/variants/Impact_AB.mp4)

[실시간 도로 파손과 주행 시험](_qa/road_deform/README_KO.md) · [게임 녹화](_qa/road_deform/Drive.mp4) · U 전방 차도 파손 · R 초기화

[좀비 간격과 차체 하부 먼지 · 최신 비교 화면과 성능 검사](_qa/spacing/README_KO.md)

[밀집 군중·차량과 외벽 파손·프레임 검사](_qa/dust_fan/README_KO.md) · [소품 76종 반응표](_qa/dust_fan/Objects_KO.md)

K 1,200마리 · Shift+K 840마리 · L 군중 저항 전환 · J 기존 600마리 · R 일반 모드

[발사 동작·먼지·음향 검사](_qa/recoil/README_KO.md) · [음향 포함 게임 영상](_qa/recoil/Street_Action.mp4)

[발사와 착탄의 연기·먼지 수정판](_qa/launch/README_KO.md) · [비교 영상](_qa/launch/Compare.mp4) · [다섯 시점 녹화](_qa/launch/Launch_Impact.mp4)

[발사·폭발 연출과 거리 소품, 가림 및 화면 정렬](_qa/EFFECTS_KO.md) · [12초 게임 녹화](_qa/Street_FX.mp4)

[외벽 3 m와 물체에 밀리는 군중](_qa/IMPACTS_KO.md) · [게임 녹화](_qa/impacts.mp4) · F9 일반 외벽, Shift+F9 고속 외벽, Shift+J 버스, Shift+H 바리케이드. 코스를 고른 뒤 W로 전진한다.

[기본 실행 · 600마리 돌파와 50~60마리 보충, 궤도음, 건물 가림 검증](_qa/ROAD600_KO.md) · J로 재시작, T로 보충 전환, M으로 음소거, R로 일반 코스 복귀.

[차량 5종의 접촉·압착·폭파 시험](VEHICLES_KO.md) · [19초 비교 영상](_qa/fleet_ko.mp4) · 숫자 9는 차종, 0은 진입 방향을 바꾼다.

[현재 급제동 결과와 실측 화면](_qa/BRAKING_KO.md) · 7번 젖은 아스팔트와 8번 마른 아스팔트에서 B를 눌러 36km/h 시험을 비교한다.

[이전 보정 전후 주행 영상](_qa/grip_ko.mp4) · [검증 기록](RESULTS_KO.md) · [공통 속성](common.tres) · [소품표](PROPS_KO.md)

[이전 빗길 주행 보정과 검증](_qa/RAIN_KO.md) · 기본 쿼터뷰에서 7번으로 평지 빗길을 시험한다.

## 조작

[200m 주행·차량 접촉·소품·주행음 시험](_qa/AVENUE_KO.md) · [소리 포함 영상](_qa/avenue_game.mp4) · Shift+R은 직선 주행, G는 승용차, Shift+G는 버스 코스다. 휠로 모델의 상하 자세를 바꾸고 휠 클릭으로 중립에 복귀한다.

[건물 가림·바리케이드 접촉·동축 기관총 시험](_qa/DIVIDER_KO.md) · [비교 영상](_qa/divider_ko.mp4) · Shift+H 후 W로 바리케이드 접촉을 재현한다. 우클릭으로 동축 기관총을 사용하며 누르고 있으면 연사한다.

키보드 윗줄의 숫자키를 누르고 W를 유지한다. 저장된 구도가 없으면 쿼터뷰 탑다운으로 시작한다. C로 카메라 설정을 열고 닫는다. F3로 진단 표시를 켜거나 끈다. 같은 키를 다시 누르면 초기화된다. R은 일반 도로, H는 군중 돌파로 돌아간다.

| 키 | 코스 | 확인할 내용 |
|---|---|---|
| 1 | 젖은 콘크리트 횡경사 | 직진하고 Space로 제동한다. 출발과 정지 중에 옆으로 쓸려 내려가지 않는다. |
| 6 | 마른 콘크리트 횡경사 | 1번과 같은 경사에서 비교한다. 두 코스 모두 W를 누르기 전까지 출발 자세를 유지한다. |
| 7 / 8 | 젖은 평지 / 마른 평지 | B로 같은 위치에서 36km/h 급제동 시험을 시작한다. 직접 주행할 때도 Space를 정지할 때까지 누르면 거리와 시간이 남는다. |
| 2 | 왼쪽만 젖은 아스팔트 | 접지 한계에 도달하지 않는 직진에서는 미끄러지거나 방향이 틀어지지 않는다. |
| 3 | 1.55m 단차 낙하 | 착지 후 자세가 안정되면 주행이 복구된다. |
| 4 | 한쪽 지지 상실 | 전복 후 4 또는 R로 초기화한다. |
| 5 | 하부 걸림 | 차체가 걸린 후 궤도가 헛돈다. 5 또는 R로 초기화한다. |

1·2·6·7·8번 진단 화면에서 GRIP L과 R은 좌우 궤도에 걸친 노면의 유효 접지계수다. 1·2·6번에서 SIDE는 차체 기준 횡속도다. 3·4·5번의 L과 R은 추정 하중 비율이고 IMPACT는 착지 중 한 틱의 수직 속도 변화다.

## 설정

[공통 기본값](scripts/common.gd)의 Track Grade 항목에서 조정한다. 마찰계수는 무차원이다. Space 급제동 요청 한도는 Brake Force 260000 N, 상승률은 Brake Rate 780000 N/s다. Lift Off Force는 가속 해제 시 구동계 감속력의 상한이며 기본값은 124000 N이다. 일반 장면에서도 북서쪽 공사용 경사판 앞 왼쪽의 젖은 도로와 보도에 적용된다.

| 속성 | 값 | 적용 |
|---|---:|---|
| Asphalt Grip | 0.50 | 마른 아스팔트 |
| Wet Grip | 0.44 | 젖은 아스팔트 |
| Concrete Grip | 0.50 | 마른 콘크리트 횡경사 시험판 |
| Track Grip | 0.60 | 일반 등판 및 단차 시험판 |
| Wet Concrete Grip | 0.48 | 젖은 콘크리트 시험판 |
| Paving Grip | 0.52 | 포장 보도 |
| Slide Ratio | 0.85 | 횡방향 미끄러짐이 발생한 뒤 적용하는 접지계수 비율 |

[좌우 접지 계산](scripts/balance.gd)은 노면과 하중으로 가용 마찰력을 구한다. 횡방향 힘과 전후 구동·제동을 같은 물리 틱에 처리한다. 젖은 노면에 쓰였던 0.15는 자동 시험의 극저마찰 대조군으로만 남겼다. 실제 차량의 실측 제원으로 검증하지 않은 게임 값이다.

## 턱과 경사로 직접 시험하기

W로 출발한다. C로 카메라 설정을 연다. 각 코스 키를 다시 누르면 초기 상태로 돌아간다. F3로 진단 화면을 켠다. PITCH는 차체의 앞뒤 기울기, LIFT는 차체 모델 기준점의 상승량이다. 화면의 km/h는 도로 평면에 투영한 이동 속도다.

| 키 | 장면 | 확인할 동작 |
|---|---|---|
| Shift + F4 | 옆으로 누운 방호벽 | 낮은 쪽을 타고 올라갔다 내려온다. 더 전진하면 기둥에 닿는다. |
| F1 | 높이 0.46m 단차 | W로 턱을 넘는다. 한쪽만 걸치면 차체가 좌우로 기운다. |
| Shift + F1 | 높이 0.90m 단차 | 앞에서 멈춘다. S로 빠져나온다. |
| F2 | 20° 경사 | 중간에 Space로 제동한다. W와 Space를 모두 놓으면 뒤로 밀린다. |
| Shift + F2 | 37° 경사 | 기본 출발점에서 W를 유지한다. 정상 근처에서 힘이 모자라 후퇴한다. |
| R | 일반 도로 | 북서쪽 차로의 X −5.1m, Z −30m 부근에 높이 0.39m인 공사용 경사판이 있다. |

[궤도 처리](scripts/track_grade.gd)는 게임 메시의 앞뒤 바퀴 중심과 궤도 외곽을 읽는다. [메시 측정](tests/track_scan.gd)에서 얻은 하단 윤곽을 함께 사용한다. 모델을 교체하면 하단 윤곽과 접지점을 다시 확인한다. 공통 설정의 Track Grade에서 Track Grip과 Climb Force를 조정한다. 마른 시험판의 접지계수 0.60과 저속 구동력 상한 270kN, 기존 질량 50t은 게임 조정값이다.

주행 가능한 판은 add_deck으로 등록한다. 표면과 충돌체를 동일한 치수에서 만든다. 움직이거나 선 채로 있는 방호벽은 밀기 규칙을 유지한다. 옆으로 누워 정지한 경우 낮은 면에서 궤도가 겹칠 때만 일시적으로 지지면으로 사용한다. 고정 기둥, 건물 코어, 버스는 타고 오르지 않는다. 작은 소품과 조각은 기존 무감속 규칙을 유지한다. 높은 판 위에서 하차는 제한한다.

## 기존 콘크리트 시험

- F4에서 W로 정면을 밀어본다. 방호벽이 밀리는 중 Space로 제동하면 차체와 방호벽이 서로 다른 시점에 멈춘다. 계속 전진해 방호벽이 뒤쪽 기둥에 끼면 밀기가 멈춘다. S로 빠져나온다.
- F4를 다시 누르면 초기화된다. 모서리에 걸치면 회전·기울기와 바닥 접촉이 달라진다. 충격이 충분히 크면 파손된다.
- 일반 도로의 경광등 달린 콘크리트 차단대 7개도 같은 접촉 계산을 사용한다. 보행자 울타리는 별도의 경량 소품이다.
- F6의 30개는 주행 방해가 없어야 하는 시험 전용 경량 소품이다. 실제 도로형을 시험하려면 일반 장면이나 F4를 이용한다. 북쪽 차단대 4개를 중앙 통로 양쪽으로 옮겨 군중 돌파와 경량 시험 경로를 구분했다.

## 공통 값

Godot에서 common.tres를 선택한다. Hull Contact와 Concrete를 펼치고 값을 저장한 뒤 장면을 다시 연다. [기본값](scripts/common.gd)과 [Jolt 접촉 처리](scripts/concrete.gd)를 참고한다.

| 속성 | 기본 | 용도 |
|---|---:|---|
| Mass Kg | 50,000 | 게임 차체 가속과 콘크리트 접촉용 강체가 공유하는 질량 |
| Divider Mass | 4,000 | F4 이동식 방호벽 질량 |
| Street Divider Mass | 2,900 | 도로용 콘크리트 차단대 질량 |
| Divider Static | 0.84 | 정지에 가까운 상태에서 쓰는 마찰 계수 |
| Divider Friction | 0.70 | 미끄러지는 상태에서 쓰는 마찰 계수 |
| Divider Crack KJ / Break KJ | 13 / 125 | 게임 내 누적 손상 한 단계와 두 단계의 기준 |
| Rubble Limit | 60 | 미리 만들어 재사용하는 콘크리트 파편 수 |

게임 조정용 기본값이다. 질량은 모델의 크기에 따라 차등을 뒀다. 마찰은 현재 속도 구간에서 물리 재질을 전환하는 근사다. 실제 재료 시험값이나 실차 제원으로 검증하지 않았다.

## 바로 시험하기

| 키 | 관찰할 반응 |
|---|---|
| F4 | 콘크리트 코스. W로 출발한다. 접촉 강도에 따라 밀림, 회전, 균열과 파괴를 확인한다. 그 뒤에 있는 기둥은 표면이 깨져도 길을 막는다. |
| F5 | 재질 코스. 도로 양쪽의 나무 상자와 택배 상자에 불이 붙은 상태로 시작한다. W로 지나며 나무 잔해, 납작한 골판지, 깨진 병과 화분을 확인한다. N으로 주야간을 전환하고 C로 카메라를 조절한다. |
| F6 | 차단대 30개 자동 통과. R을 누르고 Z로 군중을 끈 뒤 비교할 수 있다. |
| F7 / Shift + F7 | 승용차 편측·정면 압착 |
| F8 / Shift + F8 | 버스 측면·정면 접촉 |
| F9 / F10 | 외벽 파괴 / 가로수 넘어짐 |
| R / H | 일반 장면 / 군중 장면 재시작 |
| W·S / A·D / Space | 전후진 / 선회 / 제동 |
| F / C / M / F3 / F11 | 승하차 / 시점 / 음소거 / 진단 / 전체 화면 |

실내는 R로 일반 장면을 연 뒤 시장 건물의 출입구 앞에서 F로 내리고 진입한다. 전차 통행 제한은 유지했다. 화재가 난 소품이나 파손 상태는 현재 장면에서 유지된다. 장면을 다시 열면 초기화된다.

## 조정 위치

- [소품 카탈로그](scripts/prop_catalog.json)의 items에서 모델 ID와 재질을 연결한다. materials에서 hp는 내구도 또는 구조물 손상 단계, burn은 연소 초, ratio는 압착 시 남는 높이 비율, mode는 파손 동작이다. 추가 제작 후보는 아직 모델과 배치를 만들지 않았다.
- [공통 설정](common.tres)의 Prop Fire에서 연소 수 32, 불꽃 수 12, 소품 광원 수 2, 이웃 전파 여부를 바꾼다. 장면을 다시 열어 적용한다. [공통 기본값](scripts/common.gd)의 Damage 그룹은 나무·금속 기둥·울타리와 전차의 체력을 담당한다. 순간 폭발용 광원 6개와 소품용 광원은 따로 관리한다.
- [재질 반응](scripts/prop_reactions.gd)은 화염 표시, 연소, 그을림, 파쇄를 관리한다. [소품 모델](scripts/prop_models.gd)은 상점·거리 배치를 만든다. [콘크리트](scripts/concrete.gd)는 방호벽과 기둥 손상을 처리한다. 건물 외벽과 내부 코어는 기존 [장면 제어](scripts/main.gd)에서 구분한다. 차량은 [차종 설정](scripts/vehicles.json)을 유지한다.
- 소품은 시각 연출과 환경 내구도를 담당한다. 작은 상자에 붙은 불에서 전차 체력 피해가 별도로 누적되지는 않는다. 기존 차량 화재 피해는 유지한다. 실내 선반 상품은 구역 단위로 사라지며 철제 선반은 남는다.

## 자동 검사

프로젝트 루트에서 실행한다. 성능 측정은 다른 게임 창과 동시에 돌리지 않는다.

```powershell
$godot = 'D:\work space\Godot_v4.8\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path . --fixed-fps 60 --script res://tests/run.gd -- logic test courses bench wave stress
& $godot --path . --resolution 1920x1080 --disable-vsync --audio-driver Dummy --fixed-fps 60 --script res://tests/concrete_check.gd
& $godot --headless --path . --fixed-fps 60 --script res://tests/load_check.gd
& $godot --path . --resolution 1920x1080 --disable-vsync --audio-driver Dummy --script res://tests/road_response.gd
& $godot --path . --resolution 1920x1080 --disable-vsync --audio-driver Dummy --script res://tests/run.gd -- drive bench wave view test stress
& $godot --headless --path . --fixed-fps 60 --script res://tests/grade_check.gd
& $godot --headless --path . --fixed-fps 60 --script res://tests/grade_edges.gd
& $godot --headless --path . --fixed-fps 60 --script res://tests/grade_tipped.gd
& $godot --path . --resolution 1920x1080 --disable-vsync --audio-driver Dummy --script res://tests/grade_perf.gd
& $godot --headless --path . --fixed-fps 60 --script res://tests/balance_check.gd
& $godot --headless --path . --fixed-fps 60 --script res://tests/balance_controls.gd
& $godot --path . --resolution 1920x1080 --disable-vsync --audio-driver Dummy --script res://tests/balance_perf.gd
& $godot --headless --path . --fixed-fps 60 --script res://tests/grip_compare.gd -- post
& $godot --headless --path . --fixed-fps 60 --script res://tests/grip_recovery.gd
python tests/summarize.py
```


## 좀비 피격과 부분 래그돌

[구현 범위와 Godot 측정 결과](_qa/FALL_KO.md) · [게임 및 슬로모션 영상](_qa/fall_ko.mp4)


## 고정 쿼터뷰와 연속 군중 모드

H로 밀집 주행을 재시작하고 T로 연속 보충을 켜거나 끈다. C로 카메라 설정을 연다. [구현과 측정](_qa/STREET_KO.md) · [소품별 질량과 반응](_qa/STREET_ITEMS_KO.md) · [주행 영상](_qa/street_ko.mp4)

## 플레이 화면에서 카메라 조정

- C 또는 오른쪽 위 카메라 버튼으로 열고 닫는다. Esc로 닫아도 구도가 유지된다.
- 카메라 높이, 화각, 내려다보는 각도, 좌우 회전, 좌우·앞뒤 이동이 즉시 반영된다. 기본값, 탑다운, 근접, 광각 프리셋을 제공한다.
- 창을 연 상태에서 Ctrl+S 또는 저장을 누르면 user://camera_view.cfg에 기록한다. 다음 실행이나 H·R로 장면을 다시 시작할 때 저장한 구도를 읽는다. 저장값 복원은 마지막 저장값을 다시 적용한다. 최초 구도로 되돌리려면 기본값을 누른 뒤 저장한다.
- 근접 입력 규칙을 변경했다. 포구에 고체가 직접 닿아 있을 때만 차단 표시가 나온다. 주변의 차량과 벽은 첫 이동 구간부터 충돌 검사에 포함한다. 기존 좀비 근접 사각과 피해 설정은 그대로다.
- [카메라 설정 화면](_qa/panel_saved.png) · [접촉 상태](_qa/gap_contact.png) · [간격이 있는 상태](_qa/gap_open.png) · [실행 검증](_qa/VIEW_KO.md)

## 건물 전용 가림 처리

- 건물 본체, 지붕, 외벽 및 파손된 외벽 부분만 카메라 가림 처리에 포함한다. 차량·수목·거리 시설물의 원래 재질과 파손 효과는 유지한다. 큰 차량이나 나무가 시야를 가릴 수 있다.
- Godot 4.8 Forward+에서 실제 배치된 건물 34개 그룹만 등록됐고 일반 소품 219개는 모두 제외됐다. 버스의 시각 요소 15개가 재질을 유지했다. 건물 가림, 충돌체 유지 및 시야를 벗어난 후 복원 검사를 통과했다. [전후 비교](_qa/roof_comparison.png) · [검사 기록](_qa/buildings_only_gpu.txt)
- RTX 3060, i5-10400F, 1920×1080, VSync 끔, 기존 게임 창도 열린 상태에서 F6 소형 장애물 두 시험 모두 30/30을 통과했다. 군중을 켜면 평균 143.59 FPS, 1% 하위 62.52 FPS, 렌더 CPU 1.65ms, GPU 4.44ms였다. 끄면 평균 163.05 FPS, 1% 하위 71.23 FPS, 렌더 CPU 1.59ms, GPU 4.24ms였다. [측정 기록](_qa/buildings_bench.txt)
