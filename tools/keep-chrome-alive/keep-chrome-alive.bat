@echo off
REM ============================================================
REM  keep-chrome-alive.bat  (v2)
REM  保持 Chrome 一直运行：如果 Chrome 没在运行，就启动它。
REM  配合 Windows 任务计划每 5 分钟运行一次，
REM  Chrome 一回来，Muse for Chrome 扩展就自动重连。
REM
REM  v2 改动（2026-11-30）：
REM  旧版只用 tasklist 检测 Chrome，但在计划任务里跑时，
REM  tasklist 有时认不出已经开着的 Chrome，
REM  结果每 5 分钟就又启动一次 Chrome，新开一个窗口/页面。
REM  v2 用两种方法一起检测（PowerShell + tasklist），
REM  只要有一种认出 Chrome 在运行，就什么都不做、不开新窗口。
REM  只有两种方法都说没运行，才启动一次。
REM  每次运行写一行日志到 C:\Tools\keep-chrome-alive.log，
REM  方便确认它是“跳过”还是“启动”。
REM
REM  注意：这个脚本只负责“Chrome 一直开着”。
REM  如果 Chrome 开着但扩展本身掉线（像今天这样），
REM  脚本修不了扩展连接，还得手动开关一下扩展或重启 Chrome。
REM ============================================================

set "LOG=C:\Tools\keep-chrome-alive.log"

REM --- 方法1：PowerShell 检测 chrome.exe 进程 ---
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "if (Get-Process -Name chrome -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }" >NUL 2>&1
if %ERRORLEVEL% equ 0 (
    echo %DATE% %TIME% skip: Chrome running (powershell) >> "%LOG%"
    exit /b 0
)

REM --- 方法2：tasklist 检测（备用） ---
tasklist /FI "IMAGENAME eq chrome.exe" 2>NUL | findstr /I /C:"chrome.exe" >NUL
if not errorlevel 1 (
    echo %DATE% %TIME% skip: Chrome running (tasklist) >> "%LOG%"
    exit /b 0
)

REM 两种方法都说 Chrome 没运行，才启动一次
echo %DATE% %TIME% launch: Chrome not running >> "%LOG%"
if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files\Google\Chrome\Application\chrome.exe"
    exit /b 0
)
if exist "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"
    exit /b 0
)

REM 上面两个路径都没有，走系统注册的 chrome 命令
start chrome
exit /b 0
