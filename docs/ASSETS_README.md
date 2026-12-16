# دارایی‌های بصری ساختمان‌ها

## اولویت بارگذاری در Godot
1. اگر مدل اختصاصی GLB در `Godot/assets/models/<kind>.glb` موجود باشد، مدل سه‌بعدی واقعی بارگذاری می‌شود.
2. در غیر این صورت، تصویر ایزومتریک اختصاصی `Godot/assets/buildings/<kind>.svg` به‌صورت `Sprite3D` در صحنه سه‌بعدی قرار می‌گیرد؛ ریشه ساختمان همچنان Node3D مستقل باقی می‌ماند و منطق انتخاب، ساخت و ارتقا را نگه می‌دارد.
3. اگر هیچ‌کدام موجود نباشد، مدل procedural فعلی نقش پشتیبان را دارد.

## تصاویر ایزومتریک
پوشه `Godot/assets/buildings/` شامل ۱۹ تصویر جداگانه است:
- citadel, barracks, tower, spy_tower, storehouse
- market, gate, academy, well
- commanders_hall, hospital, siege_workshop, alliance_hall
- farm, lumber, military_tent
- gold_mine, silver_mine, iron_mine

این SVGها تصاویر مستقل با نمای ایزومتریک و پس‌زمینه شفاف هستند؛ آن‌ها مدل مش سه‌بعدی قابل ویرایش نیستند. برای کیفیت نهایی بالاتر می‌توان هرکدام را بعداً با GLB اختصاصی جایگزین کرد، بدون تغییر منطق شهر.

## تولید مدل‌های GLB
از ریشهٔ ریپو:

```bash
pip install trimesh pillow numpy
python3 tools/generate_persian_buildings.py
```

خروجی: `Godot/assets/models/*.glb`

## مقیاس بارگذاری GLB
- citadel: 1.72
- tower / spy_tower / gate: حدود 0.9 تا 0.95
- سایر ساختمان‌ها: مقیاس اختصاصی در MODEL_SCALE یا مقدار پیش‌فرض 0.82
