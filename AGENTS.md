# AGENTS.md — Codex·Claude 공동 작업 규칙

이 저장소는 사람(백명규), OpenAI Codex, Claude가 함께 작업합니다. Codex는 이 파일을, Claude는 `CLAUDE.md`를 통해 이 파일을 읽습니다. 규칙은 여기 한 곳에서만 관리합니다.

## 프로젝트 요약
- 「최후의 티거」: 탑다운 로그라이크. 전차와 승무원 4인이 좀비로 가득한 절차적 도시에서 탈출합니다.
- 핵심 기능: 전차 기동, 승하차(일부 잔류 가능), 4인 소분대 전투, 지원사격, 물리 파괴, 동적 조명, 깔아뭉개기 폭발, 지하/지상 층 구조.
- 구현 목표: `System/GOALS.md` / 작업 목록과 상태: `System/PROGRESS.md`
- 플랫폼: **PC (Windows)**. 조작은 키보드+마우스 기본, 게임패드는 선택. 렌더러는 Forward+.
- 엔진: **Godot 4.8** (3D + 탑다운 카메라, Jolt 물리). 언어는 GDScript. 프로젝트 폴더는 `Game/`.
- **지금 상태·남은 일·미결 사항·아트 파이프라인은 [docs/HANDOFF_ko.md](docs/HANDOFF_ko.md)에 있습니다. 새 세션은 이 문서부터 읽습니다.**
- 기획 문서(규칙·수치): [Planning/](Planning/README.md). 아트 폴더·이름 규칙: [Art/README.md](Art/README.md).

## 사용자에게 보고하기
- 한국어로, 짧게, **결과를 먼저** 씁니다. 과정 설명은 줄이고, 확인한 근거(테스트 결과, 파일 경로, 이미지)를 붙입니다.
- 사용자가 정해야 할 것은 마지막에 `정해 주실 것` 으로 번호를 매겨 따로 적고, 각 항목에 추천안을 표시합니다.
- 그림·애니메이션은 "전/후" 비교 이미지나 영상 경로를 함께 줍니다.
- 되돌릴 수 없는 일(`main` 병합, 파일 삭제, 외부 게시)은 사용자 확인 후에만 합니다.

## 작업 고르기
1. `System/PROGRESS.md`에서 상태가 `대기`이고 `의존` 칸의 작업이 모두 `완료`(또는 `검토`)인 작업을 고릅니다.
2. 담당 칸의 `Claude`/`Codex`는 추천입니다. 다른 에이전트가 `진행` 중인 작업은 건드리지 않습니다.
3. 작업을 맡으면 브랜치 첫 커밋에서 해당 행의 담당을 자기 이름으로, 상태를 `진행`으로, 시작일을 적습니다.
4. 한 브랜치·한 PR에는 작업 하나(작게 묶인 경우 같은 시스템 두세 개까지)만 담습니다.

## 브랜치와 커밋
- 브랜치: `codex/<작업ID>-<짧은설명>`, `claude/<작업ID>-<짧은설명>` (예: `codex/TANK-002-turret-aim`)
  - 실행 환경이 브랜치 이름을 지정하면 그 이름을 쓰고 PR 제목에 작업 ID를 넣습니다.
- 커밋 메시지 첫 줄: `[작업ID] 무엇을 했는지` (한국어 가능)
- `main`에 직접 푸시하지 않습니다. 병합은 사람이 합니다.
- PR 본문: 작업 ID, 바뀐 것, 확인 방법(테스트/실행 결과), 남은 일.
- 이 PC에는 `gh`가 없습니다. 브랜치를 `git push -u origin <브랜치>`로 올린 뒤 PR 생성 링크
  `https://github.com/moonrei12/chino-project/compare/main...<브랜치>?expand=1` 과 PR 제목·본문을 사용자에게 주면, 사용자가 브라우저에서 만듭니다.
- PR을 올릴 때 PROGRESS.md 상태를 `검토`로 바꿉니다. 병합 후 사람이 `완료`로 바꿉니다.

## 코드 규칙
- 폴더 구조 (`Game/` 기준):
  - `systems/<코드 소문자>/` 시스템 코드 (예: `systems/tank/`, `systems/combat/`). 코어 오토로드는 `systems/core/`, 데이터 오토로드는 `systems/data/`.
  - `scenes/` 씬, `assets/` 모델·텍스처·사운드, `data/` 더미 JSON, `tests/` 테스트, `tools/` 변환 스크립트.
- 순수 로직은 `class_name` 붙은 `RefCounted` 스크립트로 만들고, 노드 스크립트는 그걸 감싸기만 합니다 (예: `GameStateMachine` ↔ `GameState`).
- 들여쓰기는 탭, 함수와 변수는 `snake_case`, 클래스는 `PascalCase`, 타입 힌트를 붙입니다.
- `.tscn`, `.tres`, `.import`, `.uid` 파일도 커밋합니다 (`.godot/`만 무시).
- 수치는 코드에 하드코딩하지 않고 `Game/data/`의 JSON(형식은 `System/17_Data_Table/DATA_Schema.md`)에서 읽습니다. 새 수치가 필요하면 JSON에 필드를 추가하고 `DATA_Schema.md`도 함께 고칩니다.
- 데이터 ID는 `snake_case`, 접두어로 종류를 표시합니다 (`tank_`, `crew_`, `wpn_`, `enemy_`, `bld_`, `food_`, `med_`, `gear_`).
- 시스템 간 호출은 이벤트/시그널 또는 명시적 인터페이스로 합니다. 다른 시스템 내부 상태를 직접 고치지 않습니다.
- 난수는 반드시 CORE 시드 서비스(CORE-005)를 거칩니다. 같은 시드 → 같은 맵.
- 순수 로직(피해 계산, 맵 생성, 좌석 규칙 등)은 엔진 노드와 분리해 단위 테스트를 붙입니다.

## 충돌 줄이기
- 공유 파일(`PROGRESS.md`, 데이터 JSON)은 자기 작업 행·자기 필드만 고칩니다. 표 전체를 재정렬하지 않습니다.
- 씬/프리팹 같은 에디터 파일은 한 PR에서 한 에이전트만 수정합니다.
- 다른 시스템 수정이 필요하면 PR 본문 "남은 일"에 적고 새 작업 ID를 PROGRESS.md에 추가합니다 (ID는 해당 시스템의 다음 번호).

## 빌드·실행
- 이 PC의 Godot: `D:\work space\Godot_v4.8\Godot_v4.8-stable_win64_console.exe` (아래 `godot`은 이 경로). Blender: `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`
- Godot 4.8 이상 설치 후 `Game/project.godot`를 열고 F5. 메인 씬은 `scenes/main/main.tscn`.
- 처음 받았거나 에셋이 바뀌면: `godot --headless --path Game --import`
- 테스트: `godot --headless --path Game --script res://tests/run_tests.gd` (종료 코드 0이면 통과)
  - 새 테스트는 `Game/tests/test_*.gd`에 `extends TestCase`로 만들고 `test_`로 시작하는 함수를 씁니다.
  - 실제 입력 이벤트 경로 확인: `godot --headless --path Game --script res://tests/smoke_input_camera.gd` (0 failures면 통과)
  - 사우스워크 맵 스모크: `godot --headless --path Game --script res://tests/smoke_southwark.gd`
  - 물리를 쓰는 스모크(승무원 이동 등)는 `--fixed-fps 60`을 붙여야 결과가 일정합니다.
- PR 전에 테스트를 돌리고 결과를 PR 본문에 적습니다.

## 오토로드 (전역)
| 이름 | 파일 | 용도 |
|---|---|---|
| `Rng` | `systems/core/rng_service.gd` | 시드 난수. `Rng.stream("map")`처럼 시스템별 스트림 사용 |
| `GameState` | `systems/core/game_state.gd` | 런 시작/종료, 일시정지, 상태 시그널 |
| `DataDB` | `systems/data/data_db.gd` | JSON 로드·스키마/참조 검증, ID 조회, 디버그 창 복귀 시 핫 리로드 |
| `InputRouter` | `systems/core/input_router.gd` | PC 입력 어댑터. 전차 조종 ↔ 분대 지휘 모드(`mode()`, `mode_changed`), 마우스→지면 좌표(`mouse_ground_position()`), 줌·분대 명령 시그널 |
| `Events` | `systems/core/game_events.gd` | 게임 이벤트 버스(CORE-008). `Events.emit_event(&"crew_died", {...})`, `Events.subscribe(type, callback)` |
| `Effects` | `systems/crew/effect_service.gd` | 효과 엔진(CREW-005). `Effects.engine.add_source()`, `breakdown()`, `apply()`. 상한은 `effects.json`의 `caps_enabled` |
