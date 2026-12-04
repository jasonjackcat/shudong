# SPDX-License-Identifier: AGPL-3.0-or-later
# 產生 Wumii 正式版 Android 簽章金鑰（只需要做一次）。
#
# 用法（在 PowerShell 執行，密碼由你自己輸入，不會顯示在畫面上）：
#   powershell -ExecutionPolicy Bypass -File scripts\shudong\make_release_key.ps1
#
# 產生：
#   H:\Message\secrets\zupi-release.jks   簽章金鑰（不在 git 裡，務必備份）
#   android\key.properties               打包時讀取的設定（含密碼，已被 .gitignore 排除）
param(
    [string]$KeyStore = 'H:\Message\secrets\zupi-release.jks',
    [string]$Alias = 'zupi'
)
$ErrorActionPreference = 'Stop'
$repo = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$props = Join-Path $repo 'android\key.properties'
$keytool = Join-Path $env:JAVA_HOME 'bin\keytool.exe'
if (-not $env:JAVA_HOME -or -not (Test-Path $keytool)) {
    $keytool = 'C:\Program Files\Java\jdk-21\bin\keytool.exe'
}

if (Test-Path $KeyStore) {
    Write-Host "已經有金鑰了：$KeyStore" -ForegroundColor Yellow
    Write-Host '為了避免覆蓋掉正式金鑰，這個腳本不會再產生新的。'
    exit 1
}
New-Item -ItemType Directory -Force (Split-Path $KeyStore) | Out-Null

function Read-Plain([string]$prompt) {
    $s = Read-Host -AsSecureString $prompt
    $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}

while ($true) {
    $p1 = Read-Plain '請設定金鑰密碼（至少 8 個字元，不會顯示）'
    $p2 = Read-Plain '請再輸入一次'
    if ($p1.Length -lt 8) { Write-Host '密碼太短，請至少 8 個字元。' -ForegroundColor Yellow; continue }
    if ($p1 -ne $p2) { Write-Host '兩次輸入不一樣，請重新輸入。' -ForegroundColor Yellow; continue }
    if ($p1 -match '[\\\r\n]') { Write-Host '密碼請不要包含反斜線 \ 。' -ForegroundColor Yellow; continue }
    break
}

$env:WUMII_KS_PASS = $p1
try {
    & $keytool -genkeypair -keystore $KeyStore -storetype PKCS12 `
        -alias $Alias -keyalg RSA -keysize 4096 -validity 36500 `
        -dname 'CN=Wumii' -storepass:env WUMII_KS_PASS -keypass:env WUMII_KS_PASS | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "keytool 失敗（代碼 $LASTEXITCODE）" }
} finally {
    Remove-Item Env:WUMII_KS_PASS -ErrorAction SilentlyContinue
}

$storeFile = $KeyStore -replace '\\', '/'
@(
    "storePassword=$p1"
    "keyPassword=$p1"
    "keyAlias=$Alias"
    "storeFile=$storeFile"
) | Set-Content -Encoding ascii $props
$p1 = $null; $p2 = $null

Write-Host ''
Write-Host '完成！' -ForegroundColor Green
Write-Host "  金鑰：$KeyStore"
Write-Host "  設定：$props"
Write-Host '請把金鑰檔和密碼備份到別的地方（例如隨身碟＋密碼管理器）。'
Write-Host '弄丟的話，朋友手機上的 Wumii 就無法再更新。'
