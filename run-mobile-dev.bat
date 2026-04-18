@echo off
cd /d "%~dp0mobile"
flutter run --dart-define-from-file=config/env/app_config.dev.json %*
