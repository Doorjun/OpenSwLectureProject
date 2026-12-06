# 방 → 복도 씬 하나 → 방 던전 생성

Godot **4.7.2.stable.steam**에서 확인한 생성 시스템이다. 시작 방을 원점에 놓고, 미리 제작한 복도 씬 하나의 출구를 기준으로 다음 방의 위치를 정한다. 방과 복도 모두 런타임 타일 그리기·삭제·크기 변경·회전·스케일 변경을 하지 않는다.

## 실행과 직접 확인

- 프로젝트 실행(F5): 기존 타이틀에서 게임 시작. 기존 UI와 **New Seed / Same Seed** 버튼을 사용한다.
- `Dungeon/Tests/PlayAlignmentStage.tscn`을 열고 루트의 **Example**을 선택한 뒤 F6으로 실행한다. 기존 플레이어로 직접 걸어볼 수 있다.
  - A: 시작 방 → 직선 복도 1개 → 다음 방
  - B: 시작 방 → 코너 복도 1개 → 다음 방
  - C: 시작 방 → 코너 복도 → 방 → 직선 복도 → 방
- 에디터에서 배치만 확인하려면 `Tests/Generated/TestAStraight.tscn`, `TestBCorner.tscn`, `TestCThreeRooms.tscn`을 연다. 이 파일들은 Gate 개방 상태까지 저장한 검증용 스냅샷이다.

![3방 순차 연결](Tests/Generated/TestC.png)

실제 에디터에서 연 화면: [직선 A](Tests/Generated/EditorA.png), [코너 B](Tests/Generated/EditorB.png), [3방 C](Tests/Generated/EditorC.png).

최종 랜덤 생성 화면: [전체 배치](Tests/Generated/RandomDungeon.png), [연결부](Tests/Generated/RandomEntrance.png), [플레이어와 기존 UI](Tests/Generated/RandomGameplay.png).

## 기존 구조와 충돌했던 부분

이전 `Room.open_door()`는 벽을 지우고 바닥을 그렸다. 이 동작을 제거했다. 이전 복도 전용 검증은 방의 입구와 내부 통과 가능성을 충분히 검사하지 않았으며, 등록 목록에 내장 PackedScene과 파일 참조도 섞여 있었다.

기존 `Rooms/`, `Corridors/`, `Tiles/`, 원본 테스트 맵과 에셋은 덮어쓰거나 삭제하지 않았다. 새 **Authored/** 폴더에 완성된 지형과 Gate를 저장하고 등록 목록을 그 씬들로 교체했다. 원본 방의 타일·장식을 복제해 입구가 미리 준비된 방으로 만들었다. 지형 준비는 신규 씬 제작 단계에서만 수행했고 생성기는 저장된 씬만 읽는다.

Player / Entity / Enemy / 무기·전투 구현은 이 재설계에서 수정하지 않았다. 작업 중 별도로 저장된 사용자 변경은 되돌리지 않았다. 기존 Dungeon UI 하위 노드와 버튼 연결은 변경 전 내용과 동일하다.

## 파일과 책임

| 파일 | 역할 |
| --- | --- |
| `Generation/PortAlignment.gd` (신규) | 순수 타일 좌표 계산. 전체 폭 정렬과 방·복도·방 배치 제안 |
| `Modules/ModuleCatalog.gd` (신규) | 방·복도 공통 메타데이터와 지형/Gate/내부 연결성 검사 |
| `Generation/DungeonAssembler.gd` (신규) | 확정된 계획을 PackedScene으로 배치하고 Gate만 개방 |
| `Generation/DungeonGenerator.gd` (교체) | 미사용 방 출입구 선택, 복도·방 후보 탐색, 시드, 백트래킹, 종단 배치 |
| `Generation/DungeonValidator.gd` (교체) | 최종 월드의 겹침, 연결 수, 전체 폭, Gate 상태, flood fill 검사 |
| `Generation/DungeonManager.gd` (변경) | 카탈로그 → 계획 → 배치 → 검증 → 월드 교체, 플레이어·적·재생성 관리 |
| `Modules/DungeonModule.gd`, `Modules/Room.gd` (변경) | 공통 Gate 제어. 방의 런타임 타일 편집 제거, 적 배치 유지 |
| `Modules/ConnectionPoint.gd` (변경) | ConnectionPort 데이터 제공, Gate 참조 경로. 기존 타일 드래그 기능 유지 |
| `Dungeon.tscn` (변경) | 새 Authored 씬 등록. 기존 UI·시드 버튼 유지 |
| `addons/dungeon_module_editor/plugin.gd` (변경) | 기존 편집 기능 유지, 단계별 씬을 에디터에서 검사하는 테스트 진입점 추가 |
| `Authored/Rooms/*.tscn` (신규 3개) | StartRoom, CombatRoom, OffsetRoom. 완성된 입구 지형과 개별 Gate |
| `Authored/Corridors/*.tscn` (신규 10개) | 가로·세로 직선 2종, 코너 4종, 막다른 길 4종 |
| `Tests/TestAlignmentStages.gd`, `TestStageEditor.gd` (신규) | A/B/C 수동 선택 배치, 실제 에디터 로드와 화면 캡처 |
| `Tests/TraversalChecks.gd` (신규) | 실제 플레이어 형상 이동, 폭 전체 왕복 통과, 닫힌 Gate·종단 벽 검사 |
| `Tests/TestLayoutSearch.gd` (신규) | 시드 재현성·겹침·백트래킹 검사 |
| `Tests/TestDungeon.gd` (갱신) | 랜덤 월드, 재생성, 지형 불변, Gate 독립성, 기존 전투 회귀 검사 |
| `Tests/PlayAlignmentStage.gd/.tscn`, `TestSavedStages.gd` (신규) | 저장된 A/B/C 씬 직접 플레이 및 재로드 후 물리 검사 |
| `Tests/Generated/` (신규) | 검증 결과 씬과 게임/에디터 스크린샷 |

이전 `CorridorPlanner.gd`, `CorridorGenerator.gd`와 해당 UID는 새 정렬·카탈로그·배치 계층으로 교체하여 제거했다. 기존 방·복도 에셋 파일은 제거하지 않았다. `Modules/RoomDoor.gd`, `Modules/ModuleBounds.gd`, 기존 TileSet은 재사용한다.

## 연결 규칙과 생성 순서

1. 카탈로그에서 모든 후보의 완성된 지형을 검증한다. 각 출입구 폭 전체에 바닥이 있고 영구 충돌이 없어야 하며, 방의 스폰 또는 복도 반대편까지 연결되어야 한다.
2. 시작 방의 모듈 원점을 `(0, 0)`에 놓는다.
3. 이미 놓인 방의 미사용 ConnectionPort를 고른다.
4. 반대 방향·같은 폭의 입구를 가진 복도 **한 개**를 선택한다.
5. `복도 원점 = 방 원점 + 방 출입구 셀 + 바깥 방향 - 복도 입구 셀`로 정렬한다.
6. 복도 출구에서 같은 계산을 적용해 새 방의 원점을 구한다. 직선과 코너 모두 같은 함수를 사용한다.
7. Bounds 겹침과 입구 폭 전체의 셀 정렬을 확인한다. 성공하면 방과 복도를 함께 확정한다.
8. 실패하면 다른 방·복도·출입구 조합을 시도한다. 이후 확장이 막히면 이전 배치를 취소하고 백트래킹한다. 기본 제안 한도는 20,000회다.
9. 목표 방 수에 도달하면 미사용 출입구에 공간이 맞는 1입구 종단을 붙인다. 맞는 종단이 없으면 Gate를 닫아 둔다.
10. 씬을 배치하고 실제 연결된 Gate의 `enabled`만 끈다. 전체 검증에 성공한 경우에만 이전 던전을 교체한다.

인접한 두 입구는 같은 셀에 겹치는 것이 아니라 **경계를 사이에 둔 인접 셀**이다. 방향이 반대이고 폭의 모든 셀이 정확히 일치해야 한다. Gate의 위치는 장애물이 문을 덮는지 검사할 때만 사용하며, 모듈 위치 계산에는 절대 사용하지 않는다.

계획에는 `rooms`, `edges`, `caps`가 분리되어 저장된다. 방 3개라면 방 사이 연결 복도는 정확히 2개이며, 종단은 별도다. 같은 시드·씬·설정은 같은 배치를 재현한다. 이전 알고리즘의 같은 숫자 시드와 지도 모양이 같다는 의미는 아니다.

## 모듈과 출입구 편집

```text
Room 또는 Corridor
  Ground / Wall / Carpet / Props / 추가 TileMapLayer
  Bounds + ModuleBounds.gd
  Connections (기본 transform 유지)
	North / East / South / West + ConnectionPoint.gd
	  Gate : TileMapLayer
  PlayerSpawn (방)
  MonsterSpawns : TileMapLayer + Spawning/MonsterSpawnLayer.gd (방)
```

### 몬스터 배치

방 씬에서 **MonsterSpawns** 레이어를 선택하고 TileMap 팔레트의 **Monsters** 씬 컬렉션으로 몬스터를 칠한다. 공용 TileSet은 `Tiles/Monsters.tres`이며 기존 원거리 적, Soldier, Orc, Demon, BloodMonster가 등록되어 있다. 셀 하나가 해당 종류의 몬스터 한 마리를 의미한다. 지우개로 지우면 해당 스폰이 제거된다.

에디터에는 몬스터 스프라이트가 미리 보인다. 씬 컬렉션에는 `Spawning/*Spawn.tscn` 마커를 등록하고 각 마커의 **Enemy Scene**에 실제 적 씬을 지정한다. 새 몬스터는 마커 씬을 복제한 뒤 Enemy Scene과 Preview 텍스처를 바꾸고 씬 컬렉션에 추가한다.

실제 적은 던전 배치·검증과 플레이어 생성 이후에 만들어진다. **Spawn Enemies**를 끄면 생성되지 않는다. 스폰 레이어는 바닥·충돌·내비게이션에 참여하지 않으며 방마다 한 번만 생성한다. 기존 방의 적 종류와 수를 유지하면서 위치를 16px 셀 중심으로 옮겼다. 예전 저장 씬의 `EnemySpawns` 데이터도 읽을 수 있다.

보스룸은 `Modules/BossRoom.gd`를 사용한다. 팔레트의 **BossSpawn**은 **Is Boss**가 켜진 마커이며, 기본 Enemy Scene은 BloodMonster다. 다른 보스로 바꾸려면 이 마커의 Enemy Scene과 Preview를 교체한다. 플레이어가 입구 안쪽으로 들어오면 모든 Gate가 닫히고, 보스 마커로 생성된 적을 모두 처치하면 연결된 출입구가 다시 열린다. 일반 몬스터가 남아 있어도 보스를 처치하면 해제된다. 보스 표시 없이 제작한 보스룸은 방에 배치한 적 전체를 처치 대상으로 사용한다.

`Authored/Rooms/BossRoom.tscn`은 독립 씬이므로 지형·Gate·스폰 노드를 직접 편집할 수 있다. 출입구를 없앨 때는 `Connections/방향` 노드 전체를 삭제하고, 해당 입구의 지형을 벽으로 막는다. 남기는 출입구에는 전투 중 봉쇄할 Gate가 필요하다. 방의 공통 기능은 Room.gd, 보스 전투 기능은 이를 상속한 BossRoom.gd에서 재사용한다.

`Modules/ConnectionPoint.gd` 노드가 ConnectionPort 역할을 한다. 기존 이름과 씬 참조를 유지했다.

- **Cell: Vector2i**는 모듈 기준 타일 셀 좌표다. `Connections`는 위치 0, 회전 0, 스케일 1을 유지한다.
- 마커 MOVE 핸들은 16×16 타일 중심으로 스냅한다. 인스펙터 Cell 입력도 가능하다. `(2, 3)`은 픽셀 `(40, 56)`이다.
- WIDTH는 정수 타일 개수이며 반투명 사각형으로 보인다. DIRECTION은 바깥 방향 화살표다.
- Bounds의 모서리 핸들은 크기, 가운데 핸들은 위치를 타일 격자에 맞춰 조정한다.
- Undo/Redo와 저장을 지원한다. 편집 표시 노드는 게임 물리 충돌을 만들지 않는다.
- 기존 Depth 값은 호환/편집 표시로 남아 있지만 생성 중 벽을 파내는 기능으로 사용하지 않는다.

**새 방은 Authored/Rooms의 씬, 새 복도는 Authored/Corridors의 씬을 복제해 제작하는 것을 권장한다.** 기본 직선은 12×5 또는 5×12, 코너는 27×21 또는 21×27, 종단은 5×7 또는 7×5다. 모두 저장된 고정 크기이며 생성 중 늘어나지 않는다.

문 폭 전체에 바닥을 미리 그리고 영구 벽을 제거한다. Gate는 그 폭을 막는 충돌 타일을 미리 갖는다. `Gate Path`는 장애물 노드 참조이며 위치 계산 기준이 아니다. Gate 위치를 잘못 옮기면 생성 위치가 달라지는 대신 카탈로그 검증에서 오류가 난다. 마커를 이동하거나 폭을 바꾸면 지형과 Gate도 에디터에서 맞춰야 한다.

Dungeon 인스펙터에서 **Start Room Scene / Room Scenes / Corridor Scenes / Room Count / Corridor Width / Dungeon Seed / Randomize Seed**를 설정한다. 기존 Gate 없는 원본 방은 새 생성기에 그대로 등록할 수 없으며, 준비된 Authored 복사본을 사용한다. 생성 실패 시 `last_error`와 UI에 이유를 표시하고 기존 월드와 플레이어는 유지한다.

## 검증 결과

각 단계를 순서대로 구현하고 확인했다.

| 사례 | 배치 | 실제 플레이어 이동 |
| --- | --- | --- |
| A 직선 | 방 2개 + 복도 1개 | 57칸 통과 |
| B 코너 | 방 2개 + 복도 1개 | 79칸 통과 |
| C 순차 연결 | 방 3개 + 복도 2개 | 213칸 통과 |

- A/B/C 모두 실제 Godot 에디터에서 결과 씬을 열고 스크린샷을 확인했다.
- 검증용 씬 저장 후 재인스턴스화 시 위치·타일·Gate 활성 상태가 같은지 검사했다. 저장된 씬을 직접 플레이하는 경로에서도 총 349칸을 실제 충돌 이동했다.
- 100개 시드 × 16방: 재현성·겹침 없음. 의도적으로 막히는 후보로 실제 백트래킹과 다른 조합의 성공을 확인했다.
- 25개 던전의 실제 Player 형상 검사: **24,659칸 이동, 출입구 폭 전체 양방향 1,854회 통과, 닫힌 Gate 11개, 종단 199개** 검사 통과.
- 방과 복도 모두 원본 PackedScene의 `tile_map_data` 및 레이어 transform이 런타임과 동일한지 검사했다.
- Gate 이동이 배치 좌표에 영향을 주지 않는지, 잘못된 Gate·영구 벽·끊긴 복도 내부를 거부하는지 검사했다.
- 동일 시드 재생성, 플레이어 중복 방지, 실패 시 기존 던전 보존을 확인했다.
- 이동·대시·스태미나·HP UI·펀치 피해·적 탄환·카메라 회귀 검사 통과.
- 기존 Bounds/ConnectionPoint 편집기의 드래그·정수 셀·확대/이동·Undo/Redo·저장 검사 통과.
- 타이틀 진입, 기본 적 배치, Same Seed / New Seed 버튼 동작 검사 통과.

Headless 로드만으로 통과 가능성을 판단하지 않았다. 엔진의 실제 CharacterBody2D 충돌 이동을 검사하고, 별도로 실제 렌더러와 에디터 화면을 확인했다. 에디터 자동화는 EditorInterface/EditorPlugin을 사용했으며 사람이 OS 마우스로 직접 플레이한 검사는 아니다.

```text
godot --headless --path . --script res://Dungeon/Tests/TestAlignmentStages.gd -- --stage=A
godot --headless --path . --script res://Dungeon/Tests/TestAlignmentStages.gd -- --stage=B
godot --headless --path . --script res://Dungeon/Tests/TestAlignmentStages.gd -- --stage=C
godot --headless --path . --script res://Dungeon/Tests/TestSavedStages.gd
godot --headless --path . --script res://Dungeon/Tests/TestLayoutSearch.gd
godot --headless --path . --script res://Dungeon/Tests/TestDungeon.gd
godot --headless --editor --path . -- --test-dungeon-editor
```

에디터 화면 재생성은 그래픽 모드의 `--editor -- --inspect-dungeon-stage --stage=A`로 실행한다. B/C도 같다. 잘못된 종단만 등록하는 테스트의 WARNING은 의도적인 실패 입력이다. 로그에 `SCRIPT ERROR`가 있으면 결과 숫자나 프로세스 종료 코드가 0이어도 통과로 취급하면 안 된다.

## 현재 범위와 한계

- 16px 사각 격자, 회전·스케일 없는 모듈, 직선/코너 2입구 및 종단 1입구를 지원한다.
- 기존 방 데이터 호환성 때문에 한 방향에 출입구는 하나다. T자/십자 복도와 루프 그래프는 미구현이다.
- Bounds의 전체 사각형으로 겹침을 검사하므로 L자 바깥 빈 공간에는 다른 모듈을 끼워 넣지 않는다.
- Gate는 TileMapLayer다. 별도 PhysicsBody2D 장애물은 현재 카탈로그가 명시적으로 거부한다. 셀 밖으로 돌출되는 커스텀 타일 충돌은 별도 검증이 필요하다.
- 탐색 한도 내에서 해를 찾지 못하면 실패한다. 어떤 씬 조합에서도 무조건 던전이 생성된다는 보장은 없다.
- 적 AI의 통로 우회 길찾기나 보스/상점 배치 규칙은 변경하지 않았다.
- `.godot/author_gated_modules.gd`는 신규 씬을 준비한 일회성 작성 도구이며 런타임 의존성이 아니다. 일반 편집은 저장된 Authored 씬의 TileMapLayer에서 수행한다.
