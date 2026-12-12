# DATA_Schema — 데이터 형식과 로더 (DATA-001, DATA-002)

모든 테이블은 [`Game/data/*.json`](../../Game/data/)에 있습니다 (Godot에서 `res://data/`). 엔진이 프로젝트 밖 파일을 빌드에 넣지 못해서 데이터는 Game 폴더 안에 둡니다. 실제 밸런스 값이 정해지면 같은 형식으로 값만 바꿉니다.

| 파일 | 내용 | 쓰는 작업 |
|---|---|---|
| `tanks.json` | 전차 (테스트용 `tank_tiger_test`) — 기동, 포탑, 장갑, 모듈, 무기 슬롯, 좌석, 깔아뭉개기, 연료, 전조등 | TANK-*, MOUNT-*, LIGHT-001 |
| `crew.json` | 역할 4종과 더미 승무원 4명 | CREW-*, MOUNT-* |
| `crew_locomotion.json` | 하차 이동, 상태 보정, 충돌, 물리 본, 보폭, 자세와 포니테일 | CREW-006 |
| `weapons.json` | 전차·보병 무기, 포탄(폭발 반경/충격량 포함) | TANK-003, COMBAT-* |
| `enemies.json` | 좀비 2종(부위별 체력, 절단 효과, 깔림 폭발), 파괴 가능한 소품 | AI-*, COMBAT-002/003, DEST-002 |
| `buildings.json` | 재질, 건물(층 목록, 지지 기둥 수), 지하 구역 | MAP-003, DEST-003, WORLD-001 |
| `camera.json` | 탑다운 카메라 (`camera_topdown`) 높이·줌·추적·각도 | CORE-004 |
| `effects.json` | 효과 엔진 설정(상한 스위치)과 수정 대상 키·단위·상한 | CREW-005 |

## 공통 규칙
- 최상위에 `_meta` (table, version, note). 형식이 바뀌면 `version`을 올립니다.
- ID는 `snake_case`, 접두어: `tank_`, `crew_`, `crew_role_`, `wpn_`, `ammo_`, `enemy_`, `prop_`, `bld_`, `mat_`, `ug_`, `camera_`, `fxset_`, `fxkey_`.
- 다른 테이블 참조는 ID 문자열로 합니다 (예: `weapon_id: "wpn_mp40"`). 로더(DATA-002)가 존재 여부를 검사합니다.
- `"same_as:<id>"` 값은 같은 컬렉션(예: `enemies.json`의 `enemies` 배열)의 다른 항목에서 동일한 경로의 필드를 깊은 복사한다는 뜻입니다. 다른 컬렉션을 대상으로 삼을 수 없습니다.
- 단위: 거리 m, 속도 m/s, 시간 s, 각도 deg, 질량 kg.
- 층 번호: 지상 1층 = 0, 위층 1, 2…, 지하 -1, -2…

## 로드와 조회

`DataDB`는 시작할 때 `res://data/` 바로 아래의 모든 `.json` 파일을 읽습니다. 현재 필수 파일은 위의 8개이며, 누락 파일이나 등록하지 않은 JSON 파일은 오류입니다. 스키마 정의는 [`DataSchema`](../../Game/systems/data/data_schema.gd), 파싱·검증·조회 순수 로직은 [`DataCatalog`](../../Game/systems/data/data_catalog.gd)에 있습니다. 새 테이블/필드를 추가할 때 이 문서와 `DataSchema`를 함께 갱신합니다.

```gdscript
var tank: Dictionary = DataDB.get_record("tank_tiger_test")
var crew: Array[Dictionary] = DataDB.get_records("crew")
if DataDB.has_record("wpn_mp40"):
	print(DataDB.get_record("wpn_mp40")["damage"])
```

- `get_record(id)`는 없는 ID에 `{}`, `get_records(collection)`는 없는 컬렉션에 `[]`를 반환합니다. 목록은 ID 순으로 정렬됩니다.
- 반환되는 Dictionary/Array는 깊은 복사본입니다. 호출자가 수정해도 DB나 `same_as` 원본에는 영향이 없습니다.
- `is_loaded()`는 유효한 데이터를 한 번이라도 반영했는지 나타냅니다. 초기 로드 실패 시 `false`, 이후 재로드 실패 시 기존 DB를 유지하므로 `true`입니다.
- `get_errors()`는 가장 최근 로드 시도의 오류 목록 복사본입니다. 오류에는 파일, 컬렉션, 행/ID, 필드 경로가 포함됩니다. JSON 구문 오류에는 파일과 줄 번호가 포함됩니다.
- `data_reloaded()`는 성공적인 전체 교체 후, `reload_failed(errors: Array[String])`는 실패 시 발생합니다. 실패는 콘솔에도 출력됩니다. 다른 시스템은 성공 시그널을 받아 필요한 데이터를 다시 조회합니다.

## 스키마 검증 범위

| 파일 / 지원 버전 | 필수 컬렉션 / ID 접두어 |
|---|---|
| `tanks.json` / 3 | `tanks` / `tank_` |
| `crew.json` / 1 | `roles` / `crew_role_`, `crew` / `crew_` (`crew_role_` 제외) |
| `crew_locomotion.json` / 2 | `crew_locomotion` / `crew_locomotion_` |
| `weapons.json` / 1 | `weapons` / `wpn_`, `ammo` / `ammo_` |
| `enemies.json` / 1 | `enemies` / `enemy_`, `destructible_props` / `prop_` |
| `buildings.json` / 1 | `materials` / `mat_`, `buildings` / `bld_`, `underground` / `ug_` |
| `camera.json` / 1 | `cameras` / `camera_` |
| `effects.json` / 1 | `effect_settings` / `fxset_`, `effect_keys` / `fxkey_` |

- 루트는 객체, 각 컬렉션은 객체 배열이어야 합니다. 빈 컬렉션도 허용하지만 참조 대상이 사라지면 참조 검증에 실패합니다.
- `_meta.table`은 파일명과 일치해야 하며 `_meta.version`은 위 지원 버전과 정확히 일치하는 정수, `_meta.note`는 비어 있지 않은 문자열입니다. 자동 버전 마이그레이션은 하지 않습니다.
- 컬렉션 항목 ID는 전역에서 유일하며 `^[a-z][a-z0-9]*(_[a-z0-9]+)*$`와 해당 접두어를 만족해야 합니다. 모듈·좌석·사지·조명의 중첩 `id`는 지역 이름이며 전역 참조 대상이 아닙니다.
- `DataSchema.record_shape()`에 나열한 필드가 기본적으로 필수입니다. `?` 접미사가 붙은 정의는 선택 필드입니다(실제 JSON 키에는 `?`를 쓰지 않습니다). 모르는 필드/컬렉션은 오타로 처리합니다. 항목 내부의 `_` 시작 필드는 문자열 주석으로 허용하며 그 안의 `same_as:` 문자열은 해석하지 않습니다.
- 선택 필드: 전차의 `source`, `engine_hp`, `armor_profile`, `hit_side_damage_mult`, `main_gun`, `fire_control`, `audio`, `turret.elevation_rate_dps`, 무기 슬롯의 `ammo`; 무기의 타입별 필드와 `arc_deg`; 소품의 `on_destroyed`; 건물의 `basement_access`. 선택 객체가 있으면 그 내부 필수 필드도 검사합니다.
- 문자열/불리언/배열/객체를 구분하며 숫자 문자열과 불리언을 수치로 인정하지 않습니다. JSON 숫자는 정수·실수를 모두 받되 유한값이어야 합니다. 정수 필드는 소수 부분을 허용하지 않습니다.
- 체력·질량·재장전 시간·공격 간격·사거리 등은 양수, 피해·관통·분산·폭발 수치 등은 0 이상입니다. 탄창·탄약 용량·파편 수(`pieces`)는 양의 정수, 지지 기둥·고어 수(`gib_count`)는 0 이상의 정수입니다. 승무원 스탯은 0~100입니다. 세부 필드별 제약은 `record_shape()`가 정의합니다.
- 무기 `type`은 `cannon`, `mg`, `smg`, `rifle`, `pistol`입니다. `cannon`은 `muzzle_velocity_mps`, 나머지는 `rpm`, `damage`, `penetration`, `magazine`이 추가로 필수입니다.
- 전차 포탑의 `elevation_min <= elevation_max`를 검사합니다. 건물 `footprint_m`은 양수 2개, `floors`는 중복 없는 정수 배열(최소 1개)입니다. 음수 층 번호를 허용합니다.
- 리소스 경로(`model`, `audio`)의 실제 파일 존재와 게임 밸런스의 타당성은 이 검증의 범위 밖입니다. `armor_profile`, `hatch`, `slot`, `on_sever` 등은 문자열 값이며 데이터 ID 참조가 아닙니다.

| 참조 필드 | 대상 컬렉션 |
|---|---|
| 전차 `weapons[].weapon_id`, 승무원 `weapon_id` | `weapons` |
| 전차 `weapons[].ammo[]` | `ammo` |
| 전차 `seats[].role`, 승무원 `role` | `roles` |
| 건물 `wall_material` | `materials` |

전체 파일의 ID를 먼저 수집하므로 파일/항목 순서는 참조 검사에 영향을 주지 않습니다. 참조 ID가 존재해도 대상 컬렉션이 틀리면 거절합니다.

## 차체 기동 (TANK-001)

`tanks.json` 버전 3의 `hull` 필드는 아래와 같으며 모두 필수입니다. 버전 2의 선택 필드였던 `yaw_accel`도 필수로 변경했습니다.

| 필드 | 단위 / 제약 | 용도 |
|---|---|---|
| `max_speed_mps` | m/s, 양수 | 전진 최고 속도 |
| `reverse_speed_mps` | m/s, 0 이상 | 후진 최고 속도. 0이면 후진 불가 |
| `accel_mps2` | m/s², 양수 | 목표 속도까지 가속 |
| `brake_mps2` | m/s², 양수 | 반대 입력 또는 낮아진 목표 속도까지 제동 |
| `turn_rate_dps` | deg/s, 양수 | 정지 상태의 최대 선회 속도 |
| `yaw_accel` | rad/s², 양수 | 속도 감쇠 전 선회 각속도의 가속·감속 한계 |
| `pivot_turn` | bool | 정지 중 제자리 선회 허용 |
| `friction_decel_mps2` | m/s², 양수 | 전후진 입력이 없을 때 궤도 마찰 감속 |
| `moving_turn_reduction` | 0~1 | 최고 속도에서 선회 속도를 줄이는 비율 |
| `collision_size_m` | 양수 3개, m | 차체 박스의 로컬 X/Y/Z 전체 크기 |
| `collision_center_m` | 유한 수 3개, m | 모델 원점에 대한 박스 중심의 로컬 X/Y/Z 좌표 |

`TankDriveModel`은 `step(movement, delta)`로 속도(`speed_mps`)와 각속도(`angular_speed_rps`)를 갱신하는 RefCounted입니다. 입력 x는 오른쪽 선회(+), y는 전진(+)이며 축별로 -1~1로 제한합니다. 전진은 차체 로컬 -Z이고 오른쪽 선회는 Y축 음의 회전입니다. 제동 중 0에 도달하면 남은 시간에 반대 방향으로 가속합니다. 입력을 놓으면 전후진 속도는 마찰로, 선회 속도는 `yaw_accel`로 0에 접근합니다.

주행 선회 배율은 `1 - moving_turn_reduction * 속도비`입니다. 속도비는 현재 방향의 최고 속도에 대한 절댓값 비율(0~1)입니다. `pivot_turn=false`이면 배율에 속도비를 한 번 더 곱해 정지 중 선회를 막습니다. 선회 관성은 감쇠 전 각속도에서 계산하므로 입력이 일정한 구간을 여러 프레임으로 나누어도 최종 속도와 각속도가 같습니다. 노드의 위치·회전 적분과 충돌 해결은 고정 물리 틱에서 수행합니다.

`tank_controller.gd`는 프로젝트의 Jolt `CharacterBody3D`에 모델 출력을 적용하고, 중력은 프로젝트 설정을 사용합니다. 충돌로 막힌 속도는 `limit_speed_to_motion()` 인터페이스로 모델에 되돌립니다. `tank_id`로 DataDB를 조회하고 `data_reloaded`에서 속도를 보존하되 새 한계로 제한하며 충돌 박스를 다시 구성합니다. 박스 크기·중심은 첫 물리 틱 전에 JSON에서 적용합니다. `tiger_tank.tscn`에는 GLB 모델과 기존 전조등 두 개가 있으며 메인 씬의 `Tiger`와 카메라 추적 대상이 이 인스턴스를 가리킵니다.

`test_tank_drive_model.gd`는 전후진 한계, 제자리 선회·각관성, 주행 선회 감쇠, 마찰 정지, 반대 입력 제동, 30/60/144 FPS 분할 일관성, 설정 교체, 충돌 피드백을 검사합니다. `test_data_db.gd`는 새 필드의 필수 여부·범위·벡터 형식을 검사합니다.

## 카메라와 PC 입력 (CORE-003, CORE-004)

`camera.json`의 `cameras` 배열에는 메인 씬이 사용하는 `camera_topdown` 레코드가 있습니다. 아래 필드는 모두 필수이며 숫자는 유한값이어야 합니다.

| 필드 | 단위 / 제약 | 용도 |
|---|---|---|
| `default_height_m` | m, 양수 | 시작 시 대상보다 높은 상대 고도 |
| `min_height_m`, `max_height_m` | m, 양수 | 줌 한계. `min <= default <= max` |
| `zoom_step_m` | m, 양수 | 휠 1칸당 고도 변화. 위로 확대, 아래로 축소 |
| `follow_speed` | 1/s, 양수 | 추적 보간 가중치 `1 - exp(-follow_speed * delta)` |
| `pitch_deg` | deg, `0 < 값 < 90` | 수평에서 아래로 기울인 고정 각도 (현재 60도) |
| `fov_deg` | deg, 1~179 | Camera3D 시야각 |

`TopdownCameraModel`은 설정을 주입받는 RefCounted 순수 로직입니다. `topdown_camera.gd`는 DataDB를 조회하고 `data_reloaded` 시 현재 줌을 보존하면서 새 범위로 제한합니다. 메인 씬의 Camera는 Tiger를 추적하며, 추적 중심에 고도와 고정 각도에서 계산한 오프셋을 더합니다. `cutaway_height`는 월드 Y 기준 속성만 노출합니다 (`INF`는 제한 없음). 실제 층별 가림 처리는 WORLD-001 범위입니다.

입력 키와 마우스 버튼 매핑은 `project.godot`의 `[input]`에 있습니다. WASD/좌·우클릭/Tab/숫자 1~4/휠/Esc를 사용하며, `turret_aim`은 버튼 이벤트가 없는 마우스 위치 액션입니다. 추가 입력 튜닝 수치는 없습니다. 게임패드 전용 조작·조준은 구현하지 않습니다.

- `InputMode`는 전차/분대 모드 전이와 모드별 액션 허용 여부를 계산하고 `mode_changed(from, to)`를 발행합니다.
- `InputRouter.mode()`, `set_mode()`, `mode_changed`로 모드를 조회·변경·구독합니다. 새 런은 전차 모드로 시작합니다.
- `tank_movement()`는 `(선회, 전진)` 축을 반환합니다. `is_action_pressed(action)`은 연속 사격 등에 쓰며 RUN 이외와 다른 모드의 액션에는 false를 반환합니다.
- 처리되지 않은 누름 이벤트는 `action_requested(action)`으로 전달합니다. 분대 모드의 숫자키는 `squad_selected(slot)` (1~4), 우클릭은 `squad_move_requested(ground_position)`을 발행합니다. 전차 모드의 우클릭은 `fire_coax`만 전달합니다.
- `zoom_requested(steps)`는 양수가 확대이며 휠의 소수 스텝도 보존합니다. 일시정지는 항상 처리 가능한 GameState가 `pause` 액션으로 전담합니다.
- `mouse_ground_position()`은 현재 Viewport 마우스와 활성 Camera3D를 사용해 y=0 교점 또는 null을 반환합니다. 포탑은 `turret_aim` 버튼을 폴링하는 대신 이 좌표를 사용합니다. `GroundProjection.screen_to_ground()`와 `ray_to_ground()`는 노드 없이 테스트할 수 있으며 카메라 없음/평행/역방향 교점은 유효한 이동 명령으로 보내지 않습니다.

## 하차 이동 (CREW-006)

[`crew_locomotion.json`](../../Game/data/crew_locomotion.json)의 기본 레코드는 `crew_locomotion_default`입니다. 필드는 모두 필수입니다. 아래의 양수는 0을 제외하며 비율은 0~1입니다. [이동 설계와 튜닝](../CREW-006_locomotion.md)도 참고하세요.

| 범위 | 필드 | 단위와 조건 |
|---|---|---|
| `walk`, `run`, `sprint` | `max_speed_mps`, `clip_speed_mps` | 평지 목표 속도와 원본 클립의 접지 속도(m/s), 양수. 목표 속도는 걷기 < 달리기 < 전력질주 |
| 각 보행 | `accel_mps2`, `decel_mps2`, `turn_rate_dps`, `contact_s` | 가속·제동 크기(m/s²)와 해당 속도의 최대 선회율(°/s)은 양수. 왼발 착지 오프셋(s)은 0 이상 |
| 공통 | `max_step_s`, `turn_ramp_s`, `plant_release_half_life_s` | 내부 최대 적분 간격, 최대 각속도 도달 시간, 발 고정 해제 반감기(s), 양수 |
| 공통 | `in_place_dps`, `pivot_deg`, `start_turn_deg` | 정지 선회율(°/s)은 양수. 이동 중 급회전과 정지 출발의 기준 각도는 0° 초과 180° 이하 |
| 공통 | `gravity_mps2`, `floor_snap_m`, `uphill_gain`, `downhill_gain` | 중력 크기(m/s²)와 접지 탐색 거리(m)는 양수. 오르막 감속·내리막 가속 계수는 비율 |
| 시험 씬 | `contact_height_m`, `arrival_radius_m` | 지면 기준 발목 접지 높이와 클릭 이동 도착 여유 거리(m), 양수 |
| `lean` | `forward_gain`, `side_gain`, `forward_limit_deg`, `side_limit_deg` | 앞뒤·좌우 기울기 배율은 0 이상, 절댓값 상한(°)은 양수 |
| `lean` | `forward_half_life_s`, `side_half_life_s`, `hips_share` | 축별 반감기(s)는 양수. 골반에 적용할 회전 비율의 나머지를 척추에 적용 |
| `impact` | `mass_kg`, `friction_mps2`, `max_push_mps` | 승무원 질량(kg), 접지 시 외력 감속(m/s²), 수평 외력 속도 및 수직 속도 변화 적용 후의 상한(m/s). 모두 양수 |
| `impact` | `contact_margin_m`, `crew_transfer` | 충돌 전 속도를 읽기 위해 캡슐에 더하는 거리(m, 양수), 승무원 간 전달 비율 |
| `impact` | `control_loss_mps`, `recovery_s` | 조작권을 모두 잃는 속도 변화량(m/s), 완전 회복 시간(s). 양수 |
| `impact` | `stumble_mps`, `knockdown_mps` | 비틀거림과 넘어짐의 벽 법선 진입 속도 기준(m/s). 0 < 비틀거림 < 넘어짐 |
| `impact` | `stumble_s`, `knockdown_s`, `stumble_retention` | 상태별 조작 잠금 시간(s, 양수), 비틀거릴 때 남는 보행 및 접선 외력 속도 비율 |
| `impact` | `pitch_deg`, `roll_deg` | 충돌 시 척추의 앞뒤·좌우 추가 회전 상한(°, 양수) |
| `conditions` | `injured`, `loaded`, `rubble`, `water` | 각각 `move`(최고 속도) 및 `crew_accel`(가속도) 두 수치가 필수. 단위는 %로 -18이면 18% 감소. 앞 두 항목은 효과 문맥의 `states`, 뒤 두 항목은 `location_tags`와 일치할 때 적용 |
| `ragdoll` | `hit_duration_s`, `hit_influence`, `hit_limit_mps` | 부분 물리 종료까지의 시간(s, 양수), 시작 혼합 비율, 피격 본에 추가할 속도 상한(m/s, 양수) |
| `ragdoll` | `hit_gravity_scale`, `angular_damp` | 부분 물리 중 중력 배율과 물리 본 각속도 감쇠. 0 이상 |
| `ragdoll.parts` | `Hips`, `Spine`, `Chest`, `UpperChest`, `Head`, `UpperArm`, `LowerArm`, `Hand`, `UpperLeg`, `LowerLeg`, `Foot` | v06의 본별 캡슐. 뒤 여섯 항목은 좌우가 같은 설정을 공유하며 생성 시 `Left`와 `Right`를 붙임 |
| 각 캡슐 | `mass_kg`, `radius_m`, `height_m`, `center_m` | 질량, 반경, 양 끝을 포함한 전체 높이는 양수. 높이는 지름 이상. 중심은 본의 로컬 +Y 방향 거리(m, 부호 허용) |
| `Hips` 외 각 캡슐 | `swing_deg`, `twist_deg` | 원뿔 관절의 흔들림·비틀림 제한(0° 초과 180° 이하) |
| `demo` | `blast_distance_m`, `blast_radius_m`, `blast_impulse_ns`, `shove_impulse_ns`, `shot_impulse_ns` | 시험 폭심까지 거리와 반경(m), 폭심·밀기·피격 충격량(N·s). 모두 양수 |
| `demo` | `box_mass_kg`, `box_speed_mps`, `box_distance_m`, `box_size_m` | 돌진 상자 질량(kg), 상대 속도(m/s), 시작 거리와 한 변의 길이(m). 모두 양수 |
| `demo` | `close_offset_m`, `close_fov_deg`, `close_pan_m` | 근접 카메라의 주시점 기준 월드 [x,y,z](m), 수직 시야각(1~179°), 수평 오프셋(m) |
| `ponytail` | `extension_m`, `inertia_gain`, `force_limit` | 끝 본 연장 길이(m)는 양수. 실제 가속도에 곱하는 계수와 외력 크기 상한은 0 이상 |
| `ponytail.joints[]` | `bone`, `stiffness`, `drag`, `gravity`, `radius_m` | `Ponytail_1`부터 `Ponytail_3`까지 순서대로 지정. 강성과 중력은 0 이상, 항력은 비율, 충돌 반경(m)은 양수 |
| `ponytail.capsules[]` | `bone`, `radius_m`, `height_m`, `offset_m`, `rotation_xyzw` | 본 이름, 양수인 반경·양쪽 캡을 포함한 높이(m), 본 로컬 위치 [x,y,z](m), 회전 [x,y,z,w] |

## 효과 엔진 (CREW-005)

캐릭터 특성·약점, 장비·아이템 효과를 한 형식으로 처리합니다. 순수 로직은 [`EffectEngine`](../../Game/systems/crew/effect_engine.gd), 오토로드 `Effects`가 DataDB 설정과 이벤트 버스를 연결하고 RUN 상태에서 게임 시간을 흘립니다. 엔진은 난수를 쓰지 않습니다.

### effects.json

| 컬렉션 | 필드 | 뜻 |
|---|---|---|
| `effect_settings` (`fxset_default`) | `caps_enabled` bool | 상한 적용 여부. **밸런스 테스트 동안 `false`** (2026-12-12 결정) |
| | `item_stat_bonus_cap` 0 이상 | 장비(item 출처)로 오르는 능력치 합계 상한 (+15). `caps_enabled`일 때만 |
| `effect_keys` (`fxkey_<키>`) | `name` | 표시 이름 |
| | `unit` `pct`/`pts` | `pct`: 퍼센트 숫자(-15 = -15%), 결과 = 기본값 × (1 + 합/100). `pts`: 점수, 결과 = 기본값 + 합 |
| | `cap_min?`, `cap_max?` 수 | 키별 상한(기획서 표 값). `cap_min <= cap_max` 검사. `caps_enabled`일 때만 합친 값에 적용 |

수정 대상 키: 기획서 표 20개(`fuel_use` … `xp`), 추가로 `damage_taken`, `max_hp`, `inventory_slots`, `morale`, 능력치 8개 `stat_aim`, `stat_driving`, `stat_mechanic`, `stat_scavenge`, `stat_medic`, `stat_strength`, `stat_speech`, `stat_morale`. 새 키가 필요하면 여기와 JSON에 함께 추가합니다.

CREW-006은 기존 `move`와 새 키 `crew_accel`, `crew_turn_rate`를 씁니다. 모두 `pct`입니다. `move`와 `crew_accel`은 `subtype`으로 `walk`, `run`, `sprint`를 구분할 수 있습니다. 생략하면 세 보행 모두에 적용됩니다. `crew_turn_rate`는 정지 선회를 포함한 전체 곡선에 적용됩니다.

### 효과 형식

특성·약점·장비는 "출처"(source) 하나가 효과 배열을 가집니다. `Effects.engine.add_source(주인ID, 출처ID, origin, effects)`로 붙이고, 아이템을 잃거나 벗으면 `remove_source`로 뗍니다. `origin`은 `innate`(능력치·특성·약점·기본 소지품, 잃지 않음) 또는 `item`(잃을 수 있음)입니다. 검증에 실패하면 출처 전체를 붙이지 않고 오류 목록을 돌려줍니다. 특성·아이템 데이터 테이블(traits.json 등)은 DATA-003에서 이 형식으로 만듭니다.

| 필드 | 대상 kind | 뜻 |
|---|---|---|
| `id` | 전부 | 출처 안에서 유일한 이름 |
| `kind` | 전부 | `modifier` 수치 보정, `unlock` 행동 해금, `reveal` 정보 공개, `trigger` 조건 발동, `active` 사용형 |
| `key`, `value` | modifier | 수정 대상 키와 값 (단위는 키의 `unit`) |
| `subtype?` | modifier, output/grant | 무기 종류·장소 태그 등 세부 대상. 있으면 조회 `subtype`이 같을 때만 적용, 없으면 전부에 적용 |
| `scope?` | modifier | `self`(기본), `squad`(등록된 모든 주인), `nearby`(조회 `nearby` 목록과 자신). self가 아니면 아우라 |
| `aura_group` | 아우라 | 같은 그룹 아우라는 절댓값이 가장 큰 1개만 적용 |
| `action` | unlock | 해금 행동 이름 (`auto_revive`, `silent_open` 등) |
| `reveal` | reveal | 공개 태그 (`poi_garage` 등) |
| `on`, `match?` | trigger | 이벤트 종류와 payload 조건. 값 `"$self"`는 효과 주인, `"$other"`는 다른 대상, 배열은 그중 하나 |
| `output` | trigger, active | `{key, value}`. 엔진은 `effect_fired` 시그널만 내고 반영은 해당 시스템(사기는 CREW-004)이 함 |
| `grant` | trigger, active | `{key, value, subtype?, duration_s 또는 until}` 시간 제한 보정. 같은 효과가 다시 발동하면 쌓지 않고 새로 고침 |
| `uses?` | unlock, trigger, active | `{count, per: "run"/"day"}`. `day_passed`에서 하루 횟수, `run_started`에서 전부 초기화 |
| `when?` | 전부 | `seat`, `location_tags`(하나라도), `states`(전부), `not_states`(하나도 없음), `has_source`, `lacks_source` |
| `_xxx` | 전부 | 주석 |

예: 대니얼 연비 운전 `{"id": "fuel_road", "kind": "modifier", "key": "fuel_use", "value": -15, "when": {"seat": "crew_role_driver", "location_tags": ["road"]}}`, 매기 노안 `{"id": "aim", "kind": "modifier", "key": "stat_aim", "value": -10, "when": {"lacks_source": "eqp_reading_glasses"}}`, 소피 수면 부족 `{"id": "tired", "kind": "trigger", "on": "day_passed", "match": {"rested": false}, "grant": {"key": "stat_aim", "value": -10, "until": "rested"}}`.

### 조회

- 주인의 상황은 `add_owner` / `set_context(주인, {seat, location_tags, states})`로 저장합니다. 조회 `ctx`는 이번 계산에만 덮어씁니다 (`subtype`, `nearby` 포함).
- `breakdown(주인, 키, ctx)` → `{innate, item, aura, timed, raw, total, capped}`. 화면에서 고유·아이템 보정을 따로 표시할 때 씁니다. `modifier()`는 `total`, `apply(주인, 키, 기본값, ctx)`는 단위에 맞춰 적용한 값입니다.
- 같은 키는 더합니다. 아우라는 그룹별 최댓값 1개. 아우라 조건은 아우라를 내는 주인의 상황으로 판단합니다(클로이가 전차장일 때).
- 상한(`caps_enabled`)이 켜지면: 능력치 키(`stat_*`)의 item 합을 `item_stat_bonus_cap`으로 자른 뒤, 총합을 키의 `cap_min`/`cap_max`로 자릅니다. `raw`는 자르기 전 값입니다.
- `has_unlock` / `consume_unlock` / `unlocks`, `reveals()`, `activate(주인, 출처, 효과ID)`, `uses_left`.
- 시그널: `effect_fired(owner_id, source_id, effect_id, output, event_payload)`, `modifiers_changed(owner_id)`.

## 이벤트 버스 (CORE-008)

순수 로직은 [`GameEventBus`](../../Game/systems/core/game_event_bus.gd), 오토로드 `Events`가 감쌉니다. `GameState`의 런 시작·종료를 `run_started` / `run_ended`로 다시 알립니다.

```gdscript
Events.emit_event(&"crew_died", {"crew_id": "crew_maggie_hollis"})
Events.subscribe(&"day_passed", func(type: StringName, payload: Dictionary) -> void: pass)
Events.register_type(&"fuel_empty", ["tank_id"])   # 다른 시스템이 새 종류 추가
```

- 등록된 종류만 보낼 수 있고 필수 payload 키가 빠지면 `false`(아무에게도 전달 안 함). `subscribe(&"*", ...)`는 전부 받습니다.
- 구독자가 처리 중에 보낸 이벤트는 현재 이벤트의 모든 구독자가 끝난 뒤 순서대로 전달합니다. payload는 읽기 전용 사본입니다.

| 종류 | 필수 키 |
|---|---|
| `run_started` / `run_ended` | `seed` / `result` |
| `day_passed` | `day`, `rested`(그날 휴식 여부) |
| `rested` | `crew_ids` |
| `crew_downed`, `crew_revived`, `crew_died`, `squad_separated`, `squad_rejoined` | `crew_id` |
| `npc_died` | `npc_id` |
| `horde_spotted` | `size` |
| `looted` | `crew_id`, `target` |
| `survivor_attacked` | `crew_id`, `npc_id` |
| `zone_changed` | `from_zone`, `to_zone`, `toward_goal` |
| `item_gained`, `item_lost`, `item_used` | `crew_id`, `item_id` |
| `seat_changed` | `crew_id`, `seat` |
| `food_eaten` | `crew_id`, `item_id`, `food_kind` |
| `gait_changed` | `crew_id`, `from_gait`, `gait` (문자열 `idle`, `walk`, `run`, `sprint`) |
| `sharp_turn` | `crew_id`, `gait` |
| `sprint_started`, `sprint_stopped`, `pivot`, `stopped` | `crew_id` |

마지막 세 행은 `CrewLocomotion.register_events(Events.bus)`에서 등록됩니다. 승무원 노드를 생성하기 전에 구독하거나 트리거를 검증할 때도 먼저 호출할 수 있습니다.

테스트: `test_game_event_bus.gd`(전달·거부·큐 순서·읽기 전용·해지), `test_effect_engine.gd`(합산, 상한 켜기/끄기, 고유/아이템 구분과 장비 능력치 상한, 좌석·장소 조건, subtype, 아우라 최댓값, 출처 없음 약점, 트리거 output·grant·until, 시간 만료, 하루/런 횟수, 공개·해금, 검증), `test_data_db.gd`(effects.json 단위·상한 순서·스위치 필수).

## same_as

`enemy_zombie_runner.limbs = "same_as:enemy_zombie_walker"`는 워커의 `limbs` 전체를 복사합니다. 중첩 필드에도 쓸 수 있습니다. 예를 들어 `attack.damage`의 마커는 대상의 `attack.damage`, `limbs[0].hp`의 마커는 대상의 `limbs[0].hp`를 복사합니다. 배열의 원소 대응은 인덱스 기준입니다.

전방 참조와 연쇄 참조를 지원합니다. 대상 없음, 대상 필드 없음, 자기 참조 및 순환 참조는 오류입니다. 순환 판정은 ID와 필드 경로 단위이므로 서로 다른 필드의 상호 복사는 가능합니다. ID 자체와 메타데이터는 상속 대상이 아닙니다. 해석한 뒤 필수 필드·타입·범위·참조를 다시 검증합니다.

## 핫 리로드와 실패 복구

- 디버그 실행 중 다른 창에서 JSON을 편집하고 게임 창으로 돌아오면 자동으로 변경을 확인합니다. 포커스를 유지한 채 편집할 경우 `DataDB.reload_if_changed()`를 호출합니다. 주기적인 디스크 폴링은 하지 않습니다.
- `reload_if_changed() -> bool`은 파일명과 내용 전체를 비교합니다. 같은 크기·같은 수정 시각의 변경도 감지하고 파일 추가/삭제도 검증합니다. 변경이 없거나 검증에 실패하면 `false`, 변경분 반영 성공 시 `true`입니다. 같은 오류 파일을 반복 감지해 시그널을 재발행하지 않습니다.
- `reload() -> bool`은 변경 여부와 무관하게 전체를 다시 읽고 검증합니다. 디버그/릴리스 모두 명시적으로 호출할 수 있습니다.
- 파싱 → ID 수집 → `same_as` 해석 → 스키마/참조 검증이 모두 성공한 경우에만 전체 DB를 교체합니다. 실패하면 이전 데이터가 유지되며, 수정 후 다음 창 복귀나 명시적 호출로 복구합니다. 반영 전에 각 파일을 편집하는 도중이면 일시적인 오류가 발생할 수 있습니다.
- 내보내기 시 Godot export preset의 비리소스 포함 필터에 `data/*.json`을 넣어야 합니다. 패키지 내부 데이터는 읽을 수 있지만 런타임 편집을 위한 외부 파일 경로는 지원하지 않습니다.

## 테스트

[`Game/tests/test_data_db.gd`](../../Game/tests/test_data_db.gd)는 실제 JSON 로드, 스키마/참조 오류, `same_as` 체인·중첩·순환, 복사 독립성, 재로드 실패 보존·복구, 오토로드 변경 감지와 시그널을 다룹니다. 오토로드 테스트는 메모리 입력을 사용하며 프로젝트 JSON을 수정하지 않습니다. 실패 시그널 테스트는 의도적으로 `DataDB` 오류 로그를 발생시킵니다.

Godot가 설치된 환경에서 기존 러너로 실행합니다:

```text
godot --headless --path Game --import
godot --headless --path Game --script res://tests/run_tests.gd
```

Godot 4.8 헤드리스로 전체 53개 테스트 통과(2026-12-12, TANK-001 포함). `test_autoload_failure_signal_and_recovery`의 `crew.json: missing required file` 오류 로그는 의도된 것입니다.

입력 모드·액션 매핑은 `test_input_mode.gd`, 화면/광선의 지면 투영은 `test_ground_projection.gd`, 카메라 줌 한계·30/60/144 FPS 추적·고정 각도·재설정은 `test_topdown_camera.gd`에서 검증합니다. 실제 메인 씬과 오토로드의 연결은 다음 별도 스모크 테스트로 확인합니다 (Tab/키 반복, 우클릭 모드 분리, 휠 줌, Esc 일시정지·복귀, 새 런 모드 초기화, Camera3D와 순수 투영 결과 비교). TANK-001에서는 충돌 박스·모델·전조등 연결, 실제 D/W/S 입력의 제자리 선회·로컬 전진·제동 후 후진·마찰 정지, DataDB 리로드 시 충돌 박스 교체와 속도 보존, Jolt 벽 충돌과 후진 이탈까지 확장했습니다. 2026-12-12 실행 결과는 0 failures입니다:

```text
godot --headless --path Game --script res://tests/smoke_input_camera.gd
```
