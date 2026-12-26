@echo off
rem Starts PASAL in your browser. Close this window to stop.
cd /d "%~dp0build\web"
start "" http://127.0.0.1:8070/
python -m http.server 8070 --bind 127.0.0.1
