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

- 티거는 여러 메시로 나뉘어 있습니다. 각 조각에서 높이를 다시 0부터 계산하면 오염선이 끊어집니다. 등록 시 각 메시의 로컬 변환을 인스턴스 유니폼에 저장하고, 루트 좌표계로 변환한 AABB를 합쳐 공통 높이로 씁니다. 아주 긴 장식물도 높이에 포함됩니다.
- 대상별로 새 `ShaderMaterial`을 만들고 해당 대상의 메시끼리 공유합니다. 오염이 있을 때만 `material_overlay`를 사용하며 사라지면 기존 오버레이를 복원합니다. 원본 재질은 변경하지 않습니다. 여러 층이 겹쳐도 표면 디테일이 남도록 Forward+의 불투명 패스 화면 텍스처에서 명암을 읽습니다.
- 물·구정물·진흙은 아래부터 쌓입니다. 먼지는 위쪽 면에 많이 쌓이고 액체 얼룩과 겹치는 부분이 어두워집니다. 피는 위치가 있으면 국소적으로 튀고 위치가 없으면 노이즈로 흩어집니다. `kind = "water"`의 전체 적용은 약하게 씻으며, 국소 물방울은 해당 부위만 젖게 표시합니다.
- 젖음은 대상의 종류별로 공유합니다. 게임이 RUN 상태일 때만 자동으로 건조합니다. 빗방울마다 다른 시각을 저장하지 않습니다. 스킨드 메시의 자국은 모델 공간에 투영하므로 관절을 크게 움직일 때 표면을 따라 고정되지 않을 수 있습니다. 등록 후 새로 추가된 메시도 자동 수집하지 않습니다.

## 캡처 재현

저장소 루트에서 Godot 4.8 Forward+로 실행합니다. 마지막 `--` 뒤에 원하는 절대 출력 경로를 지정할 수 있습니다.

```powershell
godot --headless --path Game --import
godot --windowed --path Game --resolution 1600x900 res://tools/capture_contamination.tscn -- "D:\work space\tank\captures_2026-12-13_vfx001"
```

`data/fixtures/contamination_capture.json`의 값은 촬영 전용입니다. 피 자국 한 행은 순서대로 로컬 x, y, z, 반경(m), 세기입니다. 00~05는 각각 초기화한 뒤 촬영합니다. 06의 혼합 상태에서 130초를 진행해 07을 찍고, 세척 후 21초가 경과한 시점에 08을 찍습니다. 각 상태마다 `_top.png`와 `_close.png`를 저장합니다.
