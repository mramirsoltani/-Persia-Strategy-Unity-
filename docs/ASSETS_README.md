# تولید مدل‌های GLB

از ریشهٔ ریپو:

```bash
pip install trimesh pillow numpy
python3 tools/generate_persian_buildings.py
```

خروجی: `Godot/assets/models/*.glb`

اگر GLB موجود نباشد، `city_3d.gd` از مدل procedural با سیلوئت متمایز استفاده می‌کند.

مقیاس بارگذاری GLB:
- citadel: 1.52
- سایر: 0.82
