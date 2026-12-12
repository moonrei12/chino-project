# 아서 벨(Crew07) 리깅·애니메이션 (CM-002)

AI로 만든 정지 메시(`Source/ArthurBell_AI_Original/`)를 가이드 규칙에 맞게 고치고 공용 스켈레톤과 기본 애니메이션을 붙인 작업입니다.

## 원본 검증 결과
| 항목 | 원본 | 기준 | 처리 |
|---|---|---|---|
| 스켈레톤 | 없음 (정지 메시) | `CM_Skeleton_Human` | 새로 만들어 스키닝 (자동 웨이트, 버텍스당 최대 4본) |
| 삼각형 | 15,245 | 3,500~5,000 | 4,800으로 감소 |
| 텍스처 | 4096 베이스컬러 1장 | 슬롯별 512 | 1024 1장 (슬롯 6개 분량) |
| 키·체형 | 1.0m, 머리 1/6.7 (머리가 큼) | 1.78m 보통 체형 | 1.78m로 맞추고 머리를 88%로 줄여 약 7.4등신, 원점은 두 발 사이 바닥, 정면 -Y |
| 메시 구성 | 한 덩어리 | 한 덩어리 (옷 교체 없음) | 그대로 사용. 뼈대·애니 공유 |

## 결과물
- 캐릭터: `Game/assets/characters/crew/arthur_bell/crew_arthur_bell.glb` (스킨 포함, 애니 제외)
- 애니메이션: `Game/assets/characters/anim/anim_human_{idle,walk,run,pistol_aim,pistol_shoot,pistol_reload}.glb` (메시 없이 스켈레톤만, 30fps, 제자리)
  - 반복: idle, walk, run, pistol_aim (`.import`에서 loop 설정)
- 원본: `Source/CM_ArthurBell_v01.blend` (텍스처 포함), 프레임 미리보기 `Source/CM_ArthurBell_v01_AnimPreview.png`
- 검증 테스트: `Game/tests/test_crew_character_assets.gd`

## 스크립트 (Blender 5.x / `pip install bpy`)
`build.py`(가져오기·감소·스켈레톤·스키닝) → `anim.py`(애니 키프레임) → `export.py`(glb) → `preview.py`(확인용 렌더).
경로는 각 파일 위쪽 `SRC`/`OUT` 변수를 바꿔서 씁니다.

## 남은 일
- 키프레임 애니는 1차본입니다. 모션캡처나 수작업으로 다듬을 수 있습니다.
- 소총·산탄총 자세, 피격, 사망, 웅크려 이동, 전차 탑승·하차 애니는 아직 없습니다.
- 손가락 본은 엄지·검지 1개씩만 있어 권총 쥐는 손 모양은 손 메시 그대로입니다.

## v02 (GPT 재작업, 2026-12-12)
v01은 자동 웨이트가 일부 실패해 가슴·등이 왼팔에, 재킷 밑단이 양 허벅지에 묶여 관절이 아닌 곳에서 접혔습니다.
PC의 Codex CLI(**gpt-6.2-astra**, gpt-6.3-astra는 ChatGPT 계정 미지원)로 다시 작업했습니다.
- 뼈를 실제 관절 위치로 재배치, 트위스트 본 4개 추가 (총 35본, 소켓 포함)
- 어깨·팔꿈치·고관절·무릎 에지 루프 2개씩 (4,869 삼각형), 프록시 자동 웨이트 → Data Transfer
- 보정 셰이프 키 8개, 각도표 `Source/ArthurBell_v02_GPT/corrective_mapping.txt`
- 애니 6종 재작성 (idle 97f, walk 31f 1.3m/s, run 23f, pistol_aim 61f, pistol_shoot 10f, pistol_reload 55f)
- 검증·테스트 포즈: `Source/ArthurBell_v02_GPT/` (rig_test_v02.png, anim_preview_v02.png, verification_v02.txt)
- 남은 문제: 재킷·들어 올린 소매·맞닿는 손가락 주변의 작은 면 겹침, 팔을 앞으로 들 때 소매 약간 늘어남
- 이 폴더의 스크립트는 v01용입니다. v02 원본은 `.blend`가 기준입니다.

## v03 (gpt-6.3-astra, 2026-12-12)
Codex CLI 0.177.3로 올리니 ChatGPT 계정에서 gpt-6.3-astra가 작동했습니다 (0.172에서는 미지원 오류).
- 재킷 밑단 본 4줄(2마디씩, 총 43본), 밑단 157점만 재웨이트, 애니 키 없음. 스프링 초기값·허벅지 캡슐은 `Source/ArthurBell_v03_GPT63/codex_log.txt`
- 동작을 실측 기준치와 CMU 모션캡처(07_01 걷기, 16_35 조깅)에 맞춰 수정, 렌더 영상 14개를 6.3이 보고 재수정
- Claude 재측정 (`claude_measure_v03.json`): 걷기 출렁임 3.4cm·고관절 -20/+30°·무릎 최대 62°·팔 ±15°, 달리기 무릎 최대 100°·출렁임 7.6cm·체공 5프레임, 조준 총 높이 1.55m·쏘는 팔 굴곡 0°, 대기 무릎 2~5°, 재장전 85f
- 남은 문제: 재장전 탄창 삽입 구간 총구 21~26° 위(의도), 조준 시 어깨 솔기 약간 접힘, 천끼리 닿는 곳 일부
- 남은 일(게임 쪽): Godot에서 밑단 `SpringBoneSimulator3D`와 보정 셰이프 키 구동 스크립트
