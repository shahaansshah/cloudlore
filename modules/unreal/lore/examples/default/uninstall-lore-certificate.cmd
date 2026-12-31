@echo off
rem Removes the Lore certificate authority from the current Windows user.
certutil -user -delstore Root "Lore Internal CA"
if errorlevel 1 (echo Certificate was NOT removed.) else (echo Done. Restart Lore Desktop.)
pause
