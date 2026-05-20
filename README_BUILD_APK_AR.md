# طريقة بناء APK

## على Codemagic

1. ارفع محتويات مجلد المشروع إلى GitHub.
2. افتح Codemagic واختر المستودع.
3. اختر الفرع `main`.
4. اختر Workflow باسم `Build Rita Supermarket APK`.
5. اضغط `Start new build`.
6. بعد النجاح، حمّل `app-release.apk` من قسم `Artifacts`.

## على ويندوز

افتح CMD داخل مجلد المشروع وشغل:

```bat
tool\build_apk_windows.bat
```

ملف APK سيظهر غالبًا في:

```text
build\app\outputs\flutter-apk\app-release.apk
```

## ملاحظة إصلاح file_picker

هذه النسخة مثبتة على:

```yaml
file_picker: 10.3.10
```

لا تغيّرها إلى 10.3.11 لأن هذا الإصدار مسحوب من pub.dev، ولا تغيّرها إلى 11.x إلا إذا تم تعديل كود FilePicker بالكامل.

