# 인계 문서 — 「최후의 티거」 (2026-12-13 기준)

Claude가 하던 작업을 Codex가 이어받기 위한 문서입니다. 규칙은 [AGENTS.md](../AGENTS.md), 이 문서는 **지금 상태와 남은 일**입니다.
작업을 끝낼 때마다 이 문서의 "남은 일"과 "미결 사항"을 고쳐 최신으로 유지합니다.

## 1. 프로젝트 한눈에

- 장르: 탑다운(높은 쿼터뷰) 로그라이크. 전차 한 대와 대원들이 좀비가 퍼진 런던에서 보급품을 구하며 탈출합니다.
- 엔진: Godot 4.8, GDScript, Jolt 물리, Forward+. 게임 프로젝트는 `Game/`, 메인 씬 `Game/scenes/main/main.tscn`.
- 범위 판정(2026-12-13 검토): **사우스워크 한 구역 + 고정 대원 4인의 10분 시연판**으로 줄이면 가능. 근거는 [Planning/feasibility_review_v01.md](../Planning/feasibility_review_v01.md).
- 지금 게임에서 되는 것 (`main`):
  - 플레이어 전차 **R21 티거 모델** (+ R22 도장·마모 셰이더), **Jolt TrackedVehicleController 주행**(엔진·변속·궤도 마찰), 포탑 마우스 조준, 주포·기관총 사격, 16륜 독립 서스펜션, 궤도 UV·바퀴 회전.
  - **사우스워크 고정 맵**(MAP-001): 도로, 건물, 차량 4종, 노면 변형, 바리케이드 돌파, 전조등·경광등 동적 조명.
  - 쿼터뷰 액션 카메라 + F2 카메라 조정 툴(CORE-010).
  - **이벤트 버스**(`Events`, CORE-008)와 **효과 엔진**(`Effects`, CREW-005): 특성·약점·장비·아이템 효과를 데이터로 처리. 시스템끼리는 이벤트로 연결합니다.
- 브랜치에만 있는 시제품: **오염 시스템**(전차에 흙·피·먼지·하수 묻음, VFX-001), **하차 대원 이동·물리**(CREW-006), 주행 화면 보간(TANK-016). 아래 4절 참고.

## 2. 확정된 기획 결정 (다시 묻지 않기)

| 결정 | 날짜 | 반영 위치 |
|---|---|---|
| **좀비 절단 취소** (COMBAT-002, AI-002 취소). 고어·사지 시스템은 계획하지 않음. `enemies.json`의 limbs/on_sever 필드는 헤드샷 부위 체력용으로 남겨 두고 COMBAT-001 때 정리 | 12-13 | 브랜치 `claude/COMBAT-002-cancel-dismember` (PR 미생성) |
| **좌석제: 누구나 어떤 역할(전차장·운전수·포수·탄약수)이든 맡을 수 있음.** 좌석 성능은 앉은 대원의 능력치로 정함. 원래 역할은 "추천 좌석"일 뿐 | 12-13 | 브랜치 `claude/CREW-002-any-seat` (PR 미생성) |
| 대원은 20명 (컨셉 아트 완료, `Art/01_Character_Concept/`). 능력치·특성은 `Planning/crew_stats_items_v08.json` | 12-12 | |
| 아이템 아이콘은 **실사풍**, 배경 투명. 슬롯 색은 UI에서 칠함 | 12-13 | |
| 배경(건물) 컨셉은 실사풍 현대 런던, 멀쩡함/파괴 두 상태 | 12-12 | |
| 전차 규칙(적재 20→40칸, 주포 고폭탄만, 돌파 연료 5%, 엔진 과부하 게이지 등) | 12-12 | `Planning/tank_plan_v01.md` |

## 3. 작업표와 작업 ID

- 작업표: [System/PROGRESS.md](../System/PROGRESS.md) (시스템별 표). 마일스톤: [System/GOALS.md](../System/GOALS.md).
- 상태 값: `대기 / 진행 / 검토 / 수정 / 완료 / 보류 / 취소`. 표가 "구현 목록(완료·진행·예정)"의 원본입니다. README의 진행 현황 웹 페이지는 Claude가 만든 것이라 Codex는 고칠 수 없으니 PROGRESS.md만 고칩니다.
- ID 접두어: `CORE` 코어, `MAP` 맵, `WORLD` 심리스, `TANK` 전차, `CREW` 승무원, `MOUNT` 승하차, `EXPL` 탐색, `COMBAT` 전투, `AI` 적 AI, `LOOT`, `INV`, `NPC`, `ECON`, `PROG`, `EVENT`, `SUI` UI, `DATA`, `DEST` 파괴, `LIGHT` 조명, `VFX` 시각효과, `DOC` 문서.
- 새 작업은 해당 접두어의 **다음 번호**로 PROGRESS.md에 행을 추가합니다. 이미 쓰인 번호: TANK는 016까지(012~014 비어 있지만 건너뜀), CORE 010, CREW 010, VFX 001.
- 브랜치: `codex/<ID>-<짧은설명>` (Claude는 `claude/<ID>-...`). 커밋 첫 줄 `[ID] 무엇을 했는지`.

## 4. 브랜치 현황 (2026-12-13)

`origin/main` 최신: `da9e6e3` (#17 R21 + 사우스워크). 병합은 사용자만 합니다.

| 브랜치 | 내용 | 원격 | 작업 폴더 |
|---|---|---|---|
| `claude/CORE-010-camera-tuner-heights` | 카메라 툴 높이 자동 맞춤 | 푸시됨, PR 없음 | `D:\work space\tank\chino-project` (기본 체크아웃) |
| 로컬 `main` = `1d3d7c4` | origin/main + TANK-011 R22 도장 병합 | **푸시 안 됨** | |
| `codex/TANK-011-r22-finish` | R22 도장·마모 셰이더 | 로컬만 (로컬 main에 병합됨) | `C:\Users\moonr_acl1kt3\.codex\worktrees\tiger-r22` |
| `codex/TANK-016-ride-smoothing` | 주행 화면 보간, 충돌 시 카메라 흔들림 제거 | 로컬만 | `C:\Users\moonr_acl1kt3\.codex\worktrees\tiger-ride` |
| `codex/VFX-001-contamination` | **오염 시스템** 셰이더 2차 (심플렉스 FBM, 하부 집중, 피 흘러내림). 비교 이미지 `D:\work space\tank\grime_run` | 로컬만 | `D:\work space\tank\wt-grime` |
| `codex/CREW-006-crew-locomotion` | **하차 대원 이동 물리**, 외력·충돌 반응, 피격·사망 래그돌. 스모크는 `--fixed-fps 60` 필요 | 로컬만 | `D:\work space\tank\wt-crew006` |
| `claude/COMBAT-002-cancel-dismember` | 절단 취소 문서 반영 | 푸시됨, PR 없음 | |
| `claude/CREW-002-any-seat` | 좌석제 문서 반영 | 푸시됨, PR 없음 | |
| `claude/DOC-001-codex-handoff` | 이 인계 문서, Planning 폴더 | 푸시됨, PR 없음 | `D:\work space\tank\wt-handoff` |

- PROGRESS.md에 아직 행이 없는 것: VFX-001, CREW-006, TANK-016. 해당 브랜치를 PR로 올릴 때 행을 추가합니다.
- Codex 샌드박스가 `wt-*` 작업 폴더의 git 인덱스에 못 쓰는 일이 있었습니다. 커밋이 막히면 사용자에게 실행할 `git` 명령을 알려 줍니다.

## 5. 테스트

`godot` = `D:\work space\Godot_v4.8\Godot_v4.8-stable_win64_console.exe`. 저장소 루트에서:

```powershell
& $godot --headless --path Game --import
& $godot --headless --path Game --script res://tests/run_tests.gd          # 단위 테스트, 종료 코드 0이면 통과
& $godot --headless --path Game --script res://tests/smoke_input_camera.gd # 0 failures
& $godot --headless --path Game --script res://tests/smoke_southwark.gd
```

- 승무원 물리 스모크(CREW-006 브랜치): `smoke_crew_locomotion.gd`, `smoke_crew_physics.gd`에 `--fixed-fps 60`.
- 결과 수(예: "단위 110개 통과, 스모크 2종 0 failures")를 PROGRESS.md 비고와 PR 본문에 적습니다.

## 6. PR 올리기 (gh 없음)

1. `git push -u origin <브랜치>` (네트워크 오류면 몇 번 재시도)
2. 사용자에게 링크를 줍니다: `https://github.com/moonrei12/chino-project/compare/main...<브랜치>?expand=1`
3. 같이 줄 것: PR 제목 `[ID] 요약`, 본문(작업 ID / 바뀐 것 / 확인 방법 / 남은 일). 사용자가 브라우저에서 PR을 만들고 병합합니다.

## 7. 기획 문서

- 위치: [Planning/](../Planning/README.md) — 최신본만 저장소에 넣었습니다. 형식(`[확정]`/`[제안]`, `## 정해 주실 것`, 버전 올리기)은 Planning/README.md 참고.
- 기획을 바꾸면 새 버전 파일(`_v04` 등)을 만들고 README 표 링크를 바꿉니다. 게임 데이터(`Game/data/*.json`) 반영은 별도 작업 ID로 합니다.
- **의약품 ID는 임시**입니다: 아이콘을 만들 때 쓴 `med_*` ID는 items_v03.md에 아직 없습니다. 의약품 기획을 확정할 때 ID를 맞춰야 합니다.

## 8. 아트 파이프라인

저장소 밖 작업 폴더: `D:\work space\tank\art\` (원본·작업 파일). 저장소 `Art/`에는 정리된 결과물만 넣고 이름 규칙은 [Art/README.md](../Art/README.md).

### 8.1 이미지 생성 (컨셉·아이콘)

- Codex 내장 이미지 도구로 만들고 지정 경로에 저장. 한 장 ~40초, 3장 병렬 가능.
- 같은 대상의 변형(파괴 상태 등)은 원본 이미지를 참조로 넘겨(`codex exec -i <이미지>`) 디자인·카메라를 유지.
- 카메라가 높은 쿼터뷰라 배경 컨셉은 위에서 약 45°.
- 이미지 생성이 탄약·소음기는 거절함 → Blender로 렌더.

### 8.2 아이템 아이콘 (68종, 실사풍 승인됨)

- 최종본: `D:\work space\tank\art\icon_item\set_v01\IN_<id>_v01.png` (투명 배경)
- 복사본: `chino-project\Art\10_Icon\Item\` — **아직 커밋 안 됨**(약 60 MB). 커밋할지 사용자에게 물어볼 것.
- 휴대폰 갤러리(Claude 페이지): https://claude.ai/artifact/EXTQHEbRsANW3X9R1osXvZ

### 8.3 캐릭터 애니메이션 (여자 경관, 최신 v12)

- 작업 폴더: `D:\work space\tank\art\character-model_3D\female_officer_anim\`
  - 최신 블렌드: `CM_FemaleOfficer_v12.blend` (48개 동작), 내보내기 `export_v12\` (동작별 `anim_female_<이름>.glb`, 전체 `crew_female_officer.glb`, `manifest.json`, `report.txt`), 미리보기 `anim_preview_v12.png`, 뷰어 `viewer\female_officer_viewer_v12.glb`
  - 휴대폰 뷰어(Claude 페이지): https://claude.ai/artifact/UnHi4SaNAse74V95JKw3Uf
- 공용 골격 `CM_Skeleton_Human`. Arthur Bell(남자 대원)도 같은 골격: `art\character-model_3D\arthur_anim_gpt\` (v03).
- **Mixamo 일괄 변환**
  1. 사용자가 Mixamo FBX(30 fps, In Place, Without Skin)를 `D:\work space\tank\art\anima\` 최상위에 넣음. 하위 폴더(팩 압축 해제본)는 읽지 않으므로 팩 동작은 새 이름으로 최상위에 복사해서 씀.
  2. `female_officer_anim\tools\anim_import\import_anims_v12.bat`로 새 동작을 추가합니다. 기존 `import_anims.bat`는 v11용입니다.
  3. 이름과 반복 설정은 `work/v12/map_v12.json`을 따릅니다. [CREW-007 기록](CREW-007_ko.md)에 추가할 파일명과 검증 결과가 있습니다.
  4. `export_v12\report.txt`의 FLAG(발 미끄러짐, 바닥 관통, 팔 교차 등) 확인 후 미리보기 이미지와 함께 보고.
  - 현재 이름: `run` = Slow Run(3.13 m/s), `sprint` = Fast Run(5.66 m/s). 권총·소총 변형 둘 다 유지. `Run And Throw Grenade` → `throw_run`(던지기 공용, `release` 이벤트 프레임 23). 건너뜀: 호 달리기 4종, Run Forward/Backward, Run Look Back.
- **Blender 사용법**
  - 경로 `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`. 항상 헤드리스(`-b`)로, **복사본**에서 작업. 사용자가 열어 둔 Blender 창은 건드리지 않음.
  - 버전마다 새 파일(`_v12.blend`, `export_v12\`)을 만들고 이전 버전은 남김.
  - 동작 하나를 고칠 때는 "실제 사람이 어떻게 움직이는지"(보행·달리기 연구 기준) 근거로 다시 만들고 **전/후 비교 이미지·영상**을 보고.
  - 작업은 약 40분 단위로 끊기. 전환(블렌드) 다듬기에 끝없이 매달리지 않기.
  - 예: `& $blender -b "CM_FemaleOfficer_v12.blend" --python-exit-code 1 -P script.py -- <인자>`

## 9. 남은 일 (우선순위 순 제안)

**168cm 여자 경관 v12와 180cm 청년 v02로 공용 동작 5종을 시험했습니다.** [비교와 시간 측정](CREW-010_ko.md). 다른 캐릭터와 게임 모델은 그대로입니다. CREW-009 전환 수정은 별도 브랜치에서 보류했습니다.

1. **빠진 애니메이션** (CREW-007 진행 중). Mixamo 로그인 확인. 걷기와 줍기는 브라우저 연결 중단으로 추가 저장을 확인 못 했습니다. v12에 뛰어내리기 `jump_down` 추가 및 검증 완료. 기존 맨손 `walk` 유지. Mixamo 걷기 비교본, 사망, 웅크리기 세트, 엄폐, 줍기, 둘러보기, 문 열기, 사다리, 제자리 좌우 90° 회전 원본이 필요합니다. [파일명과 QA](CREW-007_ko.md).
2. 걷기/대기 → 달리기 전환 때 **발이 바닥에 파묻힘**(최대 약 67 mm)과 손이 몸을 뚫음. 아직 안 고침.
3. 여자 경관 머리카락이 머리를 뚫고 깃과 겹치는 문제 (사용자가 중간에 멈춘 작업, 미해결).
4. 로컬 전용 브랜치(VFX-001 오염, CREW-006 대원 이동, TANK-016, 로컬 main의 TANK-011) 정리 — 아래 미결 3번 결정 후.
5. 시연판 범위의 다음 코드 작업: COMBAT-001 피해 모델 → AI-001 좀비 기본 AI → TANK-004 깔아뭉개기 → MOUNT-001 승하차 → CREW-001/002 좌석 (PROGRESS.md 의존 순서를 따름).
6. 기획 `[확정]` 내용(아이템·장비·전차 규칙)을 `Game/data/` JSON으로 옮기는 DATA 작업.

## 10. 미결 사항 (사용자가 정할 것)

CREW-007에서 새 기획 결정은 없습니다. 기존 멈추기 A/B를 모두 보존했습니다. 남은 동작은 Mixamo 원본 확보 후 진행합니다.

1. **멈추기 동작 A/B**: `run_stop_a`와 `run_stop_b` 중 선택. 추천은 B.
2. **원래 역할 보너스**: 대원이 원래 역할 좌석에 앉을 때 보너스를 줄지 미정 (지금은 없음).
3. **오염 시스템(VFX-001)·대원 이동 물리(CREW-006)를 PR로 올릴지**, TANK-016·로컬 main(TANK-011)을 푸시할지.
4. **의약품 ID**: 임시 `med_*` ID를 기획(items_v03)에 넣어 확정할지.
5. 아이콘 68종(60 MB)을 저장소에 커밋할지.
6. 문서 브랜치 3개(COMBAT-002 취소, CREW-002 좌석제, DOC-001 인계)의 PR 생성·병합.

7. CREW-008 보류. CREW-010의 168cm·180cm 비교 결과를 바탕으로 전체 대원의 체격과 골격 기준을 결정합니다. 청년 재킷 소매 교차 및 발 미끄러짐 검사가 남았습니다.

## 11. 보고 형식

- 한국어, 짧게, **결과 먼저**. 예:
  > 걷기→달리기 전환 발 파묻힘 고쳤어요. 최대 67 mm → 4 mm. 전/후: `...\transition_before_after_v12.png`
  > 테스트: 단위 112개 통과, 스모크 2종 0 failures.
  >
  > 정해 주실 것
  > 1. 멈추기 동작 A/B 중 어느 것? (추천 B: 마지막 두 걸음이 자연스러움)
- 과정·시행착오는 쓰지 않거나 한 줄로. 파일은 전체 경로로.
- 확인 못 한 것은 "확인 못 함"이라고 분명히 씁니다.
