# 중앙 삼각형 상점 · 창호와 외벽 파손 · 2026-12-14

[플레이](Play_Street_Detail.cmd) · [기본 시점](_qa/brass_final_play.png) · [모서리](_qa/brass_final_angle.png) · [기존 출입문](_qa/brass_before_door.png) · [새 출입문](_qa/brass_final_door.png) · [진열장](_qa/brass_final_shop.png)

검은 창틀의 턱과 홈, 황동 손잡이와 받침, 석재 기둥의 띠, 유리문과 조명, 선반에 놓인 상품을 수정했다. [Blender 생성기](Borough_Source/apex.py)와 [원본 모델](Borough_Source/Borough_Apex.blend), [상품 도안](Borough_Source/stock.ps1)과 [2048 텍스처](assets/borough/Stockroom.png)를 함께 저장했다. 유리 상태별 모델을 포함해 42개 오브젝트, 82,535개 삼각형이다. 이전 모델은 42개, 57,371개였다. 상점 안쪽은 진열용 공간이다. 기존 파일은 Borough_Source/before_brass와 before_glass에서 확인할 수 있다.

## 파손 반응

- [직전](_qa/masonry_fx_before.png) · [파편](_qa/masonry_fx_rain.png) · [처마 먼지](_qa/masonry_fx_fall.png) · [바닥 확산](_qa/masonry_fx_ground.png) · [잔해](_qa/masonry_fx_after.png) · [게임 시점](_qa/masonry_fx_gamefall.png)
- 중앙 상점 1층 외벽 직격 이벤트가 들어오면 바로 위 창의 유리가 깨진다. 간접 피해가 전달된 칸의 위층 유리에는 균열이 남는다. 아래층을 저속으로 밀 때는 연동하지 않는다. 벽, 창틀, 커튼 및 상부 고정 충돌은 유지한다. 2층을 직접 지정하는 기능이나 위층 벽 전체의 파괴는 추가하지 않았다.
- 창의 손상은 공유 재질의 비트 마스크로 저장한다. 유리 파편은 16개씩 2묶음, 외벽 직격 먼지는 [공용 메시](scripts/facade_fall.gd)로 한 번에 최대 3곳, 각 68장이다. [셰이더](scripts/facade_fall.gdshader)에서 움직임과 소멸을 처리한다. 마지막 먼지는 3.25초 뒤 처리를 멈춘다. 파편별 충돌체는 없다.
- [원인 구분과 종료 확인](_qa/fx_repeat.txt) · [정면과 측면의 저속 접촉](_qa/glass_slow.txt) · [가림과 복원](_qa/glass_cover.txt) · [세 차례 파손](_qa/fx_live.txt). 재현은 1층 충돌체에 대한 물리 질의와 외벽 피격 이벤트를 사용했다. 실제 조작으로 발사하는 전체 과정은 별도 시험하지 않았다.

## 성능

Godot 4.8 Forward+ Vulkan, RTX 3060, 1920×1080. 높이 32m, 화각 34.5°, 하향 47°, 회전 12.5°. 군중, 오디오, 수직동기 제외. 물리 시간은 엔진 표본이다. 각 열을 합산하지 않는다.

|조건|평균 FPS|1% low FPS|렌더 CPU ms|GPU ms|물리 표본 ms|최장 프레임 ms|
|---|---:|---:|---:|---:|---:|---:|
|[효과 끔 1](_qa/fx_repeat_off_0.csv) · [2](_qa/fx_repeat_off_3.csv)|171.68|115.23|0.90|5.70|1.57|11.44|
|[효과 켬 1](_qa/fx_repeat_on_1.csv) · [2](_qa/fx_repeat_on_2.csv)|167.63|105.66|0.91|5.81|2.39|13.06|
|[외벽 세 곳 연속 파손](_qa/fx_live.csv)|156.92|89.88|0.95|6.24|4.22|21.60|

[효과 비교](tests/upper_glass.gd)는 이미 1층이 파손된 고정 장면에서 2층 유리 상태와 파편, 먼지를 껐다 켜며 201물리 틱씩 끔·켬·켬·끔 순으로 측정했다. 최대 드로 콜은 528에서 530으로 변했다. [연속 파손](tests/facade_live.gd)은 게임 로직이 동작 중인 상태에서 300물리 틱 동안 외벽 이벤트를 3회 호출했다. 784프레임 중 한 번 16.67ms를 넘었다. 전체 폭발 연출과 대규모 군중이 동시에 나오는 상황의 성능은 이 수치로 예측할 수 없다.

초기 비교는 게임 외 GPU 부하 변화가 컸다. 상점 이전 버전 28.02~31.76 FPS, 변경 버전 45.05~45.87 FPS였다. 이 차이를 모델 개선 효과로 해석하지 않는다. 유리와 먼지의 첫 측정도 끔 70.35 FPS, 켬 75.20 FPS로 순서에 따라 달라졌다. 위 표는 부하가 낮아진 뒤 재측정한 결과다.