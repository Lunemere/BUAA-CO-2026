@echo off
cd /d "%~dp0"
powershell -NoProfile -Command "Compress-Archive -Path *.v,*.vh -Force -DestinationPath verilog.zip"
if exist verilog.zip (echo [OK] verilog.zip created) else (echo [FAIL] verilog.zip NOT created)
pause
