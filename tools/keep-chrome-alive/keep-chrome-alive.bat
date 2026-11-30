@echo off
REM ============================================================
REM  keep-chrome-alive.bat  (v3 - 闭环版)
REM  目标：只要电脑开着，Chrome 就一直运行、扩展一直在线、
REM  浏览器永远只留 1 个窗口 1 个页面。
REM  配合 Windows 任务计划每 5 分钟运行一次。
REM
REM  闭环流程（每 5 分钟一圈）：
REM    L4 每天 03:30-03:35 兜底重启：定时重启 Chrome，
REM       预防性刷新扩展（Chrome 设了“从上次停下的地方继续”，
REM       标签页会恢复，扩展重新加载）。
REM    L1 Chrome 没运行：启动一次，只开 1 个窗口。
REM    L2 窗口多于 1 个：只留最早开的 1 个，关掉多余的。
REM    L0 一切正常：什么都不做，跳过。
REM    L3 扩展本身掉线（Chrome 开着但扩展连不上）：
REM       脚本从电脑端看不到扩展状态，修不了；
REM       靠 Muse 端每 10 分钟检查发现 + 通知，
REM       再靠 L4 每天凌晨重启来预防。
REM
REM  v3 改动（2026-11-30）：
REM  v2 只管“Chrome 在不在运行”，不管窗口数；
REM  v3 加了窗口收敛（L2）和每天凌晨兜底重启（L4），
REM  启动时统一用 --new-window about:blank 只开一个空白页，
REM  不再恢复多个窗口。
REM  每次运行写一行日志到 C:\Tools\keep-chrome-alive.log。
REM ============================================================

set "LOG=C:\Tools\keep-chrome-alive.log"

REM --- L4：每天 03:30-03:35 兜底重启（预防性刷新扩展） ---
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$h=(Get-Date).Hour; $m=(Get-Date).Minute; if ($h -eq 3 -and $m -ge 30 -and $m -lt 35) { exit 0 } else { exit 1 }" >NUL 2>&1
if %ERRORLEVEL% equ 0 (
    echo %DATE% %TIME% L4 daily-restart: restarting Chrome for preventive refresh >> "%LOG%"
    taskkill /F /IM chrome.exe >NUL 2>&1
    timeout /t 3 /nobreak >NUL
    if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" (
        start "" "C:\Program Files\Google\Chrome\Application\chrome.exe" --new-window about:blank
    ) else if exist "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" (
        start "" "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" --new-window about:blank
    ) else (
        start chrome --new-window about:blank
    )
    echo %DATE% %TIME% L4 daily-restart: Chrome relaunched (single window) >> "%LOG%"
    exit /b 0
)

REM --- 方法1：PowerShell 检测 chrome.exe 进程 ---
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "if (Get-Process -Name chrome -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }" >NUL 2>&1
if %ERRORLEVEL% equ 0 goto :chrome_running

REM --- 方法2：tasklist 检测（备用） ---
tasklist /FI "IMAGENAME eq chrome.exe" 2>NUL | findstr /I /C:"chrome.exe" >NUL
if not errorlevel 1 goto :chrome_running

REM --- L1：两种方法都说 Chrome 没运行，启动一次（只开 1 个窗口） ---
echo %DATE% %TIME% L1 launch: Chrome not running, launching single window >> "%LOG%"
if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files\Google\Chrome\Application\chrome.exe" --new-window about:blank
    exit /b 0
)
if exist "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" --new-window about:blank
    exit /b 0
)
start chrome --new-window about:blank
exit /b 0

:chrome_running
REM --- L2：窗口收敛 —— 超过 1 个窗口时，只留最早开的 1 个，关掉多余的 ---
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$w = Get-Process chrome -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 }; if ($w.Count -gt 1) { $w | Sort-Object StartTime | Select-Object -Skip 1 | ForEach-Object { $_.CloseMainWindow() | Out-Null }; exit 2 } else { exit 0 }" >NUL 2>&1
if %ERRORLEVEL% equ 2 (
    echo %DATE% %TIME% L2 window-converge: closed extra windows, kept 1 >> "%LOG%"
    exit /b 0
)

REM --- L0：一切正常，跳过 ---
echo %DATE% %TIME% L0 skip: Chrome running, 1 window >> "%LOG%"
exit /b 0
