# CREW-007 여자 경관 동작 추가 기록

## 2026-12-13 · v12

- 작업 폴더는 `D:\work space\tank\art\character-model_3D\female_officer_anim\`입니다. Blender 파일과 GLB는 로컬에 유지합니다.
- `CM_FemaleOfficer_v11.blend`를 복사해 `CM_FemaleOfficer_v12.blend`에서 작업했습니다. 기존 47개 클립의 시각·변환 배열 최대 차이는 0입니다. v04에서 제작한 맨손 `walk`도 보존했습니다.
- Mixamo `Jumping Down.fbx`로 `jump_down`을 추가했습니다. 30fps 81표본, 2.667초 단발입니다. 동작은 높은 곳에서 출발해 낮은 곳에 웅크린 상태로 끝납니다. 수직 낙차가 포즈에 포함되어 있으므로 캐릭터 이동과 연결할 때 낙차를 중복 적용하지 않도록 확인해야 합니다.
- [착지 시 관절의 충격 흡수 연구](https://pubmed.ncbi.nlm.nih.gov/34066090/)를 참고해 원본의 무릎과 고관절 굽힘을 유지하고 상체와 양팔을 조정했습니다. 동작을 보고 추정한 이벤트는 이륙 33, 접지 55, 최대 굽힘 62프레임입니다.
- 전후 비교는 `jump_down_before_after_v12.png`, 전체 미리보기는 `anim_preview_v12.png`입니다. 비교 이미지의 위쪽은 최초 변환, 아래쪽은 보정 후입니다.

| 검사 | 최초 | 보정 후 |
|---|---:|---:|
| 최대 바닥 관통 (240 Hz) | 51.294 mm | 0.232 mm |
| 팔과 몸 교차 표본 (60 Hz) | 32 | 0 |
| 최대 발 미끄러짐 | 1.799 mm | 1.799 mm |
| 최소 팔꿈치 굽힘 | 0.31° | 7.75° |

## 확인 방법

- `export_v12/report.txt`와 `manifest.json`에서 `jump_down`을 확인합니다. 신규 동작 PASS. 기존 다섯 동작의 경고는 유지됩니다. 무릎 자세 3개, `rifle_jump`, `strafe_left`입니다.
- `work/v12/`에 원본 변환 기록 `report_raw.txt`, 보정 코드 `jump_publish.py`, 재검증 코드 `verify.py`, Godot 로드 검사 `verify_glb.gd`가 있습니다. 보정 코드는 이 버전 전용입니다.
- 개별 GLB 48개와 통합 GLB의 동작을 대조했습니다. Godot 4.8에서 `export_v12/crew_female_officer.glb`와 `export_v12/anim_female_jump_down.glb`를 읽어 뼈 66개, 새 동작 트랙 61개와 반복 꺼짐을 확인했습니다. 게임 씬에는 배치하지 않았습니다.
- 단위 135개 통과, 입력·카메라 및 사우스워크 스모크 각각 실패 0건. 물리 검사는 `--fixed-fps 60` 사용.

## 남은 원본

아래는 다운로드 후 사용할 **로컬 파일명**입니다. Mixamo 검색 결과 이름과 다를 수 있습니다. 제자리 회전은 실제 방향과 각도를 확인합니다. 웅크리기와 엄폐, 회전은 다음처럼 나누어 받을 예정입니다.

| 로컬 FBX | 동작 ID | 반복 |
|---|---|---|
| Walking.fbx | `walk_unarmed` | 예 |
| Dying.fbx | `death` | 아니요 |
| Standing To Crouch.fbx | `stand_to_crouch` | 아니요 |
| Crouch Idle.fbx | `crouch_idle` | 예 |
| Crouch Walking.fbx | `crouch_walk` | 예 |
| Crouch To Stand.fbx | `crouch_to_stand` | 아니요 |
| Taking Cover.fbx | `cover_enter` | 아니요 |
| Cover Idle.fbx | `cover_idle` | 예 |
| Picking Up.fbx | `pick_up` | 아니요 |
| Looking Around.fbx | `look_around` | 아니요 |
| Opening Door.fbx | `open_door` | 아니요 |
| Climbing Ladder.fbx | `ladder_up` | 예 |
| Turning Left 90.fbx | `turn_left_90` | 아니요 |
| Turning Right 90.fbx | `turn_right_90` | 아니요 |

`D:\work space\tank\art\anima\` 최상위에 FBX를 넣습니다. 30fps, Without Skin, 키프레임 축소 없음, 제자리 옵션은 제공되는 경우에만 사용합니다. `work/v12/map_v12.json`에 이름을 맞춘 다음 `tools/anim_import/import_anims_v12.bat`를 실행합니다. 이 명령은 기존 클립을 보호하고 이름표에 없는 신규 파일에서 멈춥니다. 기존 `import_anims.bat`는 v11용입니다. 다음 버전 작업 전에 항상 복사본과 새 출력 폴더를 만듭니다.
