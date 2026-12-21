# VirtualDeck（Windows 版）のアンインストーラ
#   .\uninstall.ps1        … 確認しながら消す（ボタンの設定を消すかも聞く）
#   .\uninstall.ps1 -Yes   … 確認なしで自動起動と exe を消す（ボタンの設定 deck.json などは残す）
#   .\uninstall.ps1 -All   … ボタンの設定・画像も含めて全部消す（確認なし）
# このフォルダ（windows）の中身のうち、ビルドしてできたものと実行時に作られたものだけを消します。
# ソースコードやリポジトリそのものは残るので、不要ならフォルダごと削除してください。
param([switch]$Yes, [switch]$All)
if ($All) { $Yes = $true }

function Ask($q) {
    if ($Yes) { return $true }
    $a = Read-Host "$q [y/N]"
    return ($a -eq 'y' -or $a -eq 'Y')
}

Set-Location $PSScriptRoot
Write-Host 'VirtualDeck をアンインストールします。'
if (-not (Ask '続けますか？')) { Write-Host 'やめました。'; return }

# 1. Windows 起動時の自動起動を外す
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
if (Get-ItemProperty -Path $key -Name 'VirtualDeck' -ErrorAction SilentlyContinue) {
    Remove-ItemProperty -Path $key -Name 'VirtualDeck'
    Write-Host '解除: Windows 起動時の自動起動'
}

# 2. 終了させる
$p = Get-Process VirtualDeck -ErrorAction SilentlyContinue
if ($p) {
    $p | ForEach-Object { $_.CloseMainWindow() | Out-Null }
    Start-Sleep -Seconds 1
    Get-Process VirtualDeck -ErrorAction SilentlyContinue | Stop-Process -Force
}

# 3. ビルドしてできたもの
foreach ($f in @('VirtualDeck.exe', 'VirtualDeck.pdb')) {
    if (Test-Path $f) { Remove-Item $f -Force; Write-Host "削除: $f" }
}

# 4. ボタンの設定（deck.json・deck.pos・バックアップ・error.log・icons の中の画像）
$data = @(Get-ChildItem -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -in @('deck.json', 'deck.pos', 'deck.txt', 'error.log') -or $_.Extension -in @('.bak', '.tmp') })
$icons = @(Get-ChildItem -Path 'icons' -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne '.gitkeep' })
if ($data.Count + $icons.Count -gt 0) {
    if ($All -or (-not $Yes -and (Ask "ボタンの設定と画像（$($data.Count + $icons.Count) 個）も削除しますか？"))) {
        $data | Remove-Item -Force
        $icons | Remove-Item -Recurse -Force
        Write-Host '削除: ボタンの設定と画像'
    } else {
        Write-Host "残しました: $PSScriptRoot の deck.json など"
    }
}

Write-Host 'アンインストールしました。'
