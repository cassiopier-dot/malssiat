# 말씨앗 토론 연습 · 안드로이드 앱 만들기

이 폴더는 말씨앗 앱(웹 앱)을 안드로이드 앱(APK)으로 감싼 프로젝트예요.
GitHub가 알아서 APK를 만들어 주도록 설정해 두었어요. 컴퓨터에 따로 설치할 것은 없어요.

## 1. GitHub에 올리기 (처음 한 번)

1. github.com 에 로그인해서 오른쪽 위 **+ → New repository** 를 눌러요.
2. 이름은 아무거나(예: `malssiat`), **Private**(비공개)로 두고 **Create repository** 를 눌러요.
3. 새 저장소 화면에서 **uploading an existing file** 링크를 눌러요.
4. 압축을 푼 폴더 **안에 있는 것 전부**(`android`, `www`, `package.json` 등)를 끌어다 놓고 **Commit changes** 를 눌러요.
   - `.github` 폴더(점으로 시작해서 안 보일 수 있어요)도 같이 올라가야 해요. 파일 탐색기에서 "숨긴 항목 보기"를 켜 주세요.
   - 올린 뒤 저장소에 `.github/workflows/build-apk.yml` 이 보이는지 확인해요. 없으면 **Add file → Create new file** 에서 이름을 `.github/workflows/build-apk.yml` 로 쓰고 같은 내용을 붙여 넣어요.

## 2. APK 받기

1. 저장소 위쪽 **Actions** 탭을 열면 "APK 만들기"가 자동으로 돌아가요(약 5~8분).
   - 안 돌고 있으면 왼쪽 "APK 만들기" → **Run workflow**.
2. 초록색 체크가 뜨면 그 실행을 눌러요. 맨 아래 **Artifacts** 에 `malssiat-apk` 가 있어요.
3. 내려받은 zip을 풀면 `app-debug.apk` 가 나와요.

## 3. 폰에 설치하기

1. `app-debug.apk` 를 폰으로 보내요(카카오톡 나에게 보내기, 구글 드라이브, USB 등).
2. 폰에서 파일을 열면 "출처를 알 수 없는 앱 설치" 허용을 물어요. 허용하고 설치해요.
3. 홈 화면에 보라색 새싹 화분 아이콘 **말씨앗** 이 생겨요.

## 알아 두세요

- 이 APK는 개인용 **디버그** 버전이라 Play 스토어에는 올릴 수 없어요. 우리 식구 폰에 설치하는 용도예요.
- 앱 안의 기록(별, 도장, 이름)은 **웹 버전과 따로** 저장돼요. 웹에서 쓰던 기록을 옮기려면 웹 앱 → 설정 → 어른 전용의 "백업·옮기기" 글을 복사해서 폰 앱의 같은 곳에 붙여 넣어요.
- 글꼴(Jua)은 인터넷이 될 때 내려받아요. 인터넷이 안 되면 폰 기본 글꼴로 보여요. 기능은 그대로예요.
- 앱을 새로 고치면 `www/index.html` 을 새 파일로 바꾸고 GitHub에 다시 올리면 APK가 새로 만들어져요.

## PC에서 배포하기 (deploy.ps1)

GitHub Actions 없이 PC에서 바로 올린다. 처음 한 번만 `npx.cmd wrangler login`.

```powershell
git clone https://github.com/cassiopier-dot/malssiat.git   # 처음 한 번
cd malssiat
.\deploy.ps1          # 화면만 고쳤을 때: 웹(Cloudflare)만 올림
.\deploy.ps1 -Apk     # 폰 설치용 APK까지 만들어 올림
```

- 첫 실행 때 배포 주소(`…workers.dev`)를 알아내 `.deploy-url`에 저장한다. 주소는 앱 안에 들어가 새 버전 확인에 쓴다.
- 웹으로 열면 새 버전이 있을 때 위에 "업데이트" 띠가 뜬다. 폰 앱(APK)은 `-Apk`로 올린 새 앱이 있을 때만 "앱 받기" 띠가 뜬다.
- 필요한 것: Node, JDK 21, 안드로이드 SDK(APK 만들 때만). `.github` 워크플로는 예비용으로 남겨 둔다.
