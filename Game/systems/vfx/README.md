# VFX-001 오염

`Node3D` 루트의 자식으로 `Contaminable`을 하나 붙이고 활성 대상마다 고유한 `target_id`를 지정합니다. 티거는 `scenes/tank/tiger_tank.tscn`의 `tank_tiger`, 아서 벨은 `scenes/crew/arthur_bell.tscn`의 `crew_arthur_bell`입니다. 티거의 기동 데이터 ID `tank_tiger_test`와 화면에 있는 대상 ID는 별개입니다.

```gdscript
Events.emit_event(&"contaminated", {
	"target_id": "tank_tiger", "kind": "mud", "amount": 0.8, "fill_height": 0.4,
})
Events.emit_event(&"contaminated", {
	"target_id": "crew_arthur_bell", "kind": "blood", "amount": 0.7,
	"local_pos": Vector3(0.12, 1.35, 0.09), "radius": 0.23,
})
Events.emit_event(&"washed", {"target_id": "crew_arthur_bell", "amount": 1.0})
```

월드 좌표는 대상 루트의 `to_local(world_position)`으로 변환합니다. 상태 조회는 `Contamination.state_for(target_id)`로 하며 등록되지 않은 대상은 `null`입니다. 오염 이벤트를 발생시키는 시점은 전투·지형 시스템에서 결정합니다. [데이터와 효과 규칙](../../../System/17_Data_Table/DATA_Schema.md)을 참고하세요.

## 렌더링

- 등록 시 각 메시의 로컬 변환을 인스턴스 유니폼에 저장하고, 루트 좌표계로 변환한 AABB를 합쳐 공통 높이로 씁니다. 티거는 안테나까지 약 4.72m입니다. `tank_deposit_height` 기본값 0.245는 최하단에서 약 1.16m에 해당합니다. `fill_height`가 높아도 상부에는 주로 작은 튀김만 남습니다.
- 큰 얼룩은 좌표를 변형한 4옥타브 3D 심플렉스 노이즈로 만듭니다. `contamination.json`의 `tank`와 `crew`에서 얼룩, 튀김, 줄기 크기를 미터 단위로 조절합니다. 모델 크기를 바꿀 때 루트는 등배율 1을 유지하고 하위 모델에서 조절하세요.
- 전차는 루트 로컬 −Z가 전방이고 좌우 대칭이라고 가정합니다. 반폭과 후단까지의 거리로 궤도·전면·후방 튀김 영역을 추정합니다. 줄기는 로컬 −Y로 뻗으며, 아래를 향한 면과 화면의 어두운 부분에 오염이 더 쌓여 보이게 합니다. 차체가 기울어도 자국은 모델에 고정됩니다.
- 대상별로 새 `ShaderMaterial`을 만들고 해당 대상의 메시끼리 공유합니다. 오염이 있을 때만 `material_overlay`를 사용하며 사라지면 기존 오버레이를 복원합니다. 원본 재질은 변경하지 않습니다. 여러 층이 겹쳐도 표면 디테일이 남도록 Forward+의 불투명 패스 화면 텍스처에서 명암을 읽습니다.
- 물·구정물·진흙은 아래부터 쌓입니다. 먼지는 위쪽 면에 많이 쌓이고 액체 얼룩과 겹치는 부분이 어두워집니다. 피는 위치가 있으면 국소적으로 튀고, 전차에서는 특히 전방과 궤도에 집중됩니다. `kind = "water"`의 전체 적용은 약하게 씻으며, 국소 물방울은 해당 부위만 젖게 표시합니다.
- 젖음은 대상의 종류별로 공유합니다. 게임이 RUN 상태일 때만 자동으로 건조합니다. 빗방울마다 다른 시각을 저장하지 않습니다. 스킨드 메시의 자국은 모델 공간에 투영하므로 관절을 크게 움직일 때 표면을 따라 고정되지 않을 수 있습니다. 등록 후 새로 추가된 메시도 자동 수집하지 않습니다.

## 캡처 재현

저장소 루트에서 Godot 4.8 Forward+로 실행합니다. 마지막 `--` 뒤에 원하는 절대 출력 경로를 지정할 수 있습니다.

```powershell
godot --headless --path Game --import
godot --windowed --path Game --resolution 1600x900 res://tools/capture_contamination.tscn -- "D:\work space\tank\captures_2026-12-13_vfx001\v02"
```

`data/fixtures/contamination_capture.json`의 값은 촬영 전용입니다. 피 자국 한 행은 순서대로 로컬 x, y, z, 반경(m), 세기입니다. 00~05는 각각 초기화한 뒤 촬영합니다. 06의 혼합 상태에서 130초를 진행해 07을 찍고, 세척 후 21초가 경과한 시점에 08을 찍습니다. 각 상태마다 `_top.png`와 `_close.png`를 저장합니다.

한글 라벨이 있는 근접 화면을 세로로 이어 붙여 가로 1600px, 품질 85의 JPG도 저장합니다. `compare_blood.jpg`, `compare_mud.jpg`, `compare_sewage.jpg`, `compare_dust.jpg`는 기본 상태와 각 오염을, `compare_wet_dry_wash.jpg`는 06·07·08 순서로 보여 줍니다.
