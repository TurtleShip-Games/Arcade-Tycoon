# 아케이드 타이쿤 작업 폴더

Roblox Place `139649162006733`의 로컬 Git 저장소입니다. 이 폴더를 편집기에서 열면 됩니다. 2026-12-29 기준으로 Studio에서 스크립트 14개를 가져왔습니다. GitHub 원격 저장소와 자동 커밋은 설정하지 않았습니다.

## 전체 맵 보관

Studio에서 작업 중인 원본 플레이스를 열고 **파일 → 사본 다운로드**를 선택해 이 폴더에 `ArcadeTycoon.rbxl`로 저장합니다. 다음에 맵 변경을 기록하려면 같은 이름으로 새 사본을 저장하고 변경된 파일을 검토한 뒤 커밋합니다. 맵, 기계 모델, UI, 스크립트가 한 파일에 들어갑니다. 외부 애셋과 서버 데이터 저장소는 별도입니다.

## 코드 동기화

Git은 디스크에 저장된 변경 사항을 추적합니다. Studio와 디스크를 자동으로 맞추려면 Studio 탐색기에서 해당 스크립트나 폴더를 우클릭하고 **Script Sync → Sync with Directory…**를 선택합니다. 아래 경로는 이 저장소 기준입니다.

| Studio 위치 | 로컬 경로 |
| --- | --- |
| ServerScriptService 아래 서버 스크립트 8개 | `ServerScriptService/` |
| ReplicatedStorage 아래 Dollars, StoreLayout | `ReplicatedStorage/` |
| StarterGui → MoneyHUD → WalletController | `StarterGui/MoneyHUD/` |
| StarterGui → StoreManager → StoreEditor | `StarterGui/StoreManager/` |
| StarterPlayer → StarterPlayerScripts 아래 ClaimPrompts, Sprint | `StarterPlayer/StarterPlayerScripts/` |

모델과 UI가 함께 있는 곳에서는 개별 스크립트를 선택합니다. 처음 연결할 때 파일이 두 겹으로 중첩되지 않는지 미리보기에서 확인합니다. 차이가 있다면 추가, 변경, 삭제 목록을 검토한 후 최신 내용을 가진 쪽을 선택합니다. 협업 시 같은 스크립트를 여러 명이 동시에 동기화하면 수정 내용을 덮어쓸 수 있습니다.

## 변경 이력 확인

이 폴더에서 다음 명령을 실행합니다.

```powershell
git status --short
git diff
git log --oneline -5
```

예를 들어 은둔고수 동작을 바꾼 뒤에는 해당 파일만 선택해 기록할 수 있습니다.

```powershell
git add -- ServerScriptService/TestClawMaster.luau
git diff --cached
git commit -m "은둔고수 동작 수정"
```

전체 맵 사본은 `git add -- ArcadeTycoon.rbxl`로 선택합니다. 바이너리 파일은 코드처럼 줄 단위로 비교할 수 없어 스크립트 원본도 함께 관리합니다.

바탕 화면에서 바로 열려면 파일 탐색기에서 이 폴더를 우클릭하고 **더 많은 옵션 표시 → 보내기 → 바탕 화면에 바로 가기 만들기**를 선택합니다.

[Roblox 공식 Script Sync 안내](https://create.roblox.com/docs/scripting/sync)
