@echo off
rem Builds "Clawd Wallpaper.exe" with the compiler that comes with Windows 10 and 11. Double-click it; nothing to install.
setlocal
cd /d "%~dp0"
set CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe
if not exist "%CSC%" set CSC=%WINDIR%\Microsoft.NET\FrameworkArm64\v4.0.30319\csc.exe
if not exist "%CSC%" set CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe
"%CSC%" /nologo /optimize+ /target:winexe /platform:anycpu /win32manifest:app.manifest /out:"Clawd Wallpaper.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll Program.cs Scene.cs M.cs
if errorlevel 1 (
  echo The build failed.
  if "%CI%"=="" pause
  exit /b 1
)
echo Built "%~dp0Clawd Wallpaper.exe"
