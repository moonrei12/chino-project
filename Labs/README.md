# Labs — 독립 시험 프로젝트

본 게임(`Game/`)과 분리된 Godot 시험 프로젝트입니다. 각 폴더가 따로 `project.godot`을 가집니다.

| 폴더 | 내용 | 원본 작업 폴더 |
|---|---|---|
| [Borough_Fork_P01](Borough_Fork_P01/README_KO.md) | 실사풍 쿼터뷰 런던(보로) 거리 + 티거 시험판. 무감속 충돌, 외벽 파손, 군중 부하, 상가·창문·지붕·조명·도로·날씨·파손·차량 압착·성능·하차 조작과 좀비 전투(P01~P60) | `D:\work space\tank\Borough_Fork_P01` (Codex 작업 "티거 실사풍 탑다운 모델링") |

- 올리지 않은 것: `.godot/`, `_qa`의 PNG·JPG·영상과 내보낸 실행파일(.exe·.pck, 합계 약 22 GB). 원본 작업 폴더에 남아 있습니다. 문서의 `_qa/*.png` 링크는 원본 폴더에서 열립니다.
- 실행: Godot 4.8로 폴더의 `project.godot`를 열거나 `Play_*.cmd`.

## P60 하차 전투 시험

[Borough_Fork_P01/Play_Foot_Combat.cmd](Borough_Fork_P01/Play_Foot_Combat.cmd) 또는 Godot 4.8에서 프로젝트 경로를 지정하고 사용자 인수로 `fleet_streets foot_combat`을 전달합니다. F로 내리면 좀비 18마리가 접근합니다. Tab으로 클로이 베넷의 스탯과 탄창을 확인합니다. [조작법과 검증 결과](Borough_Fork_P01/P60_COMBAT_KO.md)를 참고하세요. P58~P60의 원본 측정 로그와 캡처는 로컬에 보관합니다.
