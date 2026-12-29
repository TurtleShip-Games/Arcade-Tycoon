# 아케이드 타이쿤 작업 폴더

Roblox Place `139649162006733`의 로컬 Git 저장소입니다. 이 폴더를 편집기에서 열면 됩니다. 2026-12-29 기준으로 Studio에서 스크립트 14개를 가져왔습니다. GitHub 원격 저장소와 자동 커밋은 설정하지 않았습니다.

## 전체 맵 보관

Studio에서 작업 중인 원본 플레이스를 열고 **파일 → 사본 다운로드**를 선택해 이 폴더에 `ArcadeTycoon.rbxl`로 저장합니다. 다음에 맵 변경을 기록하려면 같은 이름으로 새 사본을 저장하고 변경된 파일을 검토한 뒤 커밋합니다. 맵, 기계 모델, UI, 스크립트가 한 파일에 들어갑니다. 외부 애셋과 서버 데이터 저장소는 별도입니다.

## 코드 동기화

Git은 디스크에 저장된 변경 사항을 추적합니다. Studio와는 상위 폴더의 `default.project.json`을 사용해 Rojo로 동기화합니다. 명령어와 첫 연결 시 확인할 내용은 [상위 README](../README.md)에 있습니다.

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
