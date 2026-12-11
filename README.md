# Persia Strategy

پروژه مستقل بازی استراتژیک با الهام از تاریخ و معماری ایران.

<badge>موتور فعال: Godot 4.3</badge>

نسخه فعال توسعه در پوشه `Godot/` قرار دارد. انتقال از Unity با تأیید کاربر انجام شده تا ساخت APK به لایسنس Unity وابسته نباشد. فایل‌های Unity فعلاً فقط برای نگهداری سابقه باقی مانده‌اند.

## اصول توسعه
- پروژه مستقل است و به مخزن قدیمی Last Kingdom دست نمی‌زند.
- هر مرحله، تغییر، خطا و نتیجه آزمایش در همین مخزن ثبت می‌شود.
- شاخه اصلی نهایی `main` است؛ انتقال Godot فعلاً در شاخه کاری `godot-migration` انجام شده است.
- خروجی هدف Android APK و معماری ARM64 است.
- تا زمان اجرای موفق workflow و نصب/آزمون روی گوشی، APK را آماده یا تست‌شده اعلام نمی‌کنیم.

## ساختار و اسناد
- [پروژه Godot](Godot/)
- [شرح انتقال به Godot](docs/GODOT_MIGRATION.md)
- [گزارش مهاجرت](docs/WORKLOG_GODOT.md)
- [نقشه راه](docs/ROADMAP.md)
- [تصمیم‌های فنی](docs/DECISIONS.md)
- [گزارش پیشرفت قبلی](docs/WORKLOG.md)
- [فهرست ایرادها](docs/BUGS.md)

## ساخت APK
Workflow: [Build Persia Strategy Android APK (Godot)](.github/workflows/godot-android.yml)

پس از ادغام شاخه مهاجرت به `main`، می‌توان ساخت خودکار را از تب Actions اجرا کرد. خروجی به‌صورت Artifact با نام `PersiaStrategy-Android-APK` ارائه می‌شود.
