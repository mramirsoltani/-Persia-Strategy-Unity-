# بهینه‌سازی بارگذاری GLB

## وضعیت فعلی
- پوشه `Godot/assets/models/` در ریپو خالی است (فقط `.gitkeep`).
- بدون فایل `.glb`، بازی از **مدل procedural** استفاده می‌کند.
- با وجود GLB، بارگذاری یک‌بار انجام می‌شود و در `_model_cache` نگه داشته می‌شود.

## مسیر فایل
`res://assets/models/{kind}.glb`  
مثال: `citadel.glb`, `barracks.glb`, `iron_mine.glb`

## تولید
```bash
cd <repo>
pip install trimesh pillow numpy
python3 tools/generate_persian_buildings.py
# خروجی در Godot/assets/models/
```

## مقیاس (MODEL_SCALE)
| kind | scale |
|------|-------|
| citadel | 1.55 |
| tower / gate | 0.95 |
| barracks / market | ~0.88–0.9 |
| اقتصادی | ~0.75–0.85 |

با ارتقا، مقیاس حداکثر ~۱۲٪ رشد می‌کند.

## نکات Godot
1. بعد از اضافه کردن GLB، یک‌بار پروژه را باز کنید تا import شود.
2. برای موبایل: در Import، `Meshes > Compress` و LOD را فعال نگه دارید.
3. از `load()` همزمان در `_ready` فقط برای ۱۰ ساختمان اولیه استفاده می‌شود؛ بقیه lazy هستند.
