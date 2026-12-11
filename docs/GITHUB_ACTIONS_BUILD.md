# ساخت APK با GitHub Actions

Workflow در مسیر `.github/workflows/android-apk.yml` قرار دارد و خروجی را به‌صورت Artifact در GitHub Actions منتشر می‌کند.

## پیش‌نیاز اجباری: مجوز Unity
GitHub runner باید بتواند Unity Editor را با مجوز معتبر اجرا کند. مقدار مجوز را در فایل‌های مخزن قرار ندهید.

1. از Unity Hub/حساب Unity خود مجوز Personal یا مجوز معتبر سازمانی را فعال کنید.
2. مقدار فایل لایسنس Unity را به‌صورت یک GitHub Actions Secret با نام دقیق `UNITY_LICENSE` در مسیر:
   **Repository → Settings → Secrets and variables → Actions → New repository secret**
   ذخیره کنید.
3. به **Actions → Build Persia Strategy Android APK → Run workflow** بروید.
4. پس از پایان موفق، در صفحه همان اجرا بخش **Artifacts** را باز کنید و فایل `PersiaStrategy-Android-APK` را دریافت کنید.

## مسیر خروجی
- فایل داخل runner: `Builds/Android/PersiaStrategy.apk`
- Artifact: `PersiaStrategy-Android-APK`
- نسخه برنامه: `0.1.0`
- شناسه بسته: `com.persiastrategy.game`

## نکته امنیتی و وضعیت
- محتوای لایسنس را در چت، کد، issue یا فایل عمومی مخزن منتشر نکنید؛ فقط در Secret خصوصی GitHub ذخیره شود.
- این workflow فقط زیرساخت ساخت را فراهم می‌کند؛ تا وقتی Secret معتبر تنظیم نشود، ساخت Unity ممکن نیست.
- اجرای موفق workflow، جای تست روی گوشی واقعی را نمی‌گیرد.
- کد فعلی نمونه اولیه است؛ نبرد زنده، هوش مصنوعی کامل دشمن، انیمیشن و مدل‌های هنری نهایی، صدای بازی و آنلاین هنوز پیاده‌سازی نشده‌اند.
