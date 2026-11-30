@echo off
REM ============================================================
REM  keep-chrome-alive.bat
REM  保持 Chrome 一直运行：如果 Chrome 没在运行，就启动它。
REM  配合 Windows 任务计划每 5 分钟运行一次，
REM  Chrome 一回来，Muse for Chrome 扩展就自动重连。
REM  不会关闭任何东西，只在 Chrome 完全没运行时才启动。
REM ============================================================

tasklist /FI "IMAGENAME eq chrome.exe" 2>NUL | find /I "chrome.exe" >NUL
if %ERRORLEVEL%==0 (
    REM Chrome 正在运行，什么都不做
    exit /b 0
)

REM Chrome 没运行，尝试启动（先试 64 位路径，再试 32 位路径）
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
