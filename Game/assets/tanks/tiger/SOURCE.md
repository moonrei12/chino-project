# 플레이어 전차 · Tiger 131 R21

현재 게임은 `Tiger131_R21.blend`에서 내보낸 `Tiger131_R21_LOD0.glb`를 `tiger.glb`로 사용합니다. R19의 하이폴을 기준으로 탑다운 시점에 맞춰 제작한 모델입니다. 기본 메시의 삼각형 수는 한 대당 26,180개입니다.

- 메인 씬과 `data/tanks.json`에서 사용하는 리소스 경로와 UID를 유지했습니다. 기존 기동 코드가 `Model/Tiger/Hull2` 아래에서 바퀴와 좌우 궤도를 찾습니다.
- Godot에서 GLB를 가져오면 차체용 `tiger_Tiger131_*.png` 세 장과 궤도용 `tiger_Tread_*.png` 세 장이 생성됩니다. 색상, 노멀, ORM 맵이며 차체는 2048×2048, 궤도는 512×1024입니다.
- `audio/*.wav`는 기존 셔먼 게임의 `M4_Sherman_0_3/UnityProject/Assets/Tiger/Audio/`에서 가져온 음원을 그대로 사용합니다.
- `tools/tiger_to_glb.py`는 이전 모델용 변환 도구입니다. R21을 갱신할 때는 새 GLB를 현재 경로에 복사하고 Godot에서 다시 가져옵니다.
