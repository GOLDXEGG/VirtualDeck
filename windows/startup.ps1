# VirtualDeck を Windows 起動時に自動起動するよう登録／解除する
#   登録: .\startup.ps1
#   解除: .\startup.ps1 -Remove
# （アプリの右クリックメニュー「Windows 起動時に自動で起動」でも切り替えられます）
param([switch]$Remove)

$exe = Join-Path $PSScriptRoot 'VirtualDeck.exe'
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'

if ($Remove) {
    Remove-ItemProperty -Path $key -Name 'VirtualDeck' -ErrorAction SilentlyContinue
    Write-Host 'VirtualDeck の自動起動を解除しました'
    return
}

if (-not (Test-Path $exe)) { Write-Host 'VirtualDeck.exe がありません。先に build.ps1 を実行してください'; return }
Set-ItemProperty -Path $key -Name 'VirtualDeck' -Value ('"' + $exe + '"')
Write-Host ('自動起動に登録しました: ' + $exe)
if (-not (Get-Process VirtualDeck -ErrorAction SilentlyContinue)) { Start-Process $exe }
