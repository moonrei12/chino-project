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
