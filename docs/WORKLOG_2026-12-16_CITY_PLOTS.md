# Worklog — 2026-12-16 — City plots and mining sites

Branch: `feature/core-game-rules`

## Implemented
- Added exactly 32 typed construction plots: 5 farms, 5 lumberyards, 7 military tents, 5 gold mines, 5 silver mines, and 5 iron mines.
- Each plot exposes only its matching building type in the construction menu.
- Military tent plots unlock in order: tent 1 at castle level 6, then one per castle level through tent 7 at level 12.
- New cities leave all 15 mine plots empty for the player to build on. Existing saved mine buildings are restored at their saved positions, so they occupy their corresponding plots rather than being duplicated.
- Added gold-mine production to the local prototype resource loop and corrected the duplicate silver-mine cost entry.
- Added 19 separate isometric SVG building assets under `Godot/assets/buildings/` for the citadel, fixed landmarks, production buildings, and three mine types.
- `city_3d.gd` now loads a matching SVG into a `Sprite3D` when no GLB model exists; the building remains a separate selectable 3D scene node, not part of a flattened city screenshot.
- Added the missing fixed landmarks (commanders' hall, hospital, siege workshop, alliance hall) to new cities and a migration helper to add them to existing local saves once.
- Fixed inner-city landmarks now show a fixed-building status instead of opening a visual upgrade flow. Production buildings and mines remain upgradeable.

## Not yet completed
- The SVGs are 3D-style isometric illustrations on Sprite3D planes, not full editable 3D meshes/GLB models. True 3D model replacements remain a later art task.
- No Godot editor/runtime is installed in this execution environment, so the GDScript and SVG import/render path have not been run or visually tested.
- No APK was built.

## Verification
- GitHub writes succeeded on `feature/core-game-rules`; the city script, rule file, art assets, and documentation are committed.
- The building asset directory was fetched from GitHub and contains 19 SVG files.
- No GitHub Actions workflow run was returned for the latest push commit.
- `main` was not changed.


## بازطراحی کیفیت تصاویر ساختمان‌ها و هماهنگی با صحنه — ۲۰۲۶-۱۲-۱۶

- هر ۱۹ تصویر مستقل ساختمان به نسخهٔ ایزومتریک ۱۰۲۴×۱۰۲۴ با سایهٔ نرم، سطوح روشن/تیره، قاب سنگی و تزئینات هماهنگ با پالت خاک، سنگ، فیروزه‌ای و طلایی ارتقا یافت.
- مزرعه، چوب‌بری، چادر نظامی و سه معدن جزئیات اختصاصی متناسب با کارکرد خود دارند؛ ساختمان‌های شاخص نیز فرم و تزئینات سلطنتی/دفاعی خود را حفظ می‌کنند.
- جای‌گذاری Sprite3D اصلاح شد: ارتفاع هر تصویر با مقیاس همان ساختمان محاسبه می‌شود تا لبهٔ پایه روی زمین قرار بگیرد و تصویر در کف محوطه فرو نرود.
- نمایش Sprite3D بدون سایه‌زنی مجدد تنظیم شد تا رنگ و کنتراست طراحی‌شده با نور صحنه تغییر نکند.
- محدودیت فنی: این تصاویر همچنان Sprite3D ایزومتریک هستند و مش سه‌بعدی واقعی نیستند؛ مدل GLB در صورت وجود همچنان اولویت دارد.
- اعتبارسنجی Godot، مشاهدهٔ صحنه در دستگاه و ساخت APK هنوز انجام نشده است؛ بنابراین هم‌خوانی نهایی در زمان اجرا تأییدشده محسوب نمی‌شود.


## تصاویر هیولاها و اردوگاه‌ها — ۲۰۲۶-۱۲-۱۶

- ۶ تصویر مستقل هیولا با سبک فانتزی-ایزومتریک و رنگ‌بندی هماهنگ با بازی اضافه شد: غول سنگی، عقرب زرهی، گریفین، دیو بیابانی، مار فیروزه‌ای و اژدهای آتشین.
- ۶ تصویر مستقل اردوگاه اضافه شد: اردوگاه راهزنان، پایگاه مستحکم، لانه غاری، اردوگاه چادرنشینان، برج دیده‌بانی و آشیانه آتشفشانی.
- صحنه نبرد اکنون تصاویر هیولا را برای مدافعان و تصویر اردوگاه را در پس‌زمینه میدان نبرد بارگذاری می‌کند؛ سربازان بازیکن هنوز مدل نمایشی قبلی را دارند.
- فایل‌ها در مسیرهای `Godot/assets/monsters/` و `Godot/assets/camps/` قرار دارند و به‌صورت Sprite3D مستقل استفاده می‌شوند.
- این تصاویر نمای سه‌بعدی ایزومتریک دارند اما مدل مش سه‌بعدی واقعی نیستند.
- محدودیت فعلی: نقشه جهان هنوز اردوگاه‌های بازیکنان/هیولاها را به‌صورت نقاط قابل انتخاب نمایش نمی‌دهد؛ شمارنده‌های ۳۰ نوع هیولا و ۳۰ نوع اردوگاه نیز هنوز به ۶ دارایی فعلی متصل نشده‌اند.
- Godot در محیط اجرا در دسترس نیست؛ بنابراین واردشدن SVGها و ظاهر نهایی میدان نبرد در اجرا هنوز تأیید نشده است.


## پیشرفت سطح هیولاها، اردوگاه‌ها و مسیرهای جهان — ۲۰۲۶-۱۲-۱۶

- سقف سطح هیولا و اردوگاه روی ۳۰ تعریف شد؛ پنج ردهٔ بصری در بازه‌های ۱–۶، ۷–۱۲، ۱۳–۱۸، ۱۹–۲۴ و ۲۵–۳۰ قرار گرفت.
- قدرت پایهٔ هیولا با ضریب رشد ۱۳٪ در هر سطح و سلامتی با ضریب ۱۲٪ رشد می‌کند؛ دفاع اردوگاه نیز در هر سطح ۱۲٫۵٪ رشد می‌کند. توابع مرکزی در `game_rules.gd` اضافه شدند.
- در صحنه نبرد، سطح هدف قابل ارسال به `configure_battle` است؛ ردهٔ بصری از سطح انتخاب می‌شود و قدرت هیولا و دفاع اردوگاه در شدت تلفات سپاه بازیکن اثر می‌گذارند.
- اندازهٔ نمایش موجودات در تمام سطوح ثابت نگه داشته شد تا نسبت طبیعی آن‌ها حفظ شود؛ تغییر رده با تفاوت رنگ/ظاهر مرحله‌ای مشخص می‌شود.
- در رابط کرهٔ جهان، مسیر رفت و برگشت با فلش‌های کوچک اضافه شد. رنگ مسیر بازیکن فیروزه‌ای، متحد سبز، سایرین سفید و رویداد حمله یا جاسوسی قرمز است.
- رابط عمومی `set_march_routes` برای دریافت فهرست مسیرها اضافه شد. هر مسیر به مختصات جغرافیایی شروع/مقصد و مالک/نوع رویداد نیاز دارد؛ اتصال این داده‌ها به رویدادهای واقعی سرور، لشکرکشی و جاسوسی هنوز انجام نشده است.
- سطح‌بندی فعلی در منطق نبرد نمونه اعمال شده، اما ۳۰ سطح مستقل برای هر نوع هیولا/اردوگاه و دارایی‌های هنری اختصاصی هر پنج رده هنوز کامل نیست.
- اجرای Godot و تست گرافیکی/نبرد انجام نشده است؛ صحت نهایی زمان اجرا تأیید نشده است.


## ادامه توسعه مسیرهای لشکرکشی — ۲۰۲۶-۱۲-۱۶

- نشانگر متحرک کوچک به مسیر نقشه اضافه شد؛ در صورت دریافت `started_at` و `duration_seconds` از داده مسیر، نشانگر در مسیر رفت حرکت می‌کند و سپس مسیر برگشت را طی می‌کند.
- بازترسیم نقشه برای مسیرهای زمان‌دار فعال است و هنگام مخفی بودن نقشه یا نامعتبر بودن کنترل کره، از درخواست بازترسیم جلوگیری می‌شود.
- این قابلیت فعلاً فقط در لایه نمایش آماده است؛ داده زمان شروع/مدت هنوز از سامانه واقعی لشکرکشی دریافت نمی‌شود و مورد مربوط به اتصال/تست در فهرست مادر همچنان باز می‌ماند.
- اجرای Godot و تست بصری انجام نشده است.


## اصلاح نمایش مسیرها روی کره زمین — ۲۰۲۶-۱۲-۱۶

- رسم مسیر رفت و برگشت به قطعه‌های پیوسته در نیم‌کره قابل مشاهده تقسیم شد.
- بخش‌هایی که پشت کره قرار می‌گیرند دیگر نباید با یک خط مستقیم از روی سطح قابل مشاهده به هم متصل شوند.
- نمونه‌برداری مسیر برای نرم‌تر شدن منحنی از ۴۱ به ۸۱ نقطه افزایش یافت.
- فلش‌های جهت فقط روی قطعه‌های پیوسته قابل مشاهده رسم می‌شوند.
- این تغییر کدنویسی شده اما هنوز در Godot اجرا و از نظر بصری بررسی نشده است؛ بنابراین معیار تست مسیرهای عبوری از لبه دید در فهرست مادر باز می‌ماند.
