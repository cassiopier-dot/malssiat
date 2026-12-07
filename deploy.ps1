# 말씨앗 배포 스크립트 (PC에서 실행)
#   .\deploy.ps1          웹(Cloudflare)만 올린다.  화면만 고쳤을 때
#   .\deploy.ps1 -Apk     웹 + 폰 설치용 APK까지 만들어 올린다.
#   .\deploy.ps1 -NoPull  git pull 없이 지금 폴더 그대로 올린다.
# 처음 한 번은 wrangler 로그인이 필요하다:  npx wrangler login
param([switch]$Apk, [switch]$NoPull, [string]$Url = '')
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Step($m) { Write-Host "`n== $m" -ForegroundColor Cyan }
function Run($exe, [string[]]$a) { & $exe @a; if ($LASTEXITCODE -ne 0) { throw "$exe 실패 (코드 $LASTEXITCODE)" } }

# 1) 최신 코드 받기
if (-not $NoPull) { Step '최신 코드 받기'; Run 'git' @('pull', '--ff-only') }

# 2) 버전 번호 읽기 (index.html 안의 APP_VER 'vNN')
$srcPath = Join-Path $PSScriptRoot 'www\index.html'
$src = [IO.File]::ReadAllText($srcPath, [Text.Encoding]::UTF8)
if ($src -match "APP_VER='[^']*?v(\d+)") { $ver = [int]$Matches[1] } else { throw 'index.html에서 APP_VER 버전을 못 찾았어요.' }
Write-Host "이번 버전: v$ver"

# 3) 배포 주소 (처음엔 없음 → 첫 배포 때 알아내서 .deploy-url에 저장)
$urlFile = Join-Path $PSScriptRoot '.deploy-url'
if ($Url) { [IO.File]::WriteAllText($urlFile, $Url.TrimEnd('/'), $utf8) }
$script:base = ''
if (Test-Path $urlFile) { $script:base = ([IO.File]::ReadAllText($urlFile)).Trim() }

New-Item -ItemType Directory -Force (Join-Path $PSScriptRoot 'site') | Out-Null
$verFile = Join-Path $PSScriptRoot 'site\version.json'

function Get-ApkVer {
  if (Test-Path $verFile) { try { return [int]((Get-Content $verFile -Raw | ConvertFrom-Json).apk) } catch {} }
  return 0
}

# 4) 웹 파일 만들고 Cloudflare에 올리기. 올린 주소를 돌려준다.
function Publish-Web([int]$apkVer) {
  $html = $src.Replace('__UPD_URL__', $script:base)
  [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'site\index.html'), $html, $utf8)
  Copy-Item (Join-Path $PSScriptRoot 'www\icon.png') (Join-Path $PSScriptRoot 'site\icon.png') -Force
  $t = (Get-Date).ToString('s')
  [IO.File]::WriteAllText($verFile, "{`"v`":$ver,`"apk`":$apkVer,`"t`":`"$t`"}", $utf8)
  $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  $out = (& npx.cmd wrangler deploy 2>&1 | ForEach-Object { "$_" }) -join "`n"
  $code = $LASTEXITCODE; $ErrorActionPreference = $old
  Write-Host $out
  if ($code -ne 0) { throw 'wrangler deploy 실패. 위 메시지를 확인하세요. (로그인이 안 됐으면: npx.cmd wrangler login)' }
  if ($out -match 'https://[A-Za-z0-9\-\.]+\.workers\.dev') { return $Matches[0] }
  return ''
}

# 5) APK 만들기 (-Apk 일 때만)
function Build-Apk {
  Step 'APK 만들기'
  if (-not (Test-Path (Join-Path $PSScriptRoot 'node_modules'))) { Run 'npm.cmd' @('ci') }
  # 자바 21
  if (-not $env:JAVA_HOME -or -not (Test-Path (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
    $jdk = Get-ChildItem (Join-Path $env:USERPROFILE '.jdks') -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '21' } | Select-Object -First 1
    if (-not $jdk) { throw 'JDK 21을 못 찾았어요. JAVA_HOME을 JDK 21 폴더로 지정해 주세요.' }
    $env:JAVA_HOME = $jdk.FullName
  }
  $env:Path = "$env:JAVA_HOME\bin;$env:Path"
  # 안드로이드 SDK
  $lp = Join-Path $PSScriptRoot 'android\local.properties'
  if (-not (Test-Path $lp)) {
    $sdk = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\Android\Sdk", "$env:USERPROFILE\Android\Sdk") | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    if (-not $sdk) { throw '안드로이드 SDK 폴더를 못 찾았어요. ANDROID_HOME을 지정해 주세요.' }
    [IO.File]::WriteAllText($lp, 'sdk.dir=' + ($sdk -replace '\\', '/') + "`n", $utf8)
  }
  # 앱 안에 배포 주소를 넣은 index.html로 빌드하고, 끝나면 원래 파일로 되돌린다.
  $orig = [IO.File]::ReadAllBytes($srcPath)
  try {
    [IO.File]::WriteAllText($srcPath, $src.Replace('__UPD_URL__', $script:base), $utf8)
    Run 'npx.cmd' @('cap', 'sync', 'android')
    Push-Location (Join-Path $PSScriptRoot 'android')
    try { Run '.\gradlew.bat' @('assembleDebug') } finally { Pop-Location }
  } finally { [IO.File]::WriteAllBytes($srcPath, $orig) }
  $apk = Join-Path $PSScriptRoot 'android\app\build\outputs\apk\debug\app-debug.apk'
  if (-not (Test-Path $apk)) { throw 'APK 파일이 안 만들어졌어요.' }
  Copy-Item $apk (Join-Path $PSScriptRoot 'site\malssiat.apk') -Force
}

Step '웹 올리기'
$apkVer = Get-ApkVer
if (-not $script:base) {
  # 첫 배포: 주소를 알아낸 뒤, 주소가 들어간 화면으로 한 번 더 올린다.
  $found = Publish-Web $apkVer
  if (-not $found) { throw '배포 주소를 못 알아냈어요. 다음 명령으로 직접 알려 주세요:  .\deploy.ps1 -Url https://주소' }
  [IO.File]::WriteAllText($urlFile, $found, $utf8)
  $script:base = $found
  Write-Host "배포 주소 저장: $found"
}
if ($Apk) { Build-Apk; $apkVer = $ver }
$final = Publish-Web $apkVer
Write-Host "`n완료!  웹: $($script:base)" -ForegroundColor Green
if ($Apk) { Write-Host "폰에서 받기: $($script:base)/malssiat.apk" -ForegroundColor Green }
