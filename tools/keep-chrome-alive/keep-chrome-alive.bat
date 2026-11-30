@echo off
REM ============================================================
REM  keep-chrome-alive.bat  (v4 - FlClash 自动重连版)
REM  目标：只要电脑开着，Chrome 就一直运行、扩展一直在线、
REM  浏览器永远只留 1 个窗口 1 个页面。
REM  配合 Windows 任务计划每 5 分钟运行一次。
REM
REM  闭环流程（每 5 分钟一圈）：
REM    L5 每 2 小时一次 FlClash 辅助重连（核心）：
REM       扩展掉线后，国内 IP 连不上 Muse，必须走梯子
REM       握手一次才能连上；连上之后关掉梯子也能维持。
REM       所以每 2 小时自动做一次你手动做的事：
REM       开系统代理（走 FlClash）→ 重启 Chrome（扩展重连）
REM       → 等 60 秒 → 关系统代理（恢复国内 IP）。
REM       上次重连时间记在 C:\Tools\keep-chrome-alive-state.txt，
REM       不到 2 小时不重复做。
REM    L4 每天 03:30-03:35 兜底重启：定时重启 Chrome，
REM       预防性刷新扩展（Chrome 设了“从上次停下的地方继续”，
REM       标签页会恢复，扩展重新加载）。
REM    L1 Chrome 没运行：启动一次，只开 1 个窗口。
REM    L2 窗口多于 1 个：只留最早开的 1 个，关掉多余的。
REM    L0 一切正常：什么都不做，跳过。
REM    L3 扩展本身掉线（Chrome 开着但扩展连不上）：
REM       由 L5 的定时重连循环处理；如果 FlClash 没装或
REM       代理端口不对，L5 会跳过并记日志，仍靠手动处理。
REM
REM  v4 改动（2026-11-30）：
REM  在 v3 基础上加 L5：每 2 小时一次 FlClash 辅助重连。
REM  代理端口默认 7890（FlClash/Clash 标准端口）；
REM  如果你的 FlClash 混合端口不是 7890，改下面 VPN_PORT 的值。
REM  开代理前会先测 127.0.0.1:VPN_PORT 通不通，
REM  不通就不开代理（避免断网），只记一行日志。
REM  每次运行写一行日志到 C:\Tools\keep-chrome-alive.log。
REM ============================================================

set "LOG=C:\Tools\keep-chrome-alive.log"
set "STATE=C:\Tools\keep-chrome-alive-state.txt"
set "VPN_PORT=7890"
set "RECONNECT_HOURS=2"

REM --- L5：到时间了吗？（上次重连超过 2 小时，或从来没连过） ---
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$sf='C:\Tools\keep-chrome-alive-state.txt'; $h=2; $now=Get-Date; $last=$null; if (Test-Path $sf) { try { $last=[DateTime]::Parse((Get-Content $sf -TotalCount 1).Trim()) } catch {} }; if ($null -eq $last -or ($now - $last).TotalHours -ge $h) { exit 0 } else { exit 1 }" >NUL 2>&1
if %ERRORLEVEL% neq 0 goto :skip_l5

echo %DATE% %TIME% L5 vpn-reconnect: cycle start (FlClash, port %VPN_PORT%) >> "%LOG%"

REM --- L5-1：FlClash 没在运行就启动它 ---
tasklist /FI "IMAGENAME eq flclash.exe" 2>NUL | findstr /I /C:"flclash.exe" >NUL
if not errorlevel 1 goto :flclash_running
if exist "%LOCALAPPDATA%\flclash\flclash.exe" (
    start "" "%LOCALAPPDATA%\flclash\flclash.exe"
    goto :flclash_started
)
if exist "%APPDATA%\flclash\flclash.exe" (
    start "" "%APPDATA%\flclash\flclash.exe"
    goto :flclash_started
)
if exist "C:\Program Files\FlClash\flclash.exe" (
    start "" "C:\Program Files\FlClash\flclash.exe"
    goto :flclash_started
)
if exist "%USERPROFILE%\Desktop\flclash.exe" (
    start "" "%USERPROFILE%\Desktop\flclash.exe"
    goto :flclash_started
)
echo %DATE% %TIME% L5 vpn-reconnect: flclash.exe not found, skipping VPN cycle >> "%LOG%"
goto :skip_l5
:flclash_started
echo %DATE% %TIME% L5 vpn-reconnect: flclash started >> "%LOG%"
:flclash_running

REM --- L5-2：等代理端口通（最多 20 秒），不通就跳过，不开代理 ---
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$ok=$false; for($i=0;$i -lt 20;$i++){ try { $c=New-Object System.Net.Sockets.TcpClient; $c.Connect('127.0.0.1',7890); if($c.Connected){$c.Close();$ok=$true;break} } catch {} Start-Sleep -Seconds 1 }; if($ok){exit 0}else{exit 1}" >NUL 2>&1
if %ERRORLEVEL% neq 0 (
    echo %DATE% %TIME% L5 vpn-reconnect: proxy port %VPN_PORT% not listening, skipping VPN cycle >> "%LOG%"
    goto :skip_l5
)

REM --- L5-3：开系统代理（走 FlClash） ---
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -Name ProxyEnable -Value 1; Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -Name ProxyServer -Value '127.0.0.1:7890'" >NUL 2>&1
echo %DATE% %TIME% L5 vpn-reconnect: system proxy ON (127.0.0.1:%VPN_PORT%) >> "%LOG%"

REM --- L5-4：重启 Chrome（扩展重新加载，走梯子连上） ---
taskkill /F /IM chrome.exe >NUL 2>&1
timeout /t 3 /nobreak >NUL
if exist "C:\Program Files\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files\Google\Chrome\Application\chrome.exe" --new-window about:blank
) else if exist "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" (
    start "" "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe" --new-window about:blank
) else (
    start chrome --new-window about:blank
)
echo %DATE% %TIME% L5 vpn-reconnect: Chrome restarted, waiting 60s for extension to connect via VPN >> "%LOG%"
timeout /t 60 /nobreak >NUL

REM --- L5-5：关系统代理（恢复国内 IP，扩展维持连接） ---
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -Name ProxyEnable -Value 0" >NUL 2>&1
echo %DATE% %TIME% L5 vpn-reconnect: system proxy OFF, extension stays connected on direct IP >> "%LOG%"

REM --- L5-6：记下这次重连时间 ---
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "(Get-Date).ToString('yyyy-MM-dd HH:mm:ss') | Out-File -FilePath 'C:\Tools\keep-chrome-alive-state.txt' -Encoding ascii" >NUL 2>&1
echo %DATE% %TIME% L5 vpn-reconnect: cycle done >> "%LOG%"
exit /b 0

:skip_l5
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
