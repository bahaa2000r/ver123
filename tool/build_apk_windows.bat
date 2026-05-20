@echo off
chcp 65001 >nul
echo ============================================
echo  سوبر ماركت ريتا - تجهيز وبناء APK Android
echo ============================================

echo.
echo 1) تجهيز مجلد Android إذا كان غير موجود...
flutter create --platforms=android .
if errorlevel 1 goto error

echo.
echo 2) إضافة صلاحيات الإنترنت وإعدادات الشبكة...
python tool\apply_android_internet_fix.py
if errorlevel 1 (
    py tool\apply_android_internet_fix.py
    if errorlevel 1 goto error
)

echo.
echo 3) تنظيف وتحميل المكتبات...
flutter clean
if errorlevel 1 goto error
flutter pub get
if errorlevel 1 goto error

echo.
echo 4) تثبيت إصلاح compileSdk 36 داخل إضافات Flutter...
python tool\apply_android_internet_fix.py
if errorlevel 1 (
    py tool\apply_android_internet_fix.py
    if errorlevel 1 goto error
)

echo.
echo 5) بناء APK Release...
flutter build apk --release
if errorlevel 1 goto error

echo.
echo تم بناء APK بنجاح:
echo build\app\outputs\flutter-apk\app-release.apk
pause
exit /b 0

:error
echo.
echo حدث خطأ. تأكد أن Flutter و Python مثبتان ويعملان:
echo flutter doctor
echo python --version
echo ثم جرب مرة أخرى.
pause
exit /b 1
