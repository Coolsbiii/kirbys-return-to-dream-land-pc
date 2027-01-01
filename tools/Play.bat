@echo off
rem Kirby's Return to Dream Land Deluxe on PC - the one icon to click.
rem Opens the setup window: Play is ready when the game is set up, "Set it up" when it is not.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0KirbySetup.ps1" %*
