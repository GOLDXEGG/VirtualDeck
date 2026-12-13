# VirtualDeck.exe をビルド（Windows 付属の .NET Framework コンパイラを使用）
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
Set-Location $PSScriptRoot
& $csc /nologo /target:winexe /codepage:65001 /optimize+ /win32icon:..\assets\app.ico `
    /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Web.Extensions.dll `
    /out:VirtualDeck.exe VirtualDeck.cs Config.cs SettingsForm.cs
if ($LASTEXITCODE -eq 0) { Write-Host "OK: VirtualDeck.exe" }
