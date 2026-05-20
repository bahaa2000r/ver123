@echo off
chcp 65001 >nul
echo تجهيز مشروع سوبر ماركت ريتا Flutter Android Final...

flutter create --platforms=android .
if errorlevel 1 goto error

echo إضافة صلاحيات الإنترنت وإعدادات الشبكة إلى Android...
python tool\apply_android_internet_fix.py
if errorlevel 1 (
    py tool\apply_android_internet_fix.py
    if errorlevel 1 goto error
)

flutter pub get
if errorlevel 1 goto error

echo.
echo تم التجهيز بنجاح.
echo لتشغيل التطبيق:
echo flutter run
pause
exit /b 0

:error
echo.
echo حدث خطأ أثناء التجهيز. تأكد أن Flutter و Python مثبتان ويعملان.
pause
exit /b 1
