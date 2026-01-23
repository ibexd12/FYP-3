@echo off
echo ========================================
echo P2P Log Capture Tool
echo ========================================
echo.
echo This will capture Flutter logs and filter for P2P messages
echo Press Ctrl+C to stop
echo.
echo Logs will be saved to: p2p_logs.txt
echo.

cd frontend
flutter run 2>&1 | findstr /i "════ Content Video Player SignalR peer P2P Hub" > ../p2p_logs.txt

pause
