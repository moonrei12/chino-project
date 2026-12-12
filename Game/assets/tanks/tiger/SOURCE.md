# 타이거 전차 에셋 출처

셔먼 게임(Unity) `M4_Sherman_0_3/UnityProject/Assets/Tiger/`에서 가져왔습니다.

| 파일 | 원본 | 변환 |
|---|---|---|
| `tiger.glb` | `LowPoly/Source/*.bytes` + `Tiger_LowPoly.json` (약 1만 삼각형) | `tools/tiger_to_glb.py`로 glTF 변환. Unity 왼손 좌표 → Godot 오른손 좌표(z 반전), 전차 앞이 -Z |
| `tiger_final_*.png` | `LowPoly/Textures/Tiger_LOD2_Final_BaseColor/Normal_OpenGL.png` (4096) | 2048로 축소 |
| `tiger_track_*.png` | `LowPoly/Textures/Tiger_LOD2_Track_*.png` | 1024로 축소 |
| `audio/*.wav` | `Audio/` 주포, 엔진(공회전/부하), 궤도 | 그대로 |

노드 구조: `Tiger` → `Hull`(차체·바퀴·궤도) / `TurretPivot`(포탑 회전축) → `GunPivot`(포 상하축) → `Gun_Recoil` → `Muzzle`(포구 위치).
Godot 4.8에서 인스턴스화해 확인한 실제 씬 경로(2026-12-12)는 `Model/Tiger/Hull2/Hull`과 `Model/Tiger/TurretPivot/GunPivot/Gun_Recoil/Muzzle`입니다. 피벗의 초기 basis는 모두 항등이며, 포구 위치는 Gun_Recoil 로컬 `(0, 0, -4.466948)`입니다. 포탑은 Y축 회전, 포 부앙은 X축 양의 회전이 위쪽, 주퇴는 로컬 +Z 이동입니다.
고폴리 모델(`UpdatedModel`, `Source/TigerModel.json`)은 탑다운 시점에선 필요 없어서 가져오지 않았습니다.
