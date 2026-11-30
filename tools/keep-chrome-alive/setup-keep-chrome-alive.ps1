# ============================================================
#  setup-keep-chrome-alive.ps1
#  一键设置：让 Windows 每 5 分钟检查一次 Chrome，
#  没运行就自动启动，保证 Muse for Chrome 扩展一直在线。
#
#  用法：右键此文件 → “使用 PowerShell 运行”，
#  或者在管理员 PowerShell 里运行：.\setup-keep-chrome-alive.ps1
#  需要管理员权限（创建计划任务要管理员）。
# ============================================================

# 要求管理员权限
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "请右键此文件，选择“使用 PowerShell 运行”，并在弹出的窗口点“是”（需要管理员权限）。" -ForegroundColor Yellow
    pause
    exit 1
}

$batPath  = "C:\Tools\keep-chrome-alive.bat"
$taskName = "KeepChromeAlive"

# 1. 确保 C:\Tools 目录存在
if (-not (Test-Path "C:\Tools")) {
    New-Item -ItemType Directory -Path "C:\Tools" -Force | Out-Null
}

# 2. 写入 .bat 文件（和本脚本同目录的 keep-chrome-alive.bat 会被复制过去；
#    如果同目录没有该文件，就用内嵌的版本生成一个）
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$sourceBat = Join-Path $scriptDir "keep-chrome-alive.bat"
if (Test-Path $sourceBat) {
    Copy-Item -Path $sourceBat -Destination $batPath -Force
} else {
    $batContent = @'
@echo off
tasklist /FI "IMAGENAME eq chrome.exe" 2>NUL | find /I "chrome.exe" >NUL
if %ERRORLEVEL%==0 exit /b 0
if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files\Google\Chrome\Application\chrome.exe"
    exit /b 0
)
if exist "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"
    exit /b 0
)
start chrome
exit /b 0
'@
    Set-Content -Path $batPath -Value $batContent -Encoding ASCII
}
Write-Host "已写入 $batPath"

# 3. 创建计划任务：每 5 分钟运行一次
$action   = New-ScheduledTaskAction -Execute $batPath
$trigger  = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5) -RepetitionDuration (New-TimeSpan -Days 3650)
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -DontStopOnIdleEnd
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Highest

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force | Out-Null

Write-Host ""
Write-Host "搞定！已创建计划任务 [$taskName]，每 5 分钟检查一次 Chrome，没运行就自动启动。" -ForegroundColor Green
Write-Host "Chrome 一回来，Muse 扩展就自动重连。"
Write-Host "想停掉它：打开“任务计划程序”，找到 KeepChromeAlive，右键 → 禁用或删除。"
pause
