@echo off
rem Builds AshenVow3D.exe (the live-project launcher) into the project root.
"%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /optimize ^
  /r:System.Windows.Forms.dll /out:"%~dp0..\..\AshenVow3D.exe" "%~dp0launcher.cs"
