# DATA_Schema — 더미 데이터 형식 (DATA-001)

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
- `"same_as:<id>"` 값은 같은 테이블의 다른 항목에서 그 필드를 복사한다는 뜻입니다.
- 단위: 거리 m, 속도 m/s, 시간 s, 각도 deg, 질량 kg.
- 층 번호: 지상 1층 = 0, 위층 1, 2…, 지하 -1, -2…
