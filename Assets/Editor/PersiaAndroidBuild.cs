#if UNITY_EDITOR
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

public static class PersiaAndroidBuild
{
    private const string ScenePath = "Assets/Scenes/PersiaPrototype.unity";
    private const string OutputPath = "Builds/Android/PersiaStrategy.apk";

    [MenuItem("Persia Strategy/Build Android APK")]
    public static void BuildAndroidApk()
    {
        if (!Directory.Exists("Assets/Scenes"))
            Directory.CreateDirectory("Assets/Scenes");

        if (!File.Exists(ScenePath))
        {
            Scene scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            EditorSceneManager.SaveScene(scene, ScenePath);
        }

        EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.Android, BuildTarget.Android);
        PlayerSettings.SetApplicationIdentifier(BuildTargetGroup.Android, "com.persiastrategy.game");
        PlayerSettings.productName = "Persia Strategy";
        PlayerSettings.bundleVersion = "0.1.0";
        PlayerSettings.Android.bundleVersionCode = 1;
        PlayerSettings.Android.minSdkVersion = MinimumAndroidSdkVersion();
        PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
        PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
        PlayerSettings.runInBackground = false;

        Directory.CreateDirectory("Builds/Android");
        BuildPlayerOptions options = new BuildPlayerOptions
        {
            scenes = new[] { ScenePath },
            locationPathName = OutputPath,
            target = BuildTarget.Android,
            options = BuildOptions.None
        };

        BuildReport report = BuildPipeline.BuildPlayer(options);
        if (report.summary.result == BuildResult.Succeeded)
            Debug.Log("Persia Strategy APK created: " + Path.GetFullPath(OutputPath));
        else
            Debug.LogError("Android build failed. Check the Unity Console and Android Build Support modules.");
    }

    private static AndroidSdkVersions MinimumAndroidSdkVersion()
    {
        return AndroidSdkVersions.AndroidApiLevel23;
    }
}
#endif
