#if UNITY_EDITOR
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine.SceneManagement;

public static class PersiaProjectTools
{
    [MenuItem("Persia Strategy/Create Prototype Scene")]
    public static void CreatePrototypeScene()
    {
        if (!Directory.Exists("Assets/Scenes"))
            Directory.CreateDirectory("Assets/Scenes");

        Scene scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        EditorSceneManager.SaveScene(scene, "Assets/Scenes/PersiaPrototype.unity");
        AssetDatabase.Refresh();
    }
}
#endif
