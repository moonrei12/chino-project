# DATA_Schema — 데이터 형식과 로더 (DATA-001, DATA-002)

모든 테이블은 [`Game/data/*.json`](../../Game/data/)에 있습니다 (Godot에서 `res://data/`). 엔진이 프로젝트 밖 파일을 빌드에 넣지 못해서 데이터는 Game 폴더 안에 둡니다. 실제 밸런스 값이 정해지면 같은 형식으로 값만 바꿉니다.

| 파일 | 내용 | 쓰는 작업 |
|---|---|---|
| `tanks.json` | 전차 (테스트용 `tank_tiger_test`) — 기동, 포탑, 장갑, 모듈, 무기 슬롯, 좌석, 깔아뭉개기, 연료, 전조등 | TANK-*, MOUNT-*, LIGHT-001 |
| `crew.json` | 역할 4종과 더미 승무원 4명 | CREW-*, MOUNT-* |
| `weapons.json` | 전차·보병 무기, 포탄(폭발 반경/충격량 포함) | TANK-003, COMBAT-* |
| `enemies.json` | 좀비 2종(부위별 체력, 절단 효과, 깔림 폭발), 파괴 가능한 소품 | AI-*, COMBAT-002/003, DEST-002 |
| `buildings.json` | 재질, 건물(층 목록, 지지 기둥 수), 지하 구역 | MAP-003, DEST-003, WORLD-001 |

## 공통 규칙
- 최상위에 `_meta` (table, version, note). 형식이 바뀌면 `version`을 올립니다.
- ID는 `snake_case`, 접두어: `tank_`, `crew_`, `crew_role_`, `wpn_`, `ammo_`, `enemy_`, `prop_`, `bld_`, `mat_`, `ug_`.
- 다른 테이블 참조는 ID 문자열로 합니다 (예: `weapon_id: "wpn_mp40"`). 로더(DATA-002)가 존재 여부를 검사합니다.
- `"same_as:<id>"` 값은 같은 컬렉션(예: `enemies.json`의 `enemies` 배열)의 다른 항목에서 동일한 경로의 필드를 깊은 복사한다는 뜻입니다. 다른 컬렉션을 대상으로 삼을 수 없습니다.
- 단위: 거리 m, 속도 m/s, 시간 s, 각도 deg, 질량 kg.
- 층 번호: 지상 1층 = 0, 위층 1, 2…, 지하 -1, -2…

## 로드와 조회

`DataDB`는 시작할 때 `res://data/` 바로 아래의 모든 `.json` 파일을 읽습니다. 현재 필수 파일은 위의 5개이며, 누락 파일이나 등록하지 않은 JSON 파일은 오류입니다. 스키마 정의는 [`DataSchema`](../../Game/systems/data/data_schema.gd), 파싱·검증·조회 순수 로직은 [`DataCatalog`](../../Game/systems/data/data_catalog.gd)에 있습니다. 새 테이블/필드를 추가할 때 이 문서와 `DataSchema`를 함께 갱신합니다.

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
| `tanks.json` / 2 | `tanks` / `tank_` |
| `crew.json` / 1 | `roles` / `crew_role_`, `crew` / `crew_` (`crew_role_` 제외) |
| `weapons.json` / 1 | `weapons` / `wpn_`, `ammo` / `ammo_` |
| `enemies.json` / 1 | `enemies` / `enemy_`, `destructible_props` / `prop_` |
| `buildings.json` / 1 | `materials` / `mat_`, `buildings` / `bld_`, `underground` / `ug_` |

- 루트는 객체, 각 컬렉션은 객체 배열이어야 합니다. 빈 컬렉션도 허용하지만 참조 대상이 사라지면 참조 검증에 실패합니다.
- `_meta.table`은 파일명과 일치해야 하며 `_meta.version`은 위 지원 버전과 정확히 일치하는 정수, `_meta.note`는 비어 있지 않은 문자열입니다. 자동 버전 마이그레이션은 하지 않습니다.
- 컬렉션 항목 ID는 전역에서 유일하며 `^[a-z][a-z0-9]*(_[a-z0-9]+)*$`와 해당 접두어를 만족해야 합니다. 모듈·좌석·사지·조명의 중첩 `id`는 지역 이름이며 전역 참조 대상이 아닙니다.
- `DataSchema.record_shape()`에 나열한 필드가 기본적으로 필수입니다. `?` 접미사가 붙은 정의는 선택 필드입니다(실제 JSON 키에는 `?`를 쓰지 않습니다). 모르는 필드/컬렉션은 오타로 처리합니다. 항목 내부의 `_` 시작 필드는 문자열 주석으로 허용하며 그 안의 `same_as:` 문자열은 해석하지 않습니다.
- 선택 필드: 전차의 `source`, `engine_hp`, `armor_profile`, `hit_side_damage_mult`, `main_gun`, `fire_control`, `audio`, `hull.yaw_accel`, `turret.elevation_rate_dps`, 무기 슬롯의 `ammo`; 무기의 타입별 필드와 `arc_deg`; 소품의 `on_destroyed`; 건물의 `basement_access`. 선택 객체가 있으면 그 내부 필수 필드도 검사합니다.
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

Godot 4.7.2 헤드리스로 30개 테스트 통과(2026-12-12). `test_autoload_failure_signal_and_recovery`의 `crew.json: missing required file` 오류 로그는 의도된 것입니다.
