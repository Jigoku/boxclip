@echo off
rem SPDX-License-Identifier: GPL-3.0-or-later
rem Copyright (C) 2017 - 2026 Ricky Thomson and the Boxclip development team
rem
rem Run Boxclip from the source tree, from any directory: the Windows run.sh.
rem Options go to the game; run.bat -h lists them. LOVE is found on PATH,
rem then in Program Files; lovec.exe is used where there is one, so log
rem options (-v, --log) print to this console.

setlocal

rem check the options; the game gets them all as given (%*)
:args
if "%~1"=="" goto run
set "a=%~1"
if "%a%"=="-h" goto usage
if "%a%"=="--help" goto usage
if "%a%"=="/?" goto usage
for %%o in (-c --c -f --f -m --m -q -v -vv -vvv) do if "%a%"=="%%o" goto next
rem cmd splits --log=LEVEL in two: skip the level too
if "%a%"=="--log" (shift & goto next)
echo run.bat: unknown option '%a%' (the game ignores it; see run.bat -h) 1>&2
:next
shift
goto args

:run
set "src=%~dp0src"
if not exist "%src%\game\HC\init.lua" goto nosubmodules
if not exist "%src%\game\STALKER-X\Camera.lua" goto nosubmodules

set "love="
for %%e in (lovec.exe love.exe) do if not defined love set "love=%%~$PATH:e"
if not defined love if exist "%ProgramFiles%\LOVE\lovec.exe" set "love=%ProgramFiles%\LOVE\lovec.exe"
if not defined love if exist "%ProgramFiles%\LOVE\love.exe" set "love=%ProgramFiles%\LOVE\love.exe"
if not defined love if exist "%ProgramFiles(x86)%\LOVE\lovec.exe" set "love=%ProgramFiles(x86)%\LOVE\lovec.exe"
if not defined love if exist "%ProgramFiles(x86)%\LOVE\love.exe" set "love=%ProgramFiles(x86)%\LOVE\love.exe"
if not defined love goto nolove

"%love%" "%src%" %*
exit /b %errorlevel%

:usage
echo Run Boxclip from the source tree, from any directory. Options go to the
echo game (parsed in src/main.lua):
echo   -c            open the console
echo   -f            fullscreen
echo   -m            mute audio
echo   -q            quiet: log only errors to stdout
echo   -v, -vv, -vvv more log: info, debug, trace
echo   --log=LEVEL   stdout log level: error, warn, info, debug or trace
echo   -h, --help    show this and exit
echo eg; run.bat -c -vv
exit /b 0

:nosubmodules
echo run.bat: the HC and STALKER-X submodules are missing; run: 1>&2
echo   git submodule update --init 1>&2
goto fail

:nolove
echo run.bat: LOVE not found on PATH or in Program Files; install LOVE 11 (https://love2d.org) 1>&2
goto fail

rem keep the window open to read the error when started by double-click
:fail
echo %cmdcmdline% | find /i "/c" >nul && pause
exit /b 1
