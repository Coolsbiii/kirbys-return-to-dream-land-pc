@echo off
rem Kirby's Return to Dream Land Deluxe on PC - the one-window setup and launcher.
rem Double-click: it downloads the game files, unpacks them, builds the game code, then Play.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0KirbySetup.ps1" %*
