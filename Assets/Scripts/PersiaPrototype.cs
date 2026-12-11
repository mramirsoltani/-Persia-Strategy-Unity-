using System;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// First playable Unity prototype for Persia Strategy.
/// Creates a small 3D base-building sandbox at runtime; no external assets required.
/// </summary>
public class PersiaPrototype : MonoBehaviour
{
    private const int GridSize = 18;
    private const float TileSize = 1f;
    private const string SaveKey = "PERSIA_STRATEGY_SAVE_V01";

    [Serializable]
    public class BuildingData
    {
        public int id;
        public string type;
        public int x;
        public int z;
        public int level;
    }

    [Serializable]
    public class SaveData
    {
        public int gold;
        public int lifeWater;
        public int nextId;
        public List<BuildingData> buildings = new List<BuildingData>();
        public int troops;
        public int trainingRemaining;
    }

    private class BuildingDefinition
    {
        public string id;
        public string title;
        public int goldCost;
        public int waterCost;
        public int width;
        public int height;
        public int goldPerMinute;
        public int waterPerMinute;
        public Color color;
    }

    private readonly Dictionary<string, BuildingDefinition> definitions = new Dictionary<string, BuildingDefinition>();
    private readonly List<BuildingData> buildings = new List<BuildingData>();
    private readonly Dictionary<int, GameObject> views = new Dictionary<int, GameObject>();
    private readonly HashSet<Vector2Int> occupied = new HashSet<Vector2Int>();

    private int gold = 650;
    private int lifeWater = 350;
    private int troops;
    private int nextId = 1;
    private int trainingRemaining;
    private int selectedId = -1;
    private string buildMode = "";
    private string message = "پایگاه خود را گسترش دهید";
    private float resourceTimer;
    private float trainingTimer;
    private float goldFraction;
    private float waterFraction;
    private Camera gameCamera;
    private Material groundMaterial;

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
    private static void AutoStart()
    {
        if (FindObjectOfType<PersiaPrototype>() != null) return;
        GameObject root = new GameObject("Persia Strategy - Runtime");
        root.AddComponent<PersiaPrototype>();
    }

    private void Awake()
    {
        Application.targetFrameRate = 60;
        DefineBuildings();
        CreateWorld();
        if (!LoadGame())
        {
            PlaceInitialBuilding("Citadel", GridSize / 2 - 1, GridSize / 2 - 1);
            PlaceInitialBuilding("GoldMine", 5, 5);
            PlaceInitialBuilding("LifeWell", 11, 5);
            PlaceInitialBuilding("Barracks", 5, 11);
        }
        else
        {
            RebuildViews();
        }
    }

    private void Update()
    {
        resourceTimer += Time.deltaTime;
        if (resourceTimer >= 1f)
        {
            resourceTimer = 0f;
            ProduceResources();
        }

        if (trainingRemaining > 0)
        {
            trainingTimer += Time.deltaTime;
            if (trainingTimer >= 5f)
            {
                trainingTimer = 0f;
                trainingRemaining--;
                troops++;
                message = "یک سرباز آموزش دید";
                SaveGame();
            }
        }

        HandleWorldInput();
    }

    private void DefineBuildings()
    {
        AddDefinition("Citadel", "ارگ مرکزی", 0, 0, 2, 2, 0, 0, new Color(0.72f, 0.48f, 0.25f));
        AddDefinition("GoldMine", "معدن سکه", 120, 0, 1, 1, 18, 0, new Color(0.88f, 0.68f, 0.16f));
        AddDefinition("LifeWell", "آب‌انبار حیات", 100, 0, 1, 1, 0, 14, new Color(0.16f, 0.58f, 0.78f));
        AddDefinition("Barracks", "لشکرگاه", 160, 35, 2, 1, 0, 0, new Color(0.55f, 0.34f, 0.22f));
        AddDefinition("ArcherTower", "برج کمانداران", 210, 45, 1, 1, 0, 0, new Color(0.48f, 0.48f, 0.52f));
        AddDefinition("Wall", "دیوار خشتی", 25, 0, 1, 1, 0, 0, new Color(0.67f, 0.54f, 0.40f));
    }

    private void AddDefinition(string id, string title, int g, int w, int width, int height,
        int goldRate, int waterRate, Color color)
    {
        definitions[id] = new BuildingDefinition {
            id = id, title = title, goldCost = g, waterCost = w,
            width = width, height = height, goldPerMinute = goldRate,
            waterPerMinute = waterRate, color = color
        };
    }

    private void CreateWorld()
    {
        GameObject ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
        ground.name = "Persian Plateau";
        ground.transform.position = new Vector3(GridSize / 2f, -0.08f, GridSize / 2f);
        ground.transform.localScale = new Vector3(GridSize / 10f, 1f, GridSize / 10f);
        groundMaterial = new Material(Shader.Find("Standard"));
        groundMaterial.color = new Color(0.72f, 0.66f, 0.48f);
        ground.GetComponent<Renderer>().material = groundMaterial;

        GameObject grid = new GameObject("Grid Lines");
        for (int i = 0; i <= GridSize; i++)
        {
            CreateGridLine(grid.transform, new Vector3(i, 0.005f, 0), new Vector3(i, 0.005f, GridSize));
            CreateGridLine(grid.transform, new Vector3(0, 0.005f, i), new Vector3(GridSize, 0.005f, i));
        }

        GameObject sun = new GameObject("Sun");
        Light light = sun.AddComponent<Light>();
        light.type = LightType.Directional;
        light.intensity = 1.15f;
        sun.transform.rotation = Quaternion.Euler(50f, -30f, 0f);

        GameObject cameraObject = new GameObject("Persia Camera");
        gameCamera = cameraObject.AddComponent<Camera>();
        gameCamera.orthographic = true;
        gameCamera.orthographicSize = 13f;
        cameraObject.transform.position = new Vector3(GridSize / 2f, 23f, -7f);
        cameraObject.transform.rotation = Quaternion.Euler(62f, 0f, 0f);
        gameCamera.clearFlags = CameraClearFlags.SolidColor;
        gameCamera.backgroundColor = new Color(0.34f, 0.48f, 0.57f);
        cameraObject.AddComponent<AudioListener>();
    }

    private void CreateGridLine(Transform parent, Vector3 start, Vector3 end)
    {
        GameObject lineObject = new GameObject("Grid");
        lineObject.transform.SetParent(parent);
        LineRenderer line = lineObject.AddComponent<LineRenderer>();
        line.positionCount = 2;
        line.SetPosition(0, start);
        line.SetPosition(1, end);
        line.startWidth = 0.018f;
        line.endWidth = 0.018f;
        line.material = new Material(Shader.Find("Sprites/Default"));
        line.startColor = new Color(0.26f, 0.24f, 0.19f, 0.45f);
        line.endColor = line.startColor;
    }

    private void HandleWorldInput()
    {
        // Mouse support for the Editor and touch support for Android phones.
        if (Input.touchCount > 0)
        {
            for (int i = 0; i < Input.touchCount; i++)
            {
                Touch touch = Input.GetTouch(i);
                if (touch.phase == TouchPhase.Began)
                    ProcessWorldTap(touch.position);
            }
            return;
        }

        if (Input.GetMouseButtonDown(0))
            ProcessWorldTap(Input.mousePosition);
    }

    private void ProcessWorldTap(Vector2 screenPosition)
    {
        // The left HUD panel owns its own touches/clicks.
        float panelWidth = Mathf.Min(300f, Screen.width * 0.42f);
        if (screenPosition.x < panelWidth) return;

        Ray ray = gameCamera.ScreenPointToRay(screenPosition);
        RaycastHit hit;
        if (!Physics.Raycast(ray, out hit, 100f)) return;

        BuildingMarker marker = hit.collider.GetComponent<BuildingMarker>();
        if (marker != null)
        {
            selectedId = marker.BuildingId;
            buildMode = "";
            return;
        }

        if (hit.collider.gameObject.name == "Persian Plateau" && buildMode != "")
        {
            Vector3 point = hit.point;
            int x = Mathf.FloorToInt(point.x);
            int z = Mathf.FloorToInt(point.z);
            TryPlace(buildMode, x, z);
        }
        else
        {
            selectedId = -1;
        }
    }

    private void ProduceResources()
    {
        float goldRate = 0f;
        float waterRate = 0f;
        foreach (BuildingData item in buildings)
        {
            BuildingDefinition def;
            if (!definitions.TryGetValue(item.type, out def)) continue;
            goldRate += def.goldPerMinute * item.level;
            waterRate += def.waterPerMinute * item.level;
        }
        goldFraction += goldRate / 60f;
        waterFraction += waterRate / 60f;
        int earnedGold = Mathf.FloorToInt(goldFraction);
        int earnedWater = Mathf.FloorToInt(waterFraction);
        gold += earnedGold;
        lifeWater += earnedWater;
        goldFraction -= earnedGold;
        waterFraction -= earnedWater;
    }

    private void PlaceInitialBuilding(string type, int x, int z)
    {
        BuildingData data = new BuildingData { id = nextId++, type = type, x = x, z = z, level = 1 };
        buildings.Add(data);
        MarkOccupied(data, true);
        CreateBuildingView(data);
    }

    private bool TryPlace(string type, int x, int z)
    {
        BuildingDefinition def = definitions[type];
        if (x < 0 || z < 0 || x + def.width > GridSize || z + def.height > GridSize)
        {
            message = "ساختمان باید داخل محدوده پایگاه باشد";
            return false;
        }
        if (gold < def.goldCost || lifeWater < def.waterCost)
        {
            message = "منابع کافی نیست";
            return false;
        }
        for (int dx = 0; dx < def.width; dx++)
            for (int dz = 0; dz < def.height; dz++)
                if (occupied.Contains(new Vector2Int(x + dx, z + dz)))
                {
                    message = "این محل قبلاً اشغال شده است";
                    return false;
                }

        gold -= def.goldCost;
        lifeWater -= def.waterCost;
        BuildingData data = new BuildingData { id = nextId++, type = type, x = x, z = z, level = 1 };
        buildings.Add(data);
        MarkOccupied(data, true);
        CreateBuildingView(data);
        selectedId = data.id;
        buildMode = "";
        message = def.title + " ساخته شد";
        SaveGame();
        return true;
    }

    private void MarkOccupied(BuildingData data, bool value)
    {
        BuildingDefinition def = definitions[data.type];
        for (int dx = 0; dx < def.width; dx++)
            for (int dz = 0; dz < def.height; dz++)
            {
                Vector2Int cell = new Vector2Int(data.x + dx, data.z + dz);
                if (value) occupied.Add(cell); else occupied.Remove(cell);
            }
    }

    private void CreateBuildingView(BuildingData data)
    {
        BuildingDefinition def = definitions[data.type];
        GameObject obj = GameObject.CreatePrimitive(PrimitiveType.Cube);
        obj.name = def.title + " #" + data.id;
        obj.transform.position = new Vector3(data.x + def.width / 2f, 0.45f + data.level * 0.12f, data.z + def.height / 2f);
        obj.transform.localScale = new Vector3(def.width * 0.82f, 0.8f + data.level * 0.24f, def.height * 0.82f);
        Renderer renderer = obj.GetComponent<Renderer>();
        Material mat = new Material(Shader.Find("Standard"));
        mat.color = Color.Lerp(def.color, Color.white, Mathf.Clamp01((data.level - 1) * 0.12f));
        renderer.material = mat;
        BuildingMarker marker = obj.AddComponent<BuildingMarker>();
        marker.BuildingId = data.id;
        views[data.id] = obj;

        GameObject roof = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        roof.name = "Decorative roof";
        roof.transform.SetParent(obj.transform);
        roof.transform.localPosition = new Vector3(0f, 0.62f, 0f);
        roof.transform.localScale = new Vector3(0.65f, 0.12f, 0.65f);
        roof.GetComponent<Collider>().enabled = false;
        roof.GetComponent<Renderer>().material = mat;
    }

    private void RebuildViews()
    {
        occupied.Clear();
        for (int i = 0; i < buildings.Count; i++)
        {
            MarkOccupied(buildings[i], true);
            CreateBuildingView(buildings[i]);
        }
    }

    private BuildingData GetSelected()
    {
        return buildings.Find(delegate(BuildingData b) { return b.id == selectedId; });
    }

    private void UpgradeSelected()
    {
        BuildingData data = GetSelected();
        if (data == null) { message = "ابتدا یک ساختمان را انتخاب کنید"; return; }
        int goldCost = 100 * data.level;
        int waterCost = data.type == "Citadel" ? 80 * data.level : 25 * data.level;
        if (gold < goldCost || lifeWater < waterCost) { message = "برای ارتقا منابع کافی ندارید"; return; }
        gold -= goldCost;
        lifeWater -= waterCost;
        data.level++;
        GameObject old;
        if (views.TryGetValue(data.id, out old)) Destroy(old);
        views.Remove(data.id);
        CreateBuildingView(data);
        message = "ساختمان به سطح " + data.level + " ارتقا یافت";
        SaveGame();
    }

    private void TrainTroop()
    {
        if (gold < 35 || lifeWater < 10) { message = "منابع کافی برای آموزش ندارید"; return; }
        if (trainingRemaining >= 8) { message = "صف آموزش پر است"; return; }
        gold -= 35;
        lifeWater -= 10;
        trainingRemaining++;
        message = "سرباز به صف آموزش اضافه شد";
        SaveGame();
    }

    private void SimulateRaid()
    {
        if (troops <= 0) { message = "ابتدا در لشکرگاه سرباز آموزش دهید"; return; }
        int power = troops * 12;
        int loot = Mathf.Min(180, 30 + power);
        gold += loot;
        troops = Mathf.Max(0, troops - Mathf.Max(1, troops / 4));
        message = "یورش آزمایشی موفق؛ غنیمت: " + loot + " سکه";
        SaveGame();
    }

    private void OnApplicationPause(bool paused)
    {
        if (paused) SaveGame();
    }

    private void OnApplicationQuit()
    {
        SaveGame();
    }

    private void SaveGame()
    {
        SaveData data = new SaveData();
        data.gold = gold;
        data.lifeWater = lifeWater;
        data.nextId = nextId;
        data.troops = troops;
        data.trainingRemaining = trainingRemaining;
        data.buildings = buildings;
        PlayerPrefs.SetString(SaveKey, JsonUtility.ToJson(data));
        PlayerPrefs.Save();
    }

    private bool LoadGame()
    {
        if (!PlayerPrefs.HasKey(SaveKey)) return false;
        try
        {
            SaveData data = JsonUtility.FromJson<SaveData>(PlayerPrefs.GetString(SaveKey));
            if (data == null || data.buildings == null || data.buildings.Count == 0) return false;
            gold = data.gold;
            lifeWater = data.lifeWater;
            nextId = Mathf.Max(1, data.nextId);
            troops = data.troops;
            trainingRemaining = data.trainingRemaining;
            buildings.Clear();
            buildings.AddRange(data.buildings);
            return true;
        }
        catch { return false; }
    }

    private void OnGUI()
    {
        GUI.skin.box.fontSize = 15;
        GUI.skin.button.fontSize = 14;
        GUI.skin.label.fontSize = 15;

        float uiScale = Mathf.Clamp(Screen.width / 900f, 0.78f, 1.25f);
        Matrix4x4 oldMatrix = GUI.matrix;
        GUI.matrix = Matrix4x4.Scale(new Vector3(uiScale, uiScale, 1f));
        float panelWidth = Mathf.Min(300f, Screen.width * 0.42f) / uiScale;
        GUILayout.BeginArea(new Rect(12, 12, panelWidth, (Screen.height - 24) / uiScale), GUI.skin.box);
        GUILayout.Label("PERSIA STRATEGY  |  نسخه آزمایشی");
        GUILayout.Space(6);
        GUILayout.Label("سکه: " + gold + "       آب حیات: " + lifeWater);
        GUILayout.Label("سربازان: " + troops + "       صف آموزش: " + trainingRemaining);
        GUILayout.Space(8);
        GUILayout.Label("ساخت‌وساز");
        DrawBuildButton("معدن سکه", "GoldMine");
        DrawBuildButton("آب‌انبار حیات", "LifeWell");
        DrawBuildButton("لشکرگاه", "Barracks");
        DrawBuildButton("برج کمانداران", "ArcherTower");
        DrawBuildButton("دیوار خشتی", "Wall");
        if (GUILayout.Button("لغو ساخت")) buildMode = "";
        GUILayout.Space(8);
        if (GUILayout.Button("ارتقای ساختمان انتخاب‌شده")) UpgradeSelected();
        if (GUILayout.Button("آموزش سرباز (۵ ثانیه)")) TrainTroop();
        if (GUILayout.Button("یورش آزمایشی")) SimulateRaid();
        if (GUILayout.Button("ذخیره بازی")) { SaveGame(); message = "بازی ذخیره شد"; }
        GUILayout.Space(10);
        GUILayout.Label(message, GUILayout.Height(48));
        GUILayout.Label("برای انتخاب ساختمان یا ساخت، روی زمین کلیک کنید.");
        GUILayout.EndArea();
        GUI.matrix = oldMatrix;
    }

    private void DrawBuildButton(string label, string type)
    {
        BuildingDefinition def = definitions[type];
        string cost = " (" + def.goldCost + " سکه";
        if (def.waterCost > 0) cost += "، " + def.waterCost + " آب";
        cost += ")";
        if (GUILayout.Button(label + cost))
        {
            buildMode = type;
            selectedId = -1;
            message = "محل ساخت " + label + " را روی زمین انتخاب کنید";
        }
    }
}

public class BuildingMarker : MonoBehaviour
{
    public int BuildingId;
}
