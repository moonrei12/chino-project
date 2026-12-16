# DATA_Schema — 데이터 형식과 로더 (DATA-001, DATA-002)

모든 테이블은 [`Game/data/*.json`](../../Game/data/)에 있습니다 (Godot에서 `res://data/`). 엔진이 프로젝트 밖 파일을 빌드에 넣지 못해서 데이터는 Game 폴더 안에 둡니다. 실제 밸런스 값이 정해지면 같은 형식으로 값만 바꿉니다.

| 파일 | 내용 | 쓰는 작업 |
|---|---|---|
| `tanks.json` | 전차 (테스트용 `tank_tiger_test`) — 기동, 포탑, 장갑, 모듈, 무기 슬롯, 좌석, 깔아뭉개기, 연료, 전조등 | TANK-*, MOUNT-*, LIGHT-001 |
| `crew.json` | 역할 4종과 더미 승무원 4명 | CREW-*, MOUNT-* |
| `weapons.json` | 전차·보병 무기, 포탄(폭발 반경/충격량 포함) | TANK-003, COMBAT-* |
| `enemies.json` | 좀비 2종(부위별 체력, 절단 효과, 깔림 폭발), 파괴 가능한 소품 | AI-*, COMBAT-002/003, DEST-002 |
| `buildings.json` | 재질, 건물(층 목록, 지지 기둥 수), 지하 구역 | MAP-003, DEST-003, WORLD-001 |
| `camera.json` | 탑다운 카메라 (`camera_topdown`) 높이·줌·추적·각도·시야 앞당김·흔들림 | CORE-004, CORE-009 |
| `effects.json` | 효과 엔진 설정(상한 스위치)과 수정 대상 키·단위·상한 | CREW-005 |
| `items.json` | 아이템·장비의 이름, 분류, 아이콘, 장비 부위, 겹침 수와 무게 | INV-002 |

## MAP-001 · LIGHT-001 사우스워크 시범 구역

`data/locations/southwark.json`은 `scenes/main/main.tscn`이 불러오는 고정 배치 설정입니다. 공통 DataDB 테이블 밖에서 읽으며 편집 후 씬을 다시 실행합니다. 원점은 지하철역 앞 교차로이며 북쪽은 -Z입니다.

| 필드 | 단위와 용도 |
|---|---|
| `id`, `seed` | 맵 ID와 Rng에서 재현할 정수 시드 |
| `half_size_m`, `tile_m`, `subdivisions` | 반폭 80m, 도로 타일 한 변 16m, 파손된 타일 한 변의 분할 수 48 |
| `damaged_road_m`, `tree_positions_m`, `bins`, `parcels` | 초기 파손 구역, 중앙 가로수, 쓰레기통, 상자 묶음의 [x, z] 좌표(m) |
| `tree_cards`, `tree_wind` | 수관의 잎 텍스처 평면 개수와 흔들림 배율 |
| `cars` | [x, z, 회전(rad), 종류] 배열. patrol, taxi, estate, burnt, van, bus |
| `cases`, `bicycles` | 여행가방과 자전거의 [x, z, 회전(rad)] |
| `cordons` | 차단선 중심 [x, z, 회전(deg), 구간 수] |
| `crater_radius_m`, `crater_depth_m`, `blast_radius_m`, `ram_speed_mps` | 지면 변형 반경 및 깊이, 주변 소품 파괴 반경(m), 충돌 시 파손 기준 속도(m/s) |
| `rubble_limit`, `effect_limit`, `decal_limit` | 동시에 유지할 물리 잔해, 일시 효과와 노면 데칼의 개수 한도 |
| `sun_energy`, `sky_energy`, `lamp_energy`, `beacon_energy`, `headlight_energy`, `flash_energy` | 태양, 환경광, 가로등, 경광등, 전조등, 충격광의 밝기 |

`godot --headless --path Game --fixed-fps 60 --script res://tests/smoke_southwark.gd`로 전차 돌파, 파손 경계 충돌, 광원 소멸, 잔해 상한과 재시작을 검사합니다.

## 공통 규칙
- 최상위에 `_meta` (table, version, note). 형식이 바뀌면 `version`을 올립니다.
- ID는 `snake_case`이며 접두어는 `tank_`, `crew_`, `crew_role_`, `wpn_`, `ammo_`, `enemy_`, `prop_`, `bld_`, `mat_`, `ug_`, `camera_`, `fxset_`, `fxkey_`, `food_`, `spc_`, `med_`, `eqp_`입니다.
- 다른 테이블 참조는 ID 문자열로 합니다 (예: `weapon_id: "wpn_mp40"`). 로더(DATA-002)가 존재 여부를 검사합니다.
- `"same_as:<id>"` 값은 같은 컬렉션(예: `enemies.json`의 `enemies` 배열)의 다른 항목에서 동일한 경로의 필드를 깊은 복사한다는 뜻입니다. 다른 컬렉션을 대상으로 삼을 수 없습니다.
- 단위: 거리 m, 속도 m/s, 시간 s, 각도 deg, 질량 kg.
- 층 번호: 지상 1층 = 0, 위층 1, 2…, 지하 -1, -2…

## 로드와 조회

`DataDB`는 시작할 때 `res://data/` 바로 아래의 모든 `.json` 파일을 읽습니다. 위 표의 파일은 모두 필수이며, 누락 파일이나 등록하지 않은 JSON 파일은 오류입니다. 스키마 정의는 [`DataSchema`](../../Game/systems/data/data_schema.gd), 파싱·검증·조회 순수 로직은 [`DataCatalog`](../../Game/systems/data/data_catalog.gd)에 있습니다. 새 테이블/필드를 추가할 때 이 문서와 `DataSchema`를 함께 갱신합니다.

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
| `tanks.json` / 5 | `tanks` / `tank_` |
| `crew.json` / 1 | `roles` / `crew_role_`, `crew` / `crew_` (`crew_role_` 제외) |
| `weapons.json` / 1 | `weapons` / `wpn_`, `ammo` / `ammo_` |
| `enemies.json` / 1 | `enemies` / `enemy_`, `destructible_props` / `prop_` |
| `buildings.json` / 1 | `materials` / `mat_`, `buildings` / `bld_`, `underground` / `ug_` |
| `camera.json` / 3 | `cameras` / `camera_` |
| `effects.json` / 1 | `effect_settings` / `fxset_`, `effect_keys` / `fxkey_` |
| `items.json` / 1 | `items` / `food_`, `spc_`, `med_`, `eqp_`, `ammo_`, `tank_` |

- 루트는 객체, 각 컬렉션은 객체 배열이어야 합니다. 빈 컬렉션도 허용하지만 참조 대상이 사라지면 참조 검증에 실패합니다.
- `_meta.table`은 파일명과 일치해야 하며 `_meta.version`은 위 지원 버전과 정확히 일치하는 정수, `_meta.note`는 비어 있지 않은 문자열입니다. 자동 버전 마이그레이션은 하지 않습니다.
- 컬렉션 항목 ID는 전역에서 유일하며 `^[a-z][a-z0-9]*(_[a-z0-9]+)*$`와 해당 접두어를 만족해야 합니다. 모듈·좌석·사지·조명의 중첩 `id`는 지역 이름이며 전역 참조 대상이 아닙니다.
- `DataSchema.record_shape()`에 나열한 필드가 기본적으로 필수입니다. `?` 접미사가 붙은 정의는 선택 필드입니다(실제 JSON 키에는 `?`를 쓰지 않습니다). 모르는 필드/컬렉션은 오타로 처리합니다. 항목 내부의 `_` 시작 필드는 문자열 주석으로 허용하며 그 안의 `same_as:` 문자열은 해석하지 않습니다.
- 선택 필드: 전차의 `source`, `engine_hp`, `armor_profile`, `hit_side_damage_mult`, 무기 슬롯의 `ammo`; 무기의 타입별 필드와 `arc_deg`; 소품의 `on_destroyed`; 건물의 `basement_access`. 선택 객체가 있으면 그 내부 필수 필드도 검사합니다. tanks 버전 4부터 `main_gun`, `fire_control`, `audio`, `turret.elevation_rate_dps`는 필수입니다.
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

## 아이템·장비 아이콘 (INV-002)

[`items.json`](../../Game/data/items.json)은 `_meta.table`이 `items`이고 `_meta.version`이 1입니다. `DataDB.get_records("items")`로 목록을, `DataDB.get_record("food_canned")`로 한 항목을 조회합니다.

| `items[]` 필드 | 형식과 제약 |
|---|---|
| `id` | 전역 고유 ID. `ammo_`와 `tank_`는 기존 `ammo`, `tanks` 컬렉션과 접두어를 공유합니다. |
| `name` | 비어 있지 않은 한국어 표시 이름 |
| `category` | `food_` → `food`, `spc_` → `special` 또는 `material`, `med_` → `medicine`, `eqp_` → `equipment`, `ammo_` → `ammo`, `tank_` → `tank_supply` |
| `icon` | `res://assets/icons/items/<id>.png`. 원본이 없는 경우에만 같은 폴더의 `_missing.png`를 지정합니다. |
| `slot` | `eqp_`에만 필수. `head`, `body`, `hands`, `feet`, `waist`, `back`, `accessory`, `weapon_attach` 중 하나 |
| `stack?` | 한 칸에 쌓을 수 있는 개수 또는 발수. 양의 정수 |
| `weight_kg?` | 양수. 탄약과 건전지는 `stack` 한 묶음의 무게이며 나머지는 한 개의 무게입니다. |

기획 v19에서 제안 단계이거나 정해지지 않은 수치는 생략합니다. 전차 보급품의 점유 칸 수는 겹침 수에 포함하지 않습니다. 건전지(`eqp_battery`)는 전자 장비용 소모품으로, `accessory`는 아이콘 분류에만 씁니다.

`DataCatalog`가 ID와 아이콘 경로의 대응을 검사하고 `DataDB`는 교체 전에 `Texture2D` 리소스의 존재를 확인합니다. 에디터에서는 PNG 원본도 확인합니다. [아이콘 테스트](../../Game/tests/test_items_icons.gd)는 256×256 크기, 알파와 밉맵, 누락 시 이전 데이터 보존을 검사합니다. 게임용 PNG는 무손실로 임포트하며 UI는 프로젝트 기본 선형 필터를 따릅니다.

## 차체 기동 (TANK-001)

`tanks.json` 버전 3에서 도입한 `hull` 필드는 버전 5에도 모두 필수입니다. 실제 주행은 아래 TANK-009 절을 따릅니다.

| 필드 | 단위 / 제약 | 용도 |
|---|---|---|
| `max_speed_mps` | m/s, 양수 | 전진 최고 속도 |
| `reverse_speed_mps` | m/s, 0 이상 | 후진 최고 속도. 0이면 후진 불가 |
| `accel_mps2` | m/s², 양수 | 평지 구동 토크를 정하는 가속 상한 |
| `brake_mps2` | m/s², 양수 | 제동 목표값. 관성 감속 시 브레이크 비율의 기준 |
| `turn_rate_dps` | deg/s, 양수 | 정지 상태의 목표 선회 속도 |
| `yaw_accel` | rad/s², 양수 | TANK-009 이후 미사용(참조용) |
| `pivot_turn` | bool | 정지 중 제자리 선회 허용 |
| `friction_decel_mps2` | m/s², 양수 | 전후진 입력이 없을 때 궤도 마찰 감속 |
| `moving_turn_reduction` | 0~1 | 최고 속도에서 선회 속도를 줄이는 비율 |
| `collision_size_m` | 양수 3개, m | 차체 박스의 로컬 X/Y/Z 전체 크기 |
| `collision_center_m` | 유한 수 3개, m | 모델 원점에 대한 박스 중심의 로컬 X/Y/Z 좌표 |

TANK-001의 `TankDriveModel`과 단위 테스트는 기존 조작감의 비교 기준으로 남아 있습니다. `hull`의 1.742 m/s² 가속과 26°/s 선회는 TigerI.asset, 5.0 m/s² 제동과 1.8 m/s² 관성 감속은 셔먼 TigerDrive 기본값에서 가져왔습니다. `moving_turn_reduction` 0.44는 12.61 m/s에서 횡가속도 약 3.2 m/s²를 목표로 정했습니다.

## TANK-009 · Jolt 궤도 주행

`tanks.json` 버전 5부터 모든 전차에 `jolt_drive`와 아래 하위 필드가 필수입니다. 기존 `mass_kg`, `hull`, `suspension`, `running_gear`는 계속 읽습니다. 수치는 테스트용 Tiger 기준입니다.

### 원본에서 가져온 동작

[Jolt Physics](https://github.com/jrouwe/JoltPhysics)의 `Jolt/Physics/Vehicle` 소스와 `Samples/Tests/Vehicle/TankTest.cpp`를 참조했습니다. 저작권은 2021 Jorrit Rouwe에게 있으며 MIT 전문은 `Game/THIRD_PARTY_NOTICES.md`에 있습니다.

1. `TankController._integrate_forces`에서 `VehicleTrack`의 각 감쇠를 먼저 적용합니다. `Model/Tiger/Hull2/Wheel_L_01..08`, `Wheel_R_01..08`의 최초 로컬 위치에 최대 압축 거리를 더한 지점에서 차체 아래로 레이를 쏩니다. 자기 RID는 제외합니다. 시각 바퀴의 이동은 다음 레이 원점에 영향을 주지 않습니다.
2. `InputRouter.tank_movement()`의 y는 부호 있는 스로틀, x는 우선회가 양수입니다. `TankTest`처럼 직진 비율은 (1, 1), D 제자리 선회는 (1, -1), A는 (-1, 1)이며 선회할 때 안쪽 궤도 비율을 낮춥니다. 반대 입력은 저속에 도달할 때까지 스로틀 0과 브레이크 1을 줍니다.
3. `TrackedVehicleController::PostCollide` 순서로 기어 방향에서 가장 빠른 궤도와 차동비·기어비로 엔진 RPM을 계산합니다. 클러치가 열리면 자동변속 중 스로틀을 끊고 엔진만 감쇠합니다. `VehicleEngine::GetTorque`처럼 `rpm / max_rpm`을 선형 보간해 최대 토크와 스로틀에 곱합니다. 자유 회전은 토크를 엔진 관성으로 나눠 적분합니다.
4. `VehicleTransmission::Update`의 후진 음수, 중립 0, 전진 양수 기어를 사용합니다. 양 궤도가 같은 방향이고 접지·연결된 경우에만 상향 변속합니다. 저회전에서 하향 변속하고 무입력이면 중립까지 내립니다. 중립 출발은 변속 대기 없이 클러치를 체결합니다. 틱 안에 남은 시간은 다음 단계로 넘깁니다.
5. 클러치·기어비·차동비·좌우 비율을 곱한 토크로 구동륜 각속도를 바꿉니다. 양쪽 관성을 공통 축에 투영해 동기화하고 제동합니다. 궤도가 잠기면 남은 제동 충격량을 접지한 바퀴에 나눕니다.
6. `VehicleConstraint`의 법선 지지력부터 계산한 뒤 `SolveLongitudinalAndLateralConstraints`처럼 종방향 반작용을 구동륜에 반영하고 횡방향을 풉니다. 각 방향의 누적 임펄스를 바퀴별 `±μ × 법선 임펄스`로 제한합니다.

### 단순화한 부분

- Godot 4.8은 내장 Jolt의 차량 제약을 노출하지 않습니다. `JoltTrackedVehicleModel`은 월드 좌표에서 선속도와 각속도를 예측하고 접지점별 유효 질량으로 마찰을 반복 계산합니다. `custom_integrator`에서 프로젝트 중력을 한 번 적용하고, 접지점마다 합산 임펄스 한 번을 전달합니다. 차체 충돌은 Jolt가 풉니다. 접지면은 정지해 있다고 가정하고 움직이는 발판의 상대속도·반작용, 재질 혼합, 이전 틱의 임펄스 재사용과 별도 위치 제약은 생략했습니다.
- 스프링은 접지 여부와 무관하게 전체 바퀴 수로 차체 질량을 나눈 `m`을 씁니다. `ω = 2πf`, `k = mω²`, `c = 2mζω`이며 휴지 위치에 `m|g|` 예압을 줍니다. 압축 차에 안티롤 계수를 곱해 더하고 뻗을 때 감쇠 배율을 적용합니다. 지면과 차체 상향 벡터의 내적으로 보정한 하중을 0~정적 하중의 4배로 제한합니다. 단단한 압축 끝단 제약은 이동 한계와 하중 상한으로 근사합니다.
- 원본 `WheelTV`의 마찰 계수는 고정입니다. 요청한 슬립 반응은 `WheeledVehicleController.cpp`의 `WheelWV`를 바탕으로 추가했습니다. 종슬립은 `|구동륜 표면 속도 − 접지점 종속도| / max(|종속도|, 속도 하한)`, 횡슬립각은 `atan2(|횡속도|, 같은 분모)`의 도 단위입니다. 제자리 선회 중에는 엇갈린 바퀴의 종속도를 궤도 중심선에서 계산하고 회전에 의한 횡미끄럼을 허용합니다. 구동 임펄스 초깃값을 접지점에 균등 배분해 바퀴 계산 순서에 따른 편향을 줄입니다.
- 원본 궤도 제어기는 연결된 엔진 RPM을 직접 맞춥니다. 여기에 클러치 강도와 최대 RPM까지의 각속도 여유를 곱한 전달 토크 상한을 추가했습니다. `hull` 한계는 구동 토크를 제한합니다. 충돌·내리막처럼 외력이 있는 경우에는 설정 속도를 넘을 수 있습니다. 무입력 감속은 `friction_decel_mps2 / brake_mps2`만큼 제동하고 정지 부근에서 전부 잠급니다.
- `TankController.motion_sampled`는 기존 인수로 직전 물리 결과의 전방 속도와 상향 축 각속도를 보냅니다. `tracks_sampled(left_mps, right_mps, delta)`는 궤도별 실제 표면 속도를 보냅니다. 주행 중 데이터 리로드는 기어·각속도와 시각 위상을 보존합니다.

### 수치 출처와 조정

| 필드 | 제약과 Tiger 값 | 출처와 조정 이유 |
|---|---|---|
| `center_of_mass_y_m` | 양수, 충돌체 중심 미만, 0.45 m | TankTest의 낮은 질량 중심을 적용했습니다. 57,000 kg을 유지하고 기존 3.56 × 1.8 × 6.3 m 박스 중심만 y=1.2 m로 올려 바닥에 0.30 m 여유를 둡니다. |
| `pivot_threshold_mps`, `inner_track_ratio` | 양수 0.1 m/s, (0, 1] 범위의 0.6 | TankTest의 반대 입력 전환 문턱을 선회에도 적용해 관성 주행 중 돌지 않게 합니다. 주행 선회에서는 속도에 따라 안쪽 비율을 높입니다. |
| `engine.min_rpm`, `max_rpm`, `max_torque_nm` | 모두 양수, 500~4000 RPM, 1150 N·m | 궤도 제어기 기본 RPM을 유지하고 무거운 차체의 고단 가속을 위해 500 N·m에서 올렸습니다. |
| `engine.torque_curve`, `inertia_kg_m2`, `angular_damping` | [0, 0.8], [0.66, 1], [1, 0.8], 양수 0.5 kg·m², 0 이상 0.2/s | VehicleEngine 기본값입니다. |
| `transmission.gear_ratios`, `reverse_gear_ratios` | 비어 있지 않은 양수 배열 [4, 3, 2, 1.5]과 음수 배열 [-4, -3] | 원본 4단 1.0을 1.5로 바꿔 12.61 m/s에서 최대 RPM에 가깝게 합니다. 후진은 2.22 m/s로 제한합니다. |
| `shift_down_rpm`, `shift_up_rpm` | 1000, 3500. 최저 < 하향 < 상향 < 최고 RPM | TrackedVehicleController 기본값입니다. |
| `switch_time_s`, `clutch_release_time_s`, `switch_latency_s` | 모두 0 이상, 0.15 / 0.18 / 0.5 s | 기어 교체 중 클러치 해제, 선형 체결, 다음 변속 대기 순입니다. 기본 0.5 / 0.3 / 0.5 s에서 앞 두 구간을 줄여 가속 공백을 줄였습니다. |
| `clutch_strength` | 양수 45 kg·m²/s | 10에서 올려 고단에서 목표 속도에 도달하게 합니다. |
| `tracks.inertia_kg_m2`, `angular_damping` | 양수 240 kg·m², 0 이상 0.05/s | 궤도당 관성을 10에서 높여 틱마다 발생하는 회전 속도 변화를 줄이고 감쇠는 0.5/s에서 낮춰 관성 감속을 제동으로 조절합니다. |
| `tracks.max_brake_torque_nm`, `differential_ratio` | 양수 79000 N·m, 11.5 | 기본 15000, 6에서 조정했습니다. 구동륜 반지름 0.535 m와 양쪽 궤도 관성을 포함해 약 5 m/s²를 제동하고 4단에서 최고 속도를 냅니다. |
| `wheel_friction.longitudinal`, `lateral_deg` | 종슬립 비율과 횡슬립각(0~90°)에 따른 0 이상 마찰 계수 | WheelWV의 0.06, 3° 피크 위치를 유지했습니다. 정지 계수는 0.85 / 0.7, 90° 횡마찰은 0.4로 설정해 15° 경사에서 정지합니다. |
| `pivot_lateral_scale`, `slip_speed_floor_mps`, `solver_iterations` | (0, 1] 범위의 0.1, 양수 0.001 m/s, 양의 정수 8 | 제자리 선회의 횡마찰 한도, 영속도 분모 보호, 틱당 종·횡 반복 횟수입니다. |

곡선은 유한한 음이 아닌 [x, y] 쌍을 두 개 이상 가지며 x는 0에서 시작해 엄격히 증가합니다. 토크 곡선은 마지막 x가 1이고 y는 0~1입니다. 범위 밖은 끝값을 씁니다. `suspension`의 압축 0.14 m, 드룹 0.045 m, 1.55 Hz, 감쇠비 0.78은 TANK-007을 유지합니다. `hull.yaw_accel`은 **TANK-009 이후 미사용(참조용)** 입니다. 각가속도는 접지점의 모멘트로 결정됩니다.

### 검증

`test_jolt_tracked_vehicle.gd`는 동일한 접지 임펄스를 평면 위 상자 관성 모델에 적분합니다. 60 Hz에서 출발 1초 후 1.658 m/s, 전진 12.610 m/s, 후진 2.220 m/s, 관성 감속 1.829 m/s², 제동 5.046 m/s²를 측정했습니다. 30/60/144 Hz로 5초 가속 후 1초 타력 주행 시 속도 차 0.064 m/s, 거리 차 0.323 m로 허용치 0.15 m/s, 0.5 m 이내였습니다. 15° 종·횡경사 정지, 좌우 선회, 미접지와 마찰 한도도 검사합니다.

`smoke_input_camera.gd`는 실제 씬과 입력 이벤트로 구동·제동·벽 충돌·후진, 차체와 바퀴의 단차 응답, 좌우 구동륜 속도에 따른 회전·UV, 사격 반동과 조준, 카메라와 조정 패널을 확인합니다. Godot 4.8 헤드리스에서 단위 테스트 110개와 스모크가 통과했습니다.

| 실제 씬 측정 항목 | 허용 범위 | 측정값 |
|---|---|---|
| 정지 300틱 최대 수평 이동 | 50 mm 미만 | 0.111 mm |
| 같은 구간 최대 높이 변화 | 1 mm 미만 | 0.0062 mm |
| 같은 구간 최대 자세각 변화 | 0.05° 미만 | 0.001824° |
| 별도 15° 경사면 300틱 최대 이동 | 10 mm 미만 | 0.458 mm |
| D 우선회 속도와 정지 후 위치 변화 | 26 ± 2°/s, 10 mm 미만 | 26.021°/s, 5.693 mm |
| 주행·충돌·반동 중 차체 위쪽과 월드 Y축 내적 최솟값 | 0.9 초과 | 0.99851 |

## 포탑 조준과 사격 (TANK-002, TANK-003 사격 부분)

`tanks.json` 버전 4의 `turret`는 `turn_rate_dps`(19°/s), `elevation_rate_dps`(12°/s), `elevation_min`(-8°), `elevation_max`(15°)를 모두 요구합니다. `TurretAimModel`은 차체 로컬 -Z 기준 yaw를 `atan2(-x, -z)`로 계산하고 ±180°를 래핑해 일정 속도로 최단 회전합니다. 차체 회전은 포탑에 그대로 상속됩니다. yaw 적용 후 포탑 로컬에서 `atan2(y, 수평거리)`로 부앙을 계산하며, Godot X축 양의 회전이 포를 올립니다. `aim_error_deg`는 yaw 오차와 제한 전 부앙 오차 중 큰 값이므로 부앙 한계 밖의 목표도 구분할 수 있습니다. 탄도 보정은 생략했습니다.

`main_gun`의 모든 필드는 필수입니다. Unity 정의의 0 override는 기본값 유지이므로 주퇴 주기와 차체 반동에 원본 기본값을 명시했습니다.

| 필드 | 단위 / 제약 | 현재 값과 용도 |
|---|---|---|
| `reload_s`, `minimum_reload_s` | s, 양수 | 6, 0.1. 큰 값을 실제 재장전 시간으로 사용 |
| `recoil_m` | m, 0 이상 | 0.23. 주퇴 최대 거리 |
| `recoil_cycle_s`, `recoil_kick_s` | s, 양수 | 0.72, 0.055. 전체 주기와 주퇴 구간 상한 |
| `recoil_kick_cycle_ratio` | 0 < 값 < 1 | 0.3. `kick = min(recoil_kick_s, cycle * ratio)` |
| `recoil_initial_ratio` | 0~1 | 0.08. 발사 순간의 주퇴 비율 |
| `hull_recoil_velocity_mps` | m/s, 0 이상 | 0.82. 포구 반대 방향의 임펄스 크기 산정 |
| `hull_recoil_decay_per_s` | 1/s, 양수 | 8. TANK-009 이후 미사용(호출 호환용) |
| `muzzle_flash_s` | s, 양수 | 0.08. 포구광 지속 시간 |
| `muzzle_flash_energy`, `muzzle_flash_range_m` | 0 이상 / m, 양수 | 8, 12. Godot용 OmniLight 밝기·범위 |
| `muzzle_flash_color` | RGB 배열, 각 0~1 | `[1, 0.65, 0.25]`. Godot용 화염색 |
| `cannon_volume` | 0~1 | 0.85. 발사 순간 AudioStreamPlayer3D 1회 재생 |
| `cannon_audio_range_m`, `cannon_audio_unit_size_m` | m, 양수 | 350, 20. Godot용 공간 음향 감쇠 설정 |
| `muzzle_velocity_mps` | m/s, 양수 | 773. 원본 정의 수치 보존, 현재 레이캐스트에서는 사용하지 않음 |

`GunModel.recoil_at(t)`는 `t=0`에서 0, `t=kick`에서 최대 거리, `t>=cycle`에서 0입니다. 주퇴는 `distance * (1 - (1 - t/kick)^3)`, 복좌는 `distance * (1 - smoothstep(0, 1, (t-kick)/(cycle-kick)))`입니다. `try_fire_main()` 직후의 포즈만 원본처럼 `distance * recoil_initial_ratio`로 시작합니다. `reload_remaining`과 `reload_progress`(0=재장전 시작, 1=발사 가능)를 HUD용으로 공개하며 노드도 `reload_progress`를 전달합니다. 데이터 핫 리로드는 남은 재장전 시간을 초기화하지 않습니다.

`fire_control`은 `stationary_cone_deg=2.46`, `moving_cone_deg=25`, `turret_turning_cone_deg=3.44`, `grow_dps=150`, `shrink_dps=105`와 `moving_speed_threshold_mps=0.3`, `turning_threshold_dps=1`을 요구합니다. 속도·선회 문턱은 0 이상, 변화율은 양수, 원뿔 반각은 0 이상 90° 미만입니다. 이동 또는 차체 선회 → 이동 원뿔, 포탑만 선회 → 포탑 원뿔, 나머지 → 정지 원뿔 순서로 선택하고 변화율로 보간합니다. 원본의 상태 확정 대기·승무원/손상/AI 보정은 적용하지 않습니다.

`weapons.json` 형식은 버전 1을 유지합니다. 기존 `range_m`, `spread_deg`, `rpm`을 사용하며, `wpn_mg34_coax`는 원본 동작에 맞게 350m, 0.18°, 600 RPM(초당 10발)으로 조정했습니다. 원뿔 반각 `spread_deg`는 0 이상 90° 미만으로 검증합니다. 주포 사거리는 `wpn_88mm_kwk36.range_m=120`이며 주포 퍼짐은 무기 레코드의 고정 퍼짐 대신 전차 `fire_control`을 사용합니다. 동축은 남은 쿨다운을 보존해 프레임 분할에 상관없이 같은 발사 간격을 유지하며 긴 틱에서는 필요한 발수를 처리합니다. 기관총 탄창·탄약 소비는 아직 적용하지 않습니다.

`tank_weapons.gd`는 `InputRouter.mouse_ground_position()`과 전차 모드의 좌클릭/우클릭을 처리합니다. 짧은 좌클릭은 요청을 저장해 물리 틱에서 처리하고, 누르고 있으면 재장전 완료 후 다시 발사합니다. 분대 모드에서는 조준·발사를 하지 않으며, 일시정지에서는 타이머도 멈춥니다. 초기 탄종은 main 슬롯 `ammo` 배열의 첫 ID입니다. 탄종 선택·피해 처리는 COMBAT-001 이후 작업입니다.

퍼짐은 `Rng.stream("weapons")`에서 균일 원판 샘플 두 개를 얻어 실제 포구 방향에 적용합니다. 주포·동축 모두 Muzzle에서 자신의 차체 RID를 제외한 월드 레이캐스트를 실행합니다. 충돌이 있을 때만 `Weapons.shell_impact(position: Vector3, normal: Vector3, ammo_id: String)` 또는 `Weapons.coax_hit(position: Vector3, normal: Vector3)`을 내보냅니다. `main_fired`, `coax_fired`는 명중 여부와 무관한 발사 알림입니다. 피해·관통·폭발·동축 사운드는 처리하지 않습니다.

차체 반동은 `TankController.apply_recoil_velocity(pulse, decay_per_s)`로 전달합니다. TANK-009에서는 포구의 실제 위치에 질량×속도 임펄스를 적용합니다. 피치와 롤은 질량 중심과 관성에 따라 발생하고 접지 마찰과 서스펜션이 감쇠합니다. 시각·음향 연출에는 짧은 포구광과 단일 공간 음향을 사용합니다.

검증은 `test_turret_aim_model.gd`(축 부호, 최단 래핑, 속도·부앙 제한, 차체 상속), `test_gun_model.gd`(재장전, 주퇴 경계·발사 포즈, 동축 간격·프레임 분할, 시드 퍼짐, 핫 리로드), `test_data_db.gd`(필수 필드·범위)와 `smoke_input_camera.gd`(실제 마우스 조준·좌우클릭·명중 시그널·반동·광원·음향·일시정지·재장전 후 재발사)로 수행합니다.
2026-12-12 Godot 4.8 헤드리스 검증: 임포트 종료 코드 0, 전체 단위 테스트 **65 passed, 0 failed**, 입력/카메라/기동/사격 스모크 **0 failures**. 제한된 실행 환경의 인증서 저장소 읽기 오류는 있었으나 검증은 정상 완료했습니다. `.uid`는 Godot 임포트로 생성했습니다.

## 궤도 UV와 바퀴 회전 (TANK-008)

`tanks.json` 버전 4는 각 전차에 다음 `running_gear` 객체를 필수로 추가합니다. 수치는 `tank_tiger_test` 기준입니다.

| 필드 | 단위 / 제약 | 값 / 용도 |
|---|---|---|
| `track_width_m` | m, 양수 | 2.84 — 좌우 궤도 중심 간격 |
| `roadwheel_radius_m` | m, 양수 | 0.415 — 좌우 전륜 8개씩 |
| `sprocket_radius_m` | m, 양수 | 0.535 — 앞 구동륜 |
| `idler_radius_m` | m, 양수 | 0.495 — 뒤 유도륜 |
| `wheel_rotation_sign` | -1 또는 +1 | -1 — 전진 거리의 부모 공간 X축 회전 부호 |
| `track_uv_per_m` | UV/m, 양수 | 0.475 — 이동 1 m당 텍스처 오프셋 크기 |
| `track_uv_axis` | `u` 또는 `v` | `v` — 궤도 길이 방향 UV축 |
| `track_uv_sign` | -1 또는 +1 | -1 — 전진 시 UV 오프셋 부호 |

폭과 반지름은 Unity `TigerDrive.cs` / `TigerTrackVisuals.cs`에서 가져왔습니다. TANK-009부터 `TrackVisuals`는 양쪽 구동륜의 각속도에 구동륜 반지름을 곱한 `tracks_sampled` 값을 사용합니다. 바퀴 잠김이나 슬립이 있으면 차체 이동 거리와 궤도 주행 거리가 달라질 수 있습니다.

`TrackMotionModel`은 좌우 부호 있는 누적 거리를 각각 64비트 float로 적분합니다. 바퀴는 `부호 × 거리 / 반지름`을 TAU로 감싼 라디안, UV는 `부호 × 거리 × track_uv_per_m`을 1로 감싼 오프셋입니다. `TrackVisuals`는 최초 basis에 X축 회전을 곱해 바퀴 피벗과 위치를 유지합니다. 궤도 표면 재질은 좌우·전차 인스턴스마다 복제하고 원본 텍스처와 노멀 맵을 보존합니다. DataDB 리로드는 누적 거리를 유지하며 새 보정값을 적용합니다.

현재 GLB의 `Track_L` 바닥 안쪽 가장자리는 `(z, v) = (-2.110003, -3.875553)`에서 `(1.701173, -2.068388)`로 이어집니다. 따라서 `Δv / Δz ≈ 0.474175 UV/m`이며, 오른쪽 바닥도 약 0.474~0.476입니다. 상부와 굴곡 구간은 UV 밀도가 조금 달라 0.475를 바닥 접지 구간 기준 근사값으로 사용합니다. 양쪽 모두 U는 폭, V는 길이 방향이고 V의 진행 방향도 같습니다. 전진 중 바닥 궤도 무늬는 차체에 대해 +Z로 움직여야 하므로 재질 오프셋은 음수 V입니다. 바퀴의 바닥점도 음수 X 회전으로 +Z 이동합니다. GLB나 UV를 교체하면 이 비율과 두 부호를 다시 확인해야 합니다. 이 구현은 고정 궤도 메시의 UV 이동이며 서스펜션 변형이나 개별 링크 이동은 포함하지 않습니다.

2026-12-12 Godot 4.8 검증: 전체 **64 passed, 0 failed**, 입력 스모크 **0 failures**. `test_track_motion_model.gd`는 전후진·정지, 양방향 제자리 선회, 주행 선회, 반지름별 각도, UV축·부호·랩핑, 프레임 분할, 리로드, 장거리 적분 정밀도를 검사합니다. 입력 스모크는 20개 바퀴의 실제 회전·피벗, 좌우 UV, 관성 주행·후진·벽 충돌 정지, 재로드 시 위상 보존과 전차별 재질 독립성을 검사합니다. 헤드리스 실행에서 환경의 로그 경로 쓰기/루트 인증서 경고가 있었으나 테스트 종료 코드는 모두 0입니다. 화면상 애니메이션의 육안 검수는 별도입니다.

## 독립 서스펜션 (TANK-007)

`tanks.json` 버전 4는 전차에 필수 `suspension` 객체를 추가합니다. 모든 수치는 유한값이며 아래 필드는 모두 필수입니다.

| 필드 | 단위 / 제약 | 티거 값 / 용도 |
|---|---|---|
| `wheels_per_side` | 양의 정수 | 8, 좌우 총 16개 바퀴 |
| `wheel_radius_m` | m, 양수 | 0.415, 바퀴 반지름 |
| `tread_contact_padding_m` | m, 0 이상 | 0.105, 궤도 접지 두께 |
| `maximum_compression_m`, `maximum_droop_m` | m, 양수 | 0.14 / 0.045, 바퀴 Y 이동 한계 |
| `frequency_hz`, `damping_ratio` | 양수 | 1.55 Hz / 0.78, 바퀴 스프링 응답 |
| `maximum_spring_load` | 양수 | 4, 정적 하중 배수 상한 |
| `rebound_damping_scale`, `anti_roll_strength` | 0~1 | 1 / 0.15, 반발 감쇠·좌우 하중 이동 |
| `maximum_ground_angle_deg` | deg, 0 초과 90 미만 | 60, 접지로 인정할 최대 경사 |
| `minimum_normal_alignment` | 0 초과 1 이하 | 0.25, 지면 법선과 프로브 상향 축의 최소 내적 |
| `visual_response` | 1/s, 양수 | 24, 바퀴 높이 지수 보간 응답 |
| `accel_pitch_deg_per_mps2` | deg/(m/s²), 0 이상 | 1.2, 종가속도 → 피치 (Godot 체감 조정값) |
| `lateral_roll_deg_per_mps2` | deg/(m/s²), 0 이상 | 1.5, 횡가속도 → 롤 (Godot 체감 조정값) |
| `max_pitch_deg`, `max_roll_deg` | deg, 0 초과 90 미만 | 34 / 24, 시각 회전 절댓값 상한 |
| `recoil_pitch_kick_dps` | deg/s, 0 이상 | 12, 주포 발사 시 피치 각속도 추가 (Godot 체감 조정값) |

`SuspensionModel`은 히트 거리·법선 정렬값에서 압축을 구합니다. `compression = clamp(maximum_compression - distance + (wheel_radius + padding) / alignment, -droop, maximum_compression)`이며 미접지는 `-droop`입니다. TANK-009는 이 접지 판정과 압축량을 바퀴별 스프링과 시각 높이에 함께 사용합니다.

`Suspension` 노드는 바퀴의 휴지 위치를 캐시하고 `position.y`에 압축량을 더합니다. 차체와 포탑은 물리 자세를 그대로 따릅니다. 이전 시각 모델과 그 단위 테스트는 보존합니다. `visual_response`, `accel_pitch_deg_per_mps2`, `lateral_roll_deg_per_mps2`, `max_pitch_deg`, `max_roll_deg`, `recoil_pitch_kick_dps`는 TANK-009 이후 미사용(참조용)입니다.

## 카메라와 PC 입력 (CORE-003, CORE-004, CORE-009)

`camera.json`의 `cameras` 배열에는 메인 씬이 사용하는 `camera_topdown` 레코드가 있습니다. 아래 필드는 모두 필수이며 숫자는 유한값이어야 합니다.

CORE-010의 F2 카메라 조정 패널은 변경값을 즉시 미리보기하며, 저장 시 `camera_topdown`의 편집 대상 필드만 갱신합니다. 다른 필드·레코드·`_meta`와 키 순서는 보존하고 탭 들여쓰기로 직렬화합니다. 쓰기 전에 다른 데이터 파일과 함께 `DataCatalog`로 스키마·참조·카메라 제약을 검증하며, 실패하면 파일을 쓰지 않고 빨간 오류를 표시합니다. 성공한 저장은 `DataDB.reload()`까지 확인합니다. `되돌리기`는 파일값, `기본값`은 게임 시작 시 DataDB 값으로 복구하며, 테스트는 주입한 임시 저장 경로를 사용합니다. 패널에서 시작한 마우스 누름은 놓을 때까지 사격 폴링을 차단하며, 패널 위 조준·휠 줌·분대 명령도 차단합니다. WASD와 F2는 계속 사용할 수 있습니다.

| 필드 | 단위 / 제약 | 용도 |
|---|---|---|
| `default_height_m` | m, 양수 | 시작 시 대상보다 높은 상대 고도 (24m, 사우스워크 탑다운) |
| `min_height_m`, `max_height_m` | m, 양수 | 줌 한계 8~34m. `min <= default <= max` |
| `zoom_step_m` | m, 양수 | 휠 1칸당 고도 변화. 위로 확대, 아래로 축소 |
| `follow_speed` | 1/s, 양수 | 추적 보간 가중치 `1 - exp(-follow_speed * delta)` (12) |
| `pitch_deg` | deg, `0 < 값 < 90` | 수평에서 아래로 기울인 고정 각도 (62도, 탑다운) |
| `yaw_deg` | deg, 유한 숫자 | 화면 고정 요 (26도). 카메라는 대상 기준 `회전(Y, yaw) × (0, h, h/tan(pitch))` 위치에서 `(-pitch, yaw, 0)`으로 내려다봅니다 |
| `fov_deg` | deg, 1~179 | Camera3D 시야각 (55도, 원근감) |
| `look_ahead_mouse_max_m` | m, 0 이상 | 마우스 방향 최대 앞당김 (4m), 0이면 끔 |
| `look_ahead_mouse_deadzone_m` | m, 0 이상 | 전차와 마우스 지면 좌표의 XZ 거리가 이 값 이하면 앞당김 없음 (2m) |
| `look_ahead_mouse_full_distance_m` | m, 양수, deadzone보다 큼 | 최대 앞당김에 도달하는 거리 (20m), 데드존부터 선형 비례 |
| `look_ahead_velocity_factor` | s, 0 이상 | 수평 속도에 곱할 앞당김 시간 (0.15s) |
| `look_ahead_velocity_max_m` | m, 0 이상 | 속도 성분 최대 길이 (3m) |
| `look_ahead_total_max_m` | m, 0 이상 | 마우스+속도 합산 최대 길이 (5m) |
| `look_ahead_speed` | 1/s, 양수 | 앞당김의 독립 지수 보간 속도 (8) |
| `shake_max_offset_m` | m, 0 이상 | trauma=1일 때 최대 이동 길이 (0.5m), 0이면 이동 흔들림 끔 |
| `shake_max_roll_deg` | deg, 0 이상 | trauma=1일 때 최대 roll (0.3도), 0이면 회전 흔들림 끔 |
| `shake_decay_per_s` | 1/s, 양수 | trauma 선형 감쇠율 (1.8), 0에 도달하면 흔들림 종료 |
| `shake_frequency_hz` | 1/s, 양수 | 고정 시드 노이즈의 시간 진행 속도 (24) |
| `fire_shake_strength` | 0~1 | 주포 1회 발사 시 더할 trauma (0.55) |

`TopdownCameraModel`은 설정을 주입받는 RefCounted 순수 로직입니다. `look_ahead_offset(tank_pos, mouse_pos_or_null, velocity)`는 지면 XZ에서 마우스와 속도 오프셋을 계산하고 합산 길이를 제한합니다. `step(focus, tank_pos, mouse_pos_or_null, velocity, delta)`는 전차 중심 추적과 앞당김을 각각 지수 보간하며, 반환하는 focus에는 앞당김이나 흔들림이 섞이지 않습니다. 입력이 일정한 구간의 프레임 분할 결과는 같습니다. null 마우스는 마우스 성분만 0으로 복귀시키며 이동 성분은 유지합니다.

노드의 공개 `shake(strength: float)`는 모델의 trauma를 누적해 0~1로 제한합니다(음수 입력은 무시). 모델은 delta로 trauma를 선형 감쇠하고 `최대 이동량 * trauma² * 노이즈`를 계산합니다. 렌더 전용 `FastNoiseLite`의 seed=0, frequency=1은 고정이며 누적 시간과 축별 채널로 샘플링해 게임플레이 Rng를 소비하지 않습니다. 이동 벡터는 최대 길이를 제한하며 roll에도 trauma²를 곱합니다. 노드는 `_focus + look_ahead + 고도/각도 오프셋 + shake_offset()`을 최종 위치로 적용하고 yaw는 항상 `yaw_deg`로 고정합니다. 마우스→지면 투영은 Camera3D 변환을 그대로 쓰므로 요 회전 후에도 정확하며, 스모크 테스트가 화면 중앙→초점, 지면→화면→지면 왕복을 확인합니다.

`topdown_camera.gd`는 `InputRouter.mouse_ground_position()`을 사용하며 헤드리스, 창 포커스 없음, 뷰포트 밖 마우스 또는 null 교점은 마우스 앞당김을 해제합니다. `CharacterBody3D.velocity` 또는 `RigidBody3D.linear_velocity`를 사용하고 일반 Node3D는 위치 차분으로 속도를 구합니다. 휠/핫 리로드의 delta=0 갱신은 차분 기준을 소비하지 않습니다. 대상 교체 시 추적 중심과 앞당김을 초기화합니다. 대상의 `Weapons` 자식에 `main_fired` 시그널이 있으면 연결해 `fire_shake_strength`를 적용하며, 신호 인수는 무시합니다. 노드/신호가 없으면 동작을 생략하고 대상·Weapons 교체 시 이전 연결을 해제합니다.

DataDB의 `data_reloaded` 시 현재 줌을 보존하면서 새 범위로 제한하고 앞당김도 새 합산 한계로 제한합니다. 메인 씬의 Camera는 Tiger를 추적합니다. `cutaway_height`는 월드 Y 기준 속성만 노출합니다 (`INF`는 제한 없음). 실제 층별 가림 처리는 WORLD-001 범위입니다.

입력 키와 마우스 버튼 매핑은 `project.godot`의 `[input]`에 있습니다. WASD/좌·우클릭/Tab/숫자 1~4/휠/Esc를 사용하며, `turret_aim`은 버튼 이벤트가 없는 마우스 위치 액션입니다. 추가 입력 튜닝 수치는 없습니다. 게임패드 전용 조작·조준은 구현하지 않습니다.

- `InputMode`는 전차/분대 모드 전이와 모드별 액션 허용 여부를 계산하고 `mode_changed(from, to)`를 발행합니다.
- `InputRouter.mode()`, `set_mode()`, `mode_changed`로 모드를 조회·변경·구독합니다. 새 런은 전차 모드로 시작합니다.
- `tank_movement()`는 `(선회, 전진)` 축을 반환합니다. `is_action_pressed(action)`은 연속 사격 등에 쓰며 RUN 이외와 다른 모드의 액션에는 false를 반환합니다.
- 처리되지 않은 누름 이벤트는 `action_requested(action)`으로 전달합니다. 분대 모드의 숫자키는 `squad_selected(slot)` (1~4), 우클릭은 `squad_move_requested(ground_position)`을 발행합니다. 전차 모드의 우클릭은 `fire_coax`만 전달합니다.
- `zoom_requested(steps)`는 양수가 확대이며 휠의 소수 스텝도 보존합니다. 일시정지는 항상 처리 가능한 GameState가 `pause` 액션으로 전담합니다.
- `mouse_ground_position()`은 현재 Viewport 마우스와 활성 Camera3D를 사용해 y=0 교점 또는 null을 반환합니다. 포탑은 `turret_aim` 버튼을 폴링하는 대신 이 좌표를 사용합니다. `GroundProjection.screen_to_ground()`와 `ray_to_ground()`는 노드 없이 테스트할 수 있으며 카메라 없음/평행/역방향 교점은 유효한 이동 명령으로 보내지 않습니다.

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

CORE-009(액션 카메라) 검증(2026-12-12): Godot 4.8 임포트 종료 코드 0, 전체 60개 단위 테스트 통과, 입력/카메라/기동 스모크 0 failures. 카메라 테스트는 70도 오프셋·14~32m 줌·앞당김 데드존/비례/합산 한계/null 복귀·30/60/144 FPS 분할·trauma 누적/감쇠/결정성/제곱 진폭·focus 보존을 검사합니다. 스모크에는 CharacterBody3D 속도/Node3D 위치 차분, delta=0 줌, 선택적 발사 신호와 대상/Weapons 교체 검증을 추가했습니다. 실행 환경의 인증서 저장소/로그 파일 접근 오류는 있었으나 테스트 실패는 없었습니다. 마우스 앞당김의 실제 화면 체감은 헤드리스 검증 범위에 포함되지 않습니다.

입력 모드·액션 매핑은 `test_input_mode.gd`, 화면/광선의 지면 투영은 `test_ground_projection.gd`, 카메라 줌 한계·30/60/144 FPS 추적·고정 각도·재설정은 `test_topdown_camera.gd`에서 검증합니다. 실제 메인 씬과 오토로드의 연결은 다음 별도 스모크 테스트로 확인합니다 (Tab/키 반복, 우클릭 모드 분리, 휠 줌, Esc 일시정지·복귀, 새 런 모드 초기화, Camera3D와 순수 투영 결과 비교). TANK-001에서는 충돌 박스·모델·전조등 연결, 실제 D/W/S 입력의 제자리 선회·로컬 전진·제동 후 후진·마찰 정지, DataDB 리로드 시 충돌 박스 교체와 속도 보존, Jolt 벽 충돌과 후진 이탈까지 확장했습니다. 2026-12-12 실행 결과는 0 failures입니다:

```text
godot --headless --path Game --script res://tests/smoke_input_camera.gd
```
