# 플레이어 전차 · Tiger 131 R22

현재 게임은 `Tiger131_R22.blend`에서 내보낸 `Tiger131_R22_LOD0.glb`를 `tiger.glb`로 사용합니다. R19의 하이폴을 기준으로 탑다운 시점에 맞춰 제작한 모델입니다. 기본 메시의 삼각형 수는 한 대당 26,180개입니다.

- 메인 씬과 `data/tanks.json`에서 사용하는 리소스 경로와 UID를 유지했습니다. 기존 기동 코드가 `Model/Tiger/Hull2` 아래에서 바퀴와 좌우 궤도를 찾습니다.
- Godot에서 GLB를 가져오면 차체용 `tiger_Tiger131_*.png` 세 장과 궤도용 `tiger_Tread_*.png` 세 장이 생성됩니다. 색상, 노멀, ORM 맵이며 차체는 2048×2048, 궤도는 512×1024입니다.
- `audio/*.wav`는 기존 셔먼 게임의 `M4_Sherman_0_3/UnityProject/Assets/Tiger/Audio/`에서 가져온 음원을 그대로 사용합니다.
- `tools/tiger_to_glb.py`는 이전 모델용 변환 도구입니다. R22는 R21과 같은 메시를 쓰고 재질과 텍스처만 교체했습니다.

## R22 재질

- 차체는 `tiger.glb.import`의 외부 재질 설정으로 `tiger_finish.tres`를 사용합니다. `tiger_finish.gdshader`는 Godot의 실시간 광원에 맞춰 노멀과 AO, 거칠기, 금속성을 적용합니다. 좌우 궤도에는 기존 UV 스크롤이 사용하는 표준 재질을 유지합니다.
- `tiger_Tiger131_Wear.png`는 1024×1024이며 R에 녹, G에 모서리 금속, B에 탈색을 저장합니다. ORM에는 AO와 거칠기, 금속성이 순서대로 들어 있습니다. 범프는 노멀에 합쳤습니다.
- 기본색 맵의 도장면 밝기를 R21 대비 약 7% 낮췄습니다. 셰이더의 `paint_value`는 1.0으로 유지합니다. 녹 분포는 R22 첫 시안의 절반이며 `oxidation`은 산화 표현의 강도를, `edge_steel`은 금속 노출을 조절합니다.
