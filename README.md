# Ashen Depths

**Ashen Depths**는 검사와 궁수 중 한 직업을 골라 던전을 탐험하는 Godot 2D 액션 로그라이크입니다. 방마다 적을 물리치고, 무기와 증강을 조합해 빌드를 키운 다음, 보스를 쓰러뜨려 다음 층으로 내려갑니다.

[실행과 조작](#실행과-조작) · [직업과 성장](#직업과-성장) · [일반 적과 전투 AI](#일반-적과-전투-ai) · [스테이지와 보스](#스테이지와-보스) · [크레딧](#오픈소스-및-에셋-크레딧)

## 실행과 조작

저장소를 내려받은 뒤 Godot 4.7 에디터에서 [project.godot](project.godot)을 열고 **F5**를 누릅니다. 타이틀에서 직업을 선택하면 던전에 입장합니다.

| 동작 | 기본 입력 | 설명 |
| --- | --- | --- |
| 이동 | `WASD` / 방향키 | 입력 방향으로 이동합니다. |
| 조준과 공격 | 마우스 / 왼쪽 버튼 | 커서 방향으로 공격합니다. 차지 무기는 버튼을 눌러 충전하고 놓으면 공격합니다. |
| 대시 | `Space` | 스태미나를 사용해 이동 입력 방향으로 대시합니다. 이동 입력이 없을 때는 커서 방향으로 대시합니다. |
| 직업 스킬 | `Q` | 선택한 직업의 고유 스킬을 씁니다. 남은 재사용 대기시간은 HUD에 표시됩니다. |
| 상호작용 | `E` | 무기를 줍거나, 상자를 열거나, 차원 포털을 사용합니다. |
| 던전 지도 | `Tab` | 전투 중이 아니면 지도에서 방문한 방을 클릭해 빠르게 이동할 수 있습니다. |
| 능력치 | `V` | 전투 능력치 창을 열고 닫습니다. |
| 일시정지 | `Esc` | 일시정지 메뉴를 엽니다. |

## 직업과 성장

| 직업 | 시작 장비 | 최대 체력 / 스태미나 | 고유 스킬 |
| --- | --- | --- | --- |
| 검사 | 검 | 100 / 3 | **천공 베기**는 전방의 적에게 힘의 500%에 해당하는 물리 피해를 주고 범위 안의 적 투사체를 지웁니다. 재사용 대기시간은 8초입니다. |
| 궁수 | 나무 활 | 85 / 3 | **민트 크로스 돌진**은 시전 중 무적으로 전방을 가로지르며 힘의 300%에 해당하는 물리 피해를 줍니다. 재사용 대기시간은 12초이며, 이 스킬로 직접 적을 처치하면 즉시 초기화됩니다. |

검사는 대시 후 1초 안에 근접 공격을 맞히면 스태미나를 0.5 회복합니다. 두 직업 모두 무기를 바꾼 뒤에도 고유 스킬을 유지합니다.

[검사와 궁수의 직업 스킬 상세](Entity/Player/Skills/README.md)

### 경험치와 증강

적에게서 떨어진 경험치 구슬을 모읍니다. 첫 레벨업에는 경험치 100이 필요하고, 이후 요구량은 레벨마다 25씩 늘어납니다. 레벨이 오르면 세 가지 증강 중 하나를 고릅니다. 일반·희귀·유니크·레전더리 증강으로 체력이나 공격 속도, 치명타, 생명력 흡수 등을 높이거나 출혈과 중독을 공격에 더할 수 있습니다.

[증강 도감과 효과 조합](Entity/Player/Augments/README.md)

### 무기

보상 목록에는 대검, 활, 망치, 도끼, 건틀릿, 단검, 창과 랜스 계열 무기 16종이 있습니다. 화염 대검, 정령활, 천둥 망치, 뼈 대도끼, 아이언 피스트, 성스러운 랜스 등이 포함됩니다.

[무기 도감과 공격 방식](Entity/Items/Weapons/README.md)

### HUD와 능력치

HUD에서 체력, 스태미나, 경험치와 스킬 대기시간을 확인할 수 있습니다. 능력치 창에는 이동 및 공격 속도, 공격 범위, 물리·마법·고정 공격과 방어 수치, 치명타, 관통, 생명력 흡수 등이 표시됩니다.

## 일반 적과 전투 AI

| 적 | 공격 방식 | 기본 체력 | 경험치 |
| --- | --- | ---: | ---: |
| 병사 | 거리를 두고 화살을 쏩니다. | 90 | 25 |
| 오크 | 접근해 여러 근접 공격 모션을 사용합니다. | 150 | 35 |
| 데몬 | 플레이어를 추적해 근접 공격합니다. | 110 | 40 |
| 핏빛 괴물 | 두 가지 근접 공격 모션을 사용합니다. | 220 | 50 |

적은 방에 배치된 생성 지점에서 나타납니다. LimboAI 행동 트리와 던전 내비게이션으로 플레이어를 탐지하고, 종류에 따라 추적하거나 거리를 조절합니다. 근접과 원거리 적이 공격 순서를 공유해 공격이 한꺼번에 시작되는 상황을 줄입니다. 공격에 따라 준비 동작이나 바닥 경고가 표시되며, 타격은 공격 애니메이션에 맞춰 판정됩니다.

## 스테이지와 보스

1. **입장과 탐색.** 시드에 따라 제작된 방과 복도를 배치합니다. 현재 던전 설정은 시작방과 보스방을 포함해 총 7개 방을 사용합니다.
2. **전투방.** 방에 들어가면 적이 나타나고 출입구가 잠깁니다. 적을 모두 처치하면 문이 다시 열리고, 일정 확률로 무기 상자가 나옵니다.
3. **보스전.** 보스방에 들어가면 인트로가 재생됩니다. 홀수 층에서는 데몬 보스, 짝수 층에서는 스켈레톤 보스와 싸웁니다.
4. **보상과 층 이동.** 보스방을 클리어하면 황금 무기 상자와 차원 포털이 나타납니다. 상자에서는 서로 다른 무기 세 가지 중 하나를 고릅니다. 포털 근처에서 `E`를 누르면 새 시드로 생성된 다음 층으로 이동합니다. 장비, 레벨, 증강과 현재 체력을 이어가며, 적의 체력과 주요 공격 수치는 층마다 1.2배씩 누적 보정됩니다.
5. **재도전.** 사망하면 직업, 레벨, 생존 시간, 클리어한 방 수가 표시됩니다. 같은 직업으로 1층에서 다시 시작하거나 타이틀로 돌아갈 수 있습니다.

| 보스 | 주요 패턴 |
| --- | --- |
| 데몬 보스 | 쌍검 검기, 십자 내려찍기, 균열 삼연 돌진, 회전 검기, 핏빛 가시를 사용합니다. 돌진 경로와 바닥 위험 구역에 경고가 표시됩니다. |
| 스켈레톤 보스 | 머리와 양손이 체력을 공유합니다. 오른손은 연속 내려찍기·추적 레이저·부채꼴 탄막, 왼손은 추적 내려찍기·충전 충격파·연속 휩쓸기를 사용하며 양손의 패턴이 겹칠 수 있습니다. |

[던전 생성과 방 제작](Dungeon/README.md) · [보스별 패턴과 스테이지 진행](Entity/Enemy/Boss/README.md)

## 오픈소스 및 에셋 크레딧

| 항목 | 제작자와 사용처 | 라이선스 및 출처 |
| --- | --- | --- |
| Godot Engine | Godot Engine 기여자 · 게임 엔진 | MIT · [공식 라이선스](https://godotengine.org/license/) |
| LimboAI | Serhii Snitsaruk 및 기여자 · 적과 보스의 행동 트리 | 코드 MIT · [원본 프로젝트](https://github.com/limbonaut/limboai) · [동봉 라이선스](addons/limboai/LICENSE.md). 로고와 데모 아트는 CC BY 4.0 · [로고 고지](addons/limboai/LOGO_LICENSE.md) |
| Settings + Menus 1.8.2 | Sean Elovirta · 타이틀, 일시정지, 설정 UI | MIT · [원본 프로젝트](https://github.com/seloc0des/godot-settings-menus) · [동봉 라이선스](addons/settings_menus/LICENSE) |
| Galmuri 2.40.4 | 이민서(quiple) · 기본 UI에 Galmuri11 사용 | SIL OFL 1.1 · [원본 프로젝트](https://github.com/quiple/galmuri) · [동봉 라이선스](asset/Fonts/Galmuri-v2.40.4/LICENSE.txt) |
| pixelfx | Patch 및 Hugo Duprez · 게임에 쓰이는 픽셀 아트 효과 제작 | MIT · [원본 프로젝트](https://github.com/patch-gg/pixelfx) · [라이선스 원문](https://github.com/patch-gg/pixelfx/blob/main/LICENSE) |
| Impact Sounds | Kenney · 발걸음, 피격 및 타격 효과음 | CC0 1.0 · [원본 팩](https://kenney.nl/assets/impact-sounds) · [동봉 라이선스](Audio/Sources/kenney_impact-sounds/License.txt) |
| RPG Audio | Kenney · 메뉴 클릭 등 효과음 | CC0 1.0 · [원본 팩](https://kenney.nl/assets/rpg-audio) · [동봉 라이선스](Audio/Sources/kenney_rpg-audio/License.txt) |
| Wilhelm Scream | 엔티티 효과음 | [저장소 크레딧](Audio/Credits.txt)에 CC0로 기록되어 있습니다. [Wikimedia Commons의 동명 CC0 파일](https://commons.wikimedia.org/wiki/File:Wilhelm_Scream.ogg)은 참고 출처이며, 저장소 파일의 정확한 다운로드 출처는 확인이 필요합니다. |
| Pixel Crawler | Anokolisa · 던전 타일과 소품 | 게임 사용 및 수정 허용, 에셋 자체 판매 제한 · [원작자 페이지](https://anokolisa.itch.io/dungeon-crawler-pixel-art-asset-pack) · [동봉 약관](asset/PixelCrawler/Terms.txt) |
| 오리지널 적 스프라이트 | 병사, 오크, 악마, 블러드 몬스터 | 프로젝트용으로 AI 이미지 생성 후 Godot 애니메이션 시트로 편집 |

`Audio/Sources/Original`의 음원, `asset/AI_Generated_Effect`와 `asset/GeneratedFX`의 효과 및 위에 열거되지 않은 그래픽은 제작자와 사용 조건을 확인할 기록이 필요합니다. 각 항목의 라이선스는 해당 리소스에 적용되며, 저장소에는 프로젝트 전체에 적용되는 라이선스가 명시되어 있지 않습니다.

## 프로젝트 구조

| 위치 | 내용 |
| --- | --- |
| [UI/Title](UI/Title) | 타이틀 씬, 직업 선택 |
| [UI/Prototypes](UI/Prototypes) | 메뉴 레이아웃 시안 |
| [Entity/Player](Entity/Player) | 플레이어, 직업 데이터, 무기, HUD |
| [Entity/Enemy](Entity/Enemy) | 적 씬, AI 행동, 적 체력 표시 |
| [Entity/Effects](Entity/Effects) | 참격·타격·관통 명중 연출 |
| [Dungeon/Generation](Dungeon/Generation) | 던전 생성, 배치, 검증, 내비게이션 |
| [Dungeon/Modules](Dungeon/Modules) · [Dungeon/Authored](Dungeon/Authored) | 방과 복도의 공통 코드 및 제작된 씬 |
| [Dungeon/Presentation](Dungeon/Presentation) | 조명, 미니맵, 시야 가림 |
| [Dungeon/Tests](Dungeon/Tests) | 검증 스크립트와 테스트 씬 |
| [Audio](Audio) | 오디오 매니저, 버스 설정, 음원과 크레딧 |
| [asset](asset) | 스프라이트, 타일, 텍스처 원본 |

전투만 확인하려면 [CombatSandbox.tscn](Dungeon/Tests/CombatSandbox.tscn)을 열고 F6으로 실행합니다.
