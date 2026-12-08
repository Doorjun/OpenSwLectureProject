# Ashen Depths

**검사와 궁수로 던전을 돌파하는 2D 픽셀 아트 액션 로그라이크**

직업을 고르고, 전투에서 얻은 무기와 증강으로 빌드를 키우세요. 층마다 다른 배치의 던전을 탐험하고, 보스를 쓰러뜨려 다음 층으로 내려갑니다.

[실행하기](#실행하기) · [조작법](#조작법) · [게임 플레이](#게임-플레이) · [개발자 문서](#개발자-문서) · [크레딧](#크레딧)

![횃불이 켜진 던전 입구와 게임 시작 메뉴가 보이는 Ashen Depths 타이틀 화면](docs/images/title-screen.png)

## 실행하기

**권장 환경** · Windows 64비트, Godot 4.7.2 표준 에디터. 적의 행동 트리에 쓰는 LimboAI는 저장소에 포함되어 있습니다. [Godot 4.7.2 다운로드](https://godotengine.org/download/archive/4.7.2-stable/)

1. GitHub에서 **Code → Download ZIP**으로 내려받아 압축을 풀거나, 아래 명령으로 복제합니다.

   ```sh
   git clone https://github.com/Doorjun/OpenSwLectureProject.git
   ```

2. Godot 프로젝트 관리자에서 **가져오기**를 눌러 저장소의 [project.godot](project.godot) 파일을 선택합니다.
3. 리소스 가져오기가 끝나면 `F5`를 누릅니다. 타이틀에서 **게임 시작 → 직업 선택 → 던전 입장** 순으로 진행합니다.

## 조작법

| 동작 | 기본 입력 |
| --- | --- |
| 이동 | `WASD` 또는 방향키 |
| 조준 및 공격 | 마우스로 조준 · 왼쪽 버튼으로 공격 |
| 대시 | `Space` |
| 직업 스킬 | `Q` |
| 상호작용 | `E` · 무기 줍기, 상자 열기, 상인에게 말 걸기, 포털 이용 |
| 던전 지도 | `Tab` |
| 능력치 | `V` |
| 일시정지 | `Esc` |

대시는 스태미나를 소모합니다. 이동 입력이 있으면 그 방향으로, 입력이 없으면 커서 방향으로 대시합니다. 차지 무기는 마우스 왼쪽 버튼을 눌러 충전한 뒤 놓으면 공격합니다. 전투가 끝난 뒤 지도에서 방문하고 클리어한 방을 클릭하면 빠르게 이동할 수 있습니다.

## 게임 플레이

### 직업 선택

| 직업 | 시작 무기 | 최대 체력 · 스태미나 | 고유 스킬 |
| --- | --- | --- | --- |
| 검사 | 검 | 100 · 3 | **천공 베기** · 전방을 베고 범위 안의 적 투사체를 지웁니다. 재사용 대기시간은 8초입니다. |
| 궁수 | 나무 활 | 85 · 3 | **민트 크로스 돌진** · 무적 상태로 돌진하며 공격합니다. 재사용 대기시간은 12초이며, 직접 적을 처치하면 즉시 초기화됩니다. |

검사는 대시 직후 1초 안에 근접 공격을 맞히면 스태미나를 0.5 회복합니다. 두 직업 모두 무기를 바꿔도 고유 스킬을 유지합니다. [직업과 스킬 상세](Entity/Player/Skills/README.md)

### 탐험과 성장

1. **방을 탐험합니다.** 시드에 따라 미리 제작한 방과 복도가 배치됩니다. 기본 구성은 시작방과 보스방을 포함해 7개 방입니다. 전투방에 들어가면 문이 잠기고, 적을 모두 물리치면 문이 열립니다. 일정 확률로 무기 상자도 등장합니다.
2. **무기와 증강을 조합합니다.** 경험치 구슬을 모아 레벨이 오를 때마다 증강 세 가지 중 하나를 고릅니다. 공격 속도나 치명타를 높이거나 공격에 출혈과 중독을 더할 수 있습니다. 보상 무기는 16종입니다. 적을 처치해 모은 골드는 시작방의 여행 상인에게서 무기와 증강을 사는 데 쓰입니다.
3. **보스를 쓰러뜨리고 다음 층으로 내려갑니다.** 홀수 층에는 데몬 보스, 짝수 층에는 스켈레톤 보스가 등장합니다. 황금 무기 상자에서 후보 세 가지 중 하나를 선택하고, 차원 포털에 가까이 다가가 `E`를 누르면 다음 층으로 이동합니다. 장비, 레벨, 증강, 현재 체력과 골드는 이어지며, 적의 체력과 주요 공격 능력치는 층마다 1.2배씩 높아집니다.
4. **결과를 확인하고 재도전합니다.** 사망하면 직업, 레벨, 생존 시간, 클리어한 방 수가 표시됩니다. 재도전은 같은 직업과 시드로 1층에서 시작합니다.

[무기 도감](Entity/Items/Weapons/README.md) · [증강 도감](Entity/Player/Augments/README.md) · [보스 패턴](Entity/Enemy/Boss/README.md)

![두 자루의 검을 든 데몬 보스 쌍수의 아지노스가 등장하는 장면](docs/images/demon-boss.png)

<details>
<summary>일반 적과 전투 AI</summary>

| 적 | 공격 방식 | 기본 체력 | 경험치 |
| --- | --- | ---: | ---: |
| 병사 | 거리를 두고 화살을 쏩니다. | 90 | 25 |
| 오크 | 접근해 여러 근접 공격을 사용합니다. | 150 | 35 |
| 데몬 | 플레이어를 추적해 근접 공격합니다. | 110 | 40 |
| 핏빛 괴물 | 두 가지 근접 공격을 사용합니다. | 220 | 50 |

적은 LimboAI 행동 트리와 던전 내비게이션을 사용해 접근하거나 거리를 조절합니다. 근접 적과 원거리 적은 공격 순서를 공유합니다. 일부 공격은 준비 동작이나 바닥 경고로 예고됩니다.

</details>

## 개발자 문서

| 경로 | 내용 |
| --- | --- |
| [Dungeon/](Dungeon/README.md) | 방·복도 모듈, 시드 기반 던전 생성, 배치 검증 및 테스트 명령 |
| [Entity/Player/](Entity/Player) · [Entity/Items/](Entity/Items) | 직업, 전투, HUD, 경험치와 무기 보상 |
| [Entity/Enemy/](Entity/Enemy) · [Entity/Enemy/Boss/](Entity/Enemy/Boss/README.md) | 일반 적의 행동 트리와 보스 패턴 |
| [UI/](UI) · [Audio/](Audio) | 타이틀, 보상 선택, 게임 오버 화면과 오디오 |

전투만 확인하려면 Godot에서 [CombatSandbox.tscn](Dungeon/Tests/CombatSandbox.tscn)을 열고 `F6`을 누릅니다. 실행 파일을 만들려면 에디터와 같은 버전의 내보내기 템플릿을 설치하고 **프로젝트 → 내보내기 → Windows Desktop** 프리셋을 사용합니다. [내보내기 설정](export_presets.cfg)

## 크레딧

프로젝트 전체에 적용되는 라이선스는 저장소에 명시되어 있지 않습니다. 엔진, 플러그인, 글꼴, 음원과 그래픽에는 아래 항목별 라이선스와 사용 조건이 적용됩니다.

<details>
<summary>오픈소스와 에셋 출처</summary>

| 항목 | 제작자와 사용처 | 라이선스 및 출처 |
| --- | --- | --- |
| Godot Engine | Godot Engine 기여자 · 게임 엔진 | MIT · [공식 라이선스](https://godotengine.org/license/) |
| LimboAI | Serhii Snitsaruk 및 기여자 · 적과 보스의 행동 트리 | 코드 MIT · [원본 프로젝트](https://github.com/limbonaut/limboai) · [동봉 라이선스](addons/limboai/LICENSE.md) · 로고 및 데모 아트 CC BY 4.0 · [로고 고지](addons/limboai/LOGO_LICENSE.md) |
| Settings + Menus 1.8.2 | Sean Elovirta · 타이틀, 일시정지, 설정 UI | MIT · [원본 프로젝트](https://github.com/seloc0des/godot-settings-menus) · [동봉 라이선스](addons/settings_menus/LICENSE) |
| Galmuri 2.40.4 | 이민서(quiple) · 기본 UI에 Galmuri11 사용 | SIL OFL 1.1 · [원본 프로젝트](https://github.com/quiple/galmuri) · [동봉 라이선스](asset/Fonts/Galmuri-v2.40.4/LICENSE.txt) |
| pixelfx | Patch 및 Hugo Duprez · 픽셀 아트 효과 | MIT · [원본 프로젝트](https://github.com/patch-gg/pixelfx) · [라이선스 원문](https://github.com/patch-gg/pixelfx/blob/main/LICENSE) |
| Impact Sounds | Kenney · 발걸음, 피격 및 타격 효과음 | CC0 1.0 · [원본 팩](https://kenney.nl/assets/impact-sounds) · [동봉 라이선스](Audio/Sources/kenney_impact-sounds/License.txt) |
| RPG Audio | Kenney · 메뉴 클릭 등 효과음 | CC0 1.0 · [원본 팩](https://kenney.nl/assets/rpg-audio) · [동봉 라이선스](Audio/Sources/kenney_rpg-audio/License.txt) |
| Wilhelm Scream | 엔티티 효과음 | 저장소 크레딧에 CC0로 기록되어 있으며, 정확한 다운로드 출처는 확인이 필요합니다. [저장소 크레딧](Audio/Credits.txt) · [Wikimedia Commons의 동명 음원](https://commons.wikimedia.org/wiki/File:Wilhelm_Scream.ogg) |
| Pixel Crawler | Anokolisa · 던전 타일과 소품 | 게임 사용 및 수정 허용, 에셋 자체 판매 제한 · [원작자 페이지](https://anokolisa.itch.io/dungeon-crawler-pixel-art-asset-pack) · [동봉 약관](asset/PixelCrawler/Terms.txt) |
| 오리지널 적 스프라이트 | 병사, 오크, 악마, 블러드 몬스터 | 프로젝트용으로 AI 이미지를 생성하고 Godot 애니메이션 시트로 편집 |

`Audio/Sources/Original`의 음원, `asset/AI_Generated_Effect`와 `asset/GeneratedFX`의 효과, 위에 열거하지 않은 그래픽의 제작자와 사용 조건은 확인이 필요합니다.

</details>
