# CREW-006 하차 승무원 이동

## 시험 씬에서 확인하기

Godot 4.8에서 `Game/project.godot`를 열고 [crew_locomotion_test.tscn](../Game/scenes/test/crew_locomotion_test.tscn)을 F6으로 실행한다. 메인 씬과 같은 Jolt 물리와 탑다운 카메라를 쓴다. 격자 한 칸은 1 m다.

- WASD로 달린다. Ctrl을 누르면 걷고 Shift를 누르면 전력질주한다. 우클릭하면 그 지점으로 이동한다. 키를 누르면 클릭 명령이 취소된다. 휠은 확대·축소, Tab은 분대와 전차 모드 전환이다. 이동 입력은 분대 모드에서 받는다.
- Shift+W로 가속한 뒤 D로 바꾸면 넓은 호를 그린다. 다시 직진한 뒤 정반대 키를 누르면 앞으로 조금 더 나아가 멈추고, 발을 딛고 돈 뒤 재출발한다. 걷기로 같은 동작을 비교한다.
- 오른쪽 청록색 경사로는 아래에서 위로 올라간다. 상단 발판 끝에는 20 cm 단차가 있다. 출발 지점에서 왼쪽으로 5 m 이동해 주황색 벽을 향해 W로 달리면 비틀거린다. 같은 자리에서 Shift+W로 전력질주하면 넘어짐 상태로 바뀐다. 걸어서 부딪히면 멈추기만 한다.
- 패널은 보행 명령과 회전 단계, 실제 접지 속도, 각속도, 앞뒤·좌우 기울기, 재생 배율, 네 클립 가중치, 발 미끄러짐 추정치와 예상 제동 거리를 표시한다. `Foot slide`는 낮은 쪽 발목이 연속 두 틱 동안 접지 높이 이내일 때 월드 XZ 이동 거리를 시간으로 나눈 값이다. 비접지와 발 교대 순간은 0으로 표시한다.

### 물리 반응 시험

왼쪽 패널의 버튼 또는 아래 키를 쓴다. **C**로 근접 카메라를 켜고 W를 누른 채 H를 눌러 상체와 보폭을 비교한다. K를 누르면 카메라가 골반을 따라가고 계기판에 골반 속도와 높이가 나온다. 탑다운 시점은 다시 C로 돌아간다.

| 키 | 동작 | 확인할 점 |
|---|---|---|
| B | 왼쪽에서 폭발 | 확장하는 원이 반경을 표시한다. 오른쪽으로 밀린 뒤 조작권이 돌아온다. |
| F | 옆으로 밀기 | `Drift`는 줄어들고 `Control`은 100%까지 올라간다. 정지 중에는 발을 구르지 않는다. |
| H | 가슴 피격 | `Rig`가 68%에서 0%로 줄어드는 동안 하체는 계속 달린다. |
| V | 상자 돌진 | 옆에서 따라오는 주황색 상자가 닿으면 상자는 느려지고 승무원이 밀린다. 평지에서 확인한다. |
| K / R | 사망 / 씬 초기화 | H 직후 K를 눌러 부분 물리에서 전신 물리로 넘어가는 경우도 확인한다. R로 재시작한다. |
| I / L / T | 부상 / 짐 / 지형 | 부상·짐은 각각 켜고 끈다. 지형은 평지 → 잔해 → 물 순서로 바뀐다. 시험 씬에서는 직접 효과 문맥을 바꾼다. |

## 방향 전환과 제동

[물리 모델](../Game/systems/crew/locomotion_model.gd)은 노드와 입력 장치에 접근하지 않는다. `step(direction, request, delta, normal)`은 월드 XZ 방향, 보행 종류, 초 단위 경과 시간, 선택적 바닥 법선을 받는다. -Z가 전방이고 +Y축을 기준으로 좌회전이 양수다. 모델 각도는 rad, JSON과 계기판은 도 단위다.

1. 현재 속도에서 허용할 선회율을 정지·걷기·달리기·전력질주의 네 점 사이에서 선형 보간한다. 각가속도 한계는 최대 선회율을 `turn_ramp_s`로 나눈 값이다. 목표 방향까지 남은 각도가 θ일 때 `|ω| ≤ √(2α|θ|)`로 회전을 줄여 목표를 지나치지 않게 한다. 반경은 `v / |ω|`이므로 전력질주할수록 커진다.
2. `MOVE`에서 125° 이상 꺾으면 `BRAKE`에 들어간다. 기존 보행의 감속도로 속도를 0까지 줄인다. 도중에 입력이 다시 정면 가까이 돌아오면 제동을 취소한다. 0에서 `PIVOT`으로 전환해 제자리 회전을 끝낸 뒤 가속한다. 정지 상태에서도 목표 각도가 65° 이상이면 먼저 돈다.
3. 키를 떼면 마지막 보행의 감속도를 쓴다. 평지에서 예상 정지 거리는 `v² / (2a)`다. 기본 전력질주 5.8 m/s에서 약 1.87 m다. 경사면에서는 전진 벡터를 바닥에 투영하고 정규화한 뒤 그 Y 성분을 사용한다. 오르막에서 목표 속도가 낮아지고 내리막에서는 조금 높아진다.
4. 한 틱을 최대 1/240초인 구간으로 나누고 각 구간의 시작·끝 속도로 사다리꼴 적분한다. `velocity`는 마지막 순간의 속도, `displacement`는 틱 전체 변위다. [CharacterBody3D](../Game/systems/crew/crew_locomotion.gd)는 변위를 틱 시간으로 나눈 값과 수직 중력을 `move_and_slide()`에 전달한다. 접지를 놓친 모서리에서는 마지막 접지 높이의 스냅 범위 안에 걸을 수 있는 바닥이 있을 때만 재접지를 시도한다.

## 외력, 접촉과 조작 회복

[CrewImpactModel](../Game/systems/crew/crew_impact_model.gd)은 월드 XZ 외력 속도, 조작권과 충돌 상태를 관리한다. 보행의 `phase`와 충돌의 `impact.state`는 독립적이다.

- `actor.apply_impulse(dir_force, source)`는 방향과 크기를 포함한 월드 충격량(N·s)을 받아 질량으로 나눈다. `actor.apply_knockback(delta_v, source)`는 속도 변화(m/s)를 직접 받는다. `source`는 `StringName`이고 마지막 출처는 `model.impact.source`에 남는다. 위쪽 충격에는 기존 중력과 착지 처리가 적용된다.
- `model.speed`는 자력 이동 속도, `model.velocity`는 외력을 합친 수평 속도다. 접지하는 동안 외력 속도 크기를 초당 9.5 m/s씩 0까지 줄인다. 합산 수평 외력 상한은 8 m/s다. 매 적분 구간에서 누적한 외력 변위 `drift`를 전체 `displacement`에 포함하고 보폭 산정에서는 제외한다.
- 속도 변화가 3.5 m/s 이상이면 조작권이 0이 된다. 더 약한 충격은 비례해서 회복 시작점을 정한다. 회복 진행률을 0.38초에 걸쳐 1까지 올리고 `smoothstep`으로 가감속과 선회 한도를 복원한다. 작은 연속 접촉이 강한 충격의 회복을 앞당기지 않는다.
- 장애물 진입 속도는 `-v · n`이다. `move_and_slide()` 직전의 속도와 실제 충돌 법선을 쓰고 바닥·천장·동료는 제외한다. 2.8 m/s 이상이면 `STUMBLE`로 0.26초간 입력을 막고 속도를 25% 남긴다. 5.1 m/s 이상이면 `KNOCKDOWN`으로 0.95초간 멈춘다. 상태 중 충돌 방향에 따라 척추를 앞뒤·좌우로 기울인다. 더 큰 반응으로 바뀌는 경우 외에는 같은 상태를 중복 발행하지 않는다. 잠금이 끝난 뒤에도 조작권은 서서히 돌아온다.
- 시험 장교의 `Contacts`는 몸 캡슐보다 0.35 m 큰 `ShapeCast3D`다. 근처 물체 중 다음 물리 틱 내에 닿을 것만 고른다. 먼저 이동한 캐릭터가 충돌로 정지한 경우 직전 틱의 접근 속도를 사용한다. 상대가 나를 향해 올 때만 법선 접근 속도에 `상대 질량 / (상대 질량 + 내 질량)`을 곱한다. 강체에는 실제 전달한 충격량을 반대로 가한다. 전차는 공개 `tank_id`의 데이터 질량, 일반 캐릭터는 공개 `mass_kg` 또는 기본 승무원 질량을 쓴다. 동료끼리는 전달량을 46%로 줄이고 각각의 본체 캡슐로 겹침을 막는다.

## 피격과 사망

[CrewRagdoll](../Game/systems/crew/crew_ragdoll.gd)은 장교 인스턴스를 초기화할 때 `Skeleton3D`의 자세 보정과 포니테일 사이에 들어가는 `PhysicalBoneSimulator3D`다. `ragdoll.parts`에서 골반·척추·가슴·위가슴·머리와 양쪽 팔·다리·손·발에 총 17개 물리 본을 만든다. v06 메시 높이는 1.68 m다. 본 사이 거리와 해당 본의 스킨 가중치가 가장 큰 정점들의 본 로컬 분포를 참고해 +Y축 캡슐 높이와 반경을 정했다. 손목과 발목까지 원뿔 관절로 연결한다. 기본 질량 합은 70 kg이다.

- 상체 피격 시 지정한 본과 그 아래 본만 시뮬레이션한다. 생략·미등록·하체 본은 `UpperChest`로 대체한다. 선택한 본에 추가 충격을 가하고, 감쇠 진동의 첫 반주기에 맞춰 0.45초 동안 물리 혼합 비율을 0으로 낮춘 다음 시뮬레이션을 끈다. 같은 부위를 다시 맞으면 충격을 더하고 시간을 새로 센다.
- 살아 있을 때 물리 본의 충돌 레이어와 마스크는 0이다. 사망 시 본체 충돌과 이동, 보행 애니메이션과 자세 보정을 끈다. 모든 물리 본이 기존 본체의 월드 충돌 마스크와 선속도를 이어받으며 중력과 100% 물리 혼합을 적용한다. 물리 본 사이의 자체 충돌은 꺼 둔다.

## 발, 상체와 머리카락

[리그 어댑터](../Game/systems/crew/crew_locomotion_animation.gd)가 `AnimationTree`에 `Gait`(BlendSpace1D) → `Stride`(TimeScale) → 출력을 만든다. 실제 물리 이동의 바닥 접선 속도로 idle·walk·run·sprint를 섞는다. v06은 로컬 +Z를 바라보므로 씬에서 모델만 180° 돌렸다.

- **보폭 맞춤**. 걷기의 첫 왼발 착지를 0.234초로 맞추고 달리기와 전력질주는 0초에서 시작한다. 각 클립을 순환시키며 `SYNC_MODE_CYCLIC_MUTABLE`로 위상을 맞춘다. 단일 클립의 재생 배율은 `ground_speed / clip_speed`다. 섞을 때는 각 클립의 보폭(기준 속도 × 클립 길이)과 길이를 각각 가중 평균한 뒤 나누어 기준 속도를 구한다. 정지 시 idle은 1배속이다.
- **기울기**. 앞뒤 목표는 `atan(a/g)`, 좌우 목표는 `atan(vω/g)`다. 각 축의 배율과 상한을 적용한 뒤 임계 감쇠 스프링의 해로 각도와 각속도를 함께 갱신한다. 정지한 스프링의 초기 오차가 절반이 되는 시간을 반감기로 쓴다. [CrewLean](../Game/systems/crew/crew_lean.gd)은 애니메이션 평가 후 스켈레톤 공간에서 Hips와 Spine에 회전을 나누어 적용한다.
- **발 고정**. 제자리 회전이 시작될 때 더 낮은 발목의 월드 XZ를 저장한다. 매 틱 골반의 위치를 보정해 그 발이 같은 곳에 남게 하고 출발할 때 보정량을 지수적으로 줄인다. 이 보정은 충돌체를 움직이지 않는다.
- **포니테일**. 상체 보정 다음에 `SpringBoneSimulator3D`를 적용한다. v06의 `ponytail_spring_settings.txt`에 따라 부모 Skeleton3D 중심, 모든 회전축, 로컬 +Y 0.092 m 끝 연장, 아래 방향 중력, 세 관절별 설정과 목·가슴·양 어깨의 외부 충돌 캡슐 네 개를 쓴다. 외력은 0에서 시작한다. 몸체의 실제 수평 속도 변화에 반대 방향의 제한된 외력을 더해 가속·제동·선회에 반응한다. 등속 직진 중의 추가 바람은 없다.

## 조정 순서

수치는 [crew_locomotion.json](../Game/data/crew_locomotion.json)의 `crew_locomotion_default`에 있다. [필드와 단위](17_Data_Table/DATA_Schema.md#하차-이동-crew-006)를 참고한다. 디버그 실행 중 JSON을 저장하고 창에 다시 초점을 맞추면 DataDB가 검사 후 설정을 반영한다.

| 보행 | 평지 최고 m/s | 가속 / 감속 m/s² | 최고 속도에서 °/s | 클립 기준 m/s |
|---|---:|---:|---:|---:|
| 걷기 | 1.45 | 4.2 / 5.2 | 320 | 1.355 |
| 달리기 | 3.35 | 6.5 / 7.5 | 185 | 3.12 |
| 전력질주 | 5.8 | 7.8 / 9.0 | 105 | 5.2 (임시) |

1. 평지에서 `max_speed_mps`와 가감속부터 정한다. 발이 밀리면 원본 클립의 접지 속도 `clip_speed_mps`와 착지 시점 `contact_s`를 확인한다.
2. 급회전 범위는 `pivot_deg`, 출발 정렬과 제동 취소는 `start_turn_deg`로 조정한다. 작은 방향 전환이 둔하면 `turn_ramp_s`를 줄인다. 고속 회전 반경을 키우려면 전력질주의 `turn_rate_dps`를 낮춘다.
3. 상체는 `lean`의 축별 배율과 각도 상한을 맞춘 뒤 반감기를 조정한다. 골반 비중이 커지면 발도 더 움직인다. 포니테일은 관절·충돌 위치를 확인한 뒤 `inertia_gain`과 `force_limit`을 조정한다.

## CREW-003 연결

분대 생성 시 이동 이벤트를 먼저 등록하면 이동 노드가 생기기 전에 효과 트리거를 검증할 수 있다. [장교 씬](../Game/scenes/crew/female_officer.tscn)의 시험용 `crew_dummy_01`은 인스턴스를 트리에 넣기 전에 실제 승무원 ID로 바꾼다. 분대가 기존 효과 소유자를 유지하면 하차할 때 특성과 장비가 그대로 적용된다.

```gdscript
CrewLocomotion.register_events(Events.bus)
var actor: CrewLocomotion = preload("res://scenes/crew/female_officer.tscn").instantiate()
actor.crew_id = member_id
add_child(actor)
```

분대 제어기가 매 물리 틱에 다음 경로 지점으로 향하는 월드 방향과 보행을 보낸다. 마지막 지점에서는 제동 거리만큼 일찍 멈춤 명령을 준다.

```gdscript
var direction: Vector3 = waypoint - actor.global_position
direction.y = 0.0
if is_last_point and direction.length() <= actor.model.stopping_distance() + arrival_radius:
	direction = Vector3.ZERO
actor.set_intent(direction, CrewLocomotionModel.Gait.RUN)
```

- `Effects.engine.apply()`로 `move`, `crew_accel`, `crew_turn_rate`의 배율을 구한다. 예를 들어 `{"id":"load","kind":"modifier","key":"move","subtype":"sprint","value":-20}`은 전력질주에만 적용된다. `modifiers_changed`가 오면 해당 승무원의 배율을 다시 계산한다.
- 하차 시 `crew_locomotion_conditions` 출처를 붙이고 노드가 트리를 나갈 때 제거한다. 효과 소유자의 `states`에 `injured`·`loaded`, `location_tags`에 `rubble`·`water`를 넣으면 `conditions`의 최고 속도와 가속도 보정이 다른 효과와 합산된다. 태그 갱신 시 `get_context()`로 기존 배열을 읽고 다른 시스템의 태그도 보존해 `set_context()`에 전달한다.
- 보행 이벤트에 `crew_id`가 있다. `gait_changed`는 `from_gait`와 `gait`를 포함한다. 전력질주 진입·이탈에 `sprint_started`와 `sprint_stopped`를 보낸다. 급회전 제동 시작은 `sharp_turn`(기존 `gait` 포함), 발을 딛는 순간은 `pivot`, 이동을 끝낸 경우는 `stopped`다. 반전 도중 잠깐 멈출 때는 도착으로 처리하지 않는다.
- 시험용 키 입력과 목적지 표시는 시험 씬에만 있다. 분대 경로 탐색, 편대 유지, 승하차와 효과 소유자 제거는 각 시스템에서 관리한다.

### CORE-008 물리 이벤트

| 방향 | 이벤트 | 내용 |
|---|---|---|
| 수신 | `explosion` | 월드 폭심 `position: Vector3`, `radius_m`, 폭심 충격량 `impulse`(숫자, N·s). 모든 하차 승무원이 거리에 따라 선형 감쇠를 적용한다. 반경 밖은 0이며 폭심과 같은 지점은 위로 민다. |
| 수신 | `crew_hit` | `crew_id`, 월드 충격량 `impulse: Vector3`(N·s). 선택 필드 `bone`과 `source`의 기본값은 `UpperChest`와 `shot`이다. |
| 수신 | `crew_died` | 기존 사망 이벤트의 `crew_id`와 일치하면 한 번만 전신 물리로 전환한다. |
| 발신 | `crew_stumbled`, `crew_knocked_down` | `crew_id`, 월드 법선 `normal: Vector3`, 진입 속도 `speed_mps`. 넘어짐은 일시적인 이동 상태이며 기존 전투 불능 이벤트 `crew_downed`와 별개다. |

## 검증과 한계

```powershell
godot --headless --path Game --import
godot --headless --path Game --script res://tests/run_tests.gd
godot --headless --path Game --script res://tests/smoke_input_camera.gd
godot --headless --path Game --fixed-fps 60 --script res://tests/smoke_crew_locomotion.gd
godot --headless --path Game --fixed-fps 60 --script res://tests/smoke_crew_physics.gd
```

- [단위 테스트](../Game/tests/test_crew_locomotion.gd)는 30·60·144 Hz의 동일 입력 경로를 1/6초 간격으로 비교한다. 허용 오차는 3 cm이고 직선 제동 거리는 1 mm다. 프레임 독립성 검사는 순수 모델에 해당한다. Jolt 접촉과 머리카락 모양은 물리 틱에 따라 달라질 수 있다.
- [씬 스모크 테스트](../Game/tests/smoke_crew_locomotion.gd)는 입력, 애니메이션 진행, 이벤트, 효과 변경, 피벗 중 발목 수평 이동 1 mm 미만, 경사면·단차·벽을 확인한다.
- [물리 단위 테스트](../Game/tests/test_crew_impact.gd)는 마찰·조작권·감쇠·충돌 판정·질량비·효과 중첩·데이터 검증을 확인한다. [물리 씬 테스트](../Game/tests/smoke_crew_physics.gd)는 두 가지 노드 순서의 동료 접촉, 실제 전차와 상자 충돌, 벽 반응, 키·버튼, 피격과 사망 시 17개 본의 속도 상속과 지면 안착을 검사한다.
- 넘어짐 전용 클립은 아직 없다. 현재는 상태·이벤트와 상체 반응을 사용한다. 접촉 탐색은 한 틱 동안 이동할 거리가 탐색 여유보다 크면 놓칠 수 있다. 폭발 차폐, 부상 판정, 소지량 계산과 지형 태그 공급은 호출 측에서 맡는다.
- `female_officer_viewer_v06.glb`는 제공받은 액션 7개의 **임시 뷰어 에셋**이다. 최종 내보내기 파일로 교체할 때 클립 이름과 속도, 특히 전력질주 기준값, 본 이름·축, 캡슐 간격을 다시 확인한다. 전용 회전 클립과 양발 지형 IK는 없다. 발목 계측은 발바닥 접촉의 근사값이다.
- 우클릭은 기존 InputRouter의 Y=0 투영을 쓴다. 경사 위 클릭에는 높이 오차가 생긴다. 클릭 명령은 직선 이동이며 장애물을 우회하지 않는다.

## 참고 자료

- Daniel Holden, [Spring-It-On! The Game Developer’s Spring-Roll-Call](https://theorangeduck.com/page/spring-roll-call) — 임계 감쇠 스프링의 해와 반감기.
- Glenn Fiedler, [Fix Your Timestep!](https://gafferongames.com/post/fix_your_timestep/) — 적분 시간의 상한과 세분화.
- Godot 4.8 내장 클래스 도움말(F1)의 `CharacterBody3D`, `AnimationNodeBlendSpace1D`, `AnimationNodeAnimation`, `AnimationNodeTimeScale`, `SkeletonModifier3D`, `SpringBoneSimulator3D`, `SpringBoneCollisionCapsule3D`.
- Godot [부분 래그돌과 충돌 레이어](https://docs.godotengine.org/en/latest/tutorials/physics/ragdoll_system.html), [PhysicalBoneSimulator3D](https://docs.godotengine.org/en/latest/classes/class_physicalbonesimulator3d.html), [PhysicalBone3D](https://docs.godotengine.org/en/latest/classes/class_physicalbone3d.html).
- 여성 장교 원본 폴더의 `verification_v05_run.txt`(주기와 왼발 착지), `ponytail_spring_settings.txt`(60 Hz 관절과 캡슐 기준).
