# Unity Setup Checklist - Complete Task

## ✅ What You Need to Create in Unity

### 1. **Unity Scripts** (Create these C# files)

#### A. `FlutterSceneManager.cs`
**Location**: `Assets/Scripts/FlutterSceneManager.cs`
```csharp
using UnityEngine;
using UnityEngine.SceneManagement;

public class FlutterSceneManager : MonoBehaviour
{
    void Start()
    {
        // Send initial scene info to Flutter
        SendMessageToFlutter($"unity_ready_{SceneManager.GetActiveScene().name}");
    }
    
    // Load scene by index (called from Flutter)
    public void LoadScene(string sceneIndex)
    {
        int index = int.Parse(sceneIndex);
        SceneManager.LoadScene(index);
        SendMessageToFlutter($"scene_loaded_{index}");
    }
    
    // Load scene by name (called from Flutter)
    public void LoadSceneByName(string sceneName)
    {
        SceneManager.LoadScene(sceneName);
        SendMessageToFlutter($"scene_loaded_{sceneName}");
    }
    
    // Send message back to Flutter
    private void SendMessageToFlutter(string message)
    {
        #if UNITY_ANDROID && !UNITY_EDITOR
        try
        {
            UnityEngine.Object.FindObjectOfType<FlutterUnityIntegration.UnityMessageManager>()
                .SendMessageToFlutter(message);
        }
        catch (System.Exception e)
        {
            Debug.LogError($"Failed to send message to Flutter: {e.Message}");
        }
        #endif
    }
}
```

#### B. `FlutterCommunicator.cs`
**Location**: `Assets/Scripts/FlutterCommunicator.cs`
```csharp
using UnityEngine;

public class FlutterCommunicator : MonoBehaviour
{
    public static FlutterCommunicator Instance { get; private set; }
    
    void Awake()
    {
        if (Instance == null)
        {
            Instance = this;
            DontDestroyOnLoad(gameObject);
        }
        else
        {
            Destroy(gameObject);
        }
    }
    
    // Handle messages from Flutter
    public void OnFlutterMessage(string message)
    {
        Debug.Log($"Message from Flutter: {message}");
        
        // Handle different message types
        if (message.Contains("button_pressed"))
        {
            HandleButtonPress(message);
        }
        else if (message.Contains("scene_request"))
        {
            HandleSceneRequest(message);
        }
    }
    
    private void HandleButtonPress(string message)
    {
        // Send confirmation back to Flutter
        SendMessageToFlutter($"button_received_{message}");
    }
    
    private void HandleSceneRequest(string message)
    {
        // Parse scene request and load scene
        string sceneName = message.Replace("scene_request_", "");
        GetComponent<FlutterSceneManager>().LoadSceneByName(sceneName);
    }
    
    public void SendMessageToFlutter(string message)
    {
        #if UNITY_ANDROID && !UNITY_EDITOR
        try
        {
            UnityEngine.Object.FindObjectOfType<FlutterUnityIntegration.UnityMessageManager>()
                .SendMessageToFlutter(message);
        }
        catch (System.Exception e)
        {
            Debug.LogError($"Failed to send message to Flutter: {e.Message}");
        }
        #endif
    }
}
```

#### C. `TestGameObject.cs`
**Location**: `Assets/Scripts/TestGameObject.cs`
```csharp
using UnityEngine;

public class TestGameObject : MonoBehaviour
{
    public Color objectColor = Color.white;
    private Renderer objectRenderer;
    
    void Start()
    {
        objectRenderer = GetComponent<Renderer>();
        if (objectRenderer != null)
        {
            objectRenderer.material.color = objectColor;
        }
    }
    
    void Update()
    {
        // Simple rotation animation
        transform.Rotate(0, 50 * Time.deltaTime, 0);
    }
    
    void OnMouseDown()
    {
        // Send click event to Flutter
        FlutterCommunicator.Instance?.SendMessageToFlutter($"object_clicked_{gameObject.name}");
    }
}
```

### 2. **Unity Scenes** (Create these scenes)

#### A. **SampleScene** (Default - Already exists)
- **Setup**: Add FlutterSceneManager and FlutterCommunicator GameObjects
- **Content**: 
  - Main Camera
  - Directional Light
  - Cube with TestGameObject script (Red color)
  - UI Canvas with "Sample Scene" text

#### B. **MenuScene**
- **Create**: File → New Scene → Save as "MenuScene"
- **Content**:
  - Main Camera
  - Directional Light
  - Sphere with TestGameObject script (Blue color)
  - UI Canvas with "Menu Scene" text

#### C. **GameScene**
- **Create**: File → New Scene → Save as "GameScene"
- **Content**:
  - Main Camera
  - Directional Light
  - Capsule with TestGameObject script (Green color)
  - UI Canvas with "Game Scene" text

### 3. **Unity Configuration**

#### A. **Build Settings**
1. File → Build Settings
2. Add scenes in this order:
   - [0] SampleScene
   - [1] MenuScene
   - [2] GameScene
3. Set Platform to Android

#### B. **Project Settings**
1. Edit → Project Settings
2. XR Plug-in Management → Initialize XR on Startup = OFF
3. Player Settings → Android:
   - Minimum API Level: 24
   - Target API Level: 34
   - Scripting Backend: IL2CPP
   - Api Compatibility Level: .NET Standard 2.1

### 4. **GameObject Setup** (In each scene)

#### A. **FlutterManager** GameObject
- Create Empty GameObject named "FlutterManager"
- Add FlutterSceneManager script
- Add FlutterCommunicator script
- Set as DontDestroyOnLoad

#### B. **Test Objects**
- SampleScene: Red Cube at (0,0,0)
- MenuScene: Blue Sphere at (0,0,0)
- GameScene: Green Capsule at (0,0,0)

### 5. **Export Settings**

#### A. **Android Build**
1. File → Build Settings → Android
2. Export Project = ON
3. Export to: `android/unityLibrary`
4. Click "Export"

#### B. **Verification**
- Check files are in `android/unityLibrary/`
- Verify `build.gradle` exists
- Confirm scenes are included in build

## ✅ Testing Checklist

### 1. **In Unity Editor**
- [ ] All scripts compile without errors
- [ ] All scenes load properly
- [ ] FlutterManager exists in each scene
- [ ] Test objects are visible and rotate

### 2. **In Flutter App**
- [ ] App builds successfully
- [ ] Unity view loads and shows default scene
- [ ] Scene switching buttons work
- [ ] Communication messages are received

### 3. **Complete Integration**
- [ ] Can switch between all 3 scenes
- [ ] Unity objects respond to clicks
- [ ] Messages flow both ways (Flutter ↔ Unity)
- [ ] No errors in console

## 🚨 Common Issues & Fixes

1. **Script Compilation Errors**
   - Check namespace: `FlutterUnityIntegration`
   - Verify Unity version compatibility

2. **Scene Not Loading**
   - Ensure scenes are in Build Settings
   - Check scene names match exactly

3. **Communication Issues**
   - Verify UnityMessageManager exists
   - Check Android build configuration

## 📁 Final File Structure

```
Unity Project/
├── Assets/
│   ├── Scenes/
│   │   ├── SampleScene.unity
│   │   ├── MenuScene.unity
│   │   └── GameScene.unity
│   └── Scripts/
│       ├── FlutterSceneManager.cs
│       ├── FlutterCommunicator.cs
│       └── TestGameObject.cs
└── ProjectSettings/
    └── (Unity manages these)
```

**After completing this checklist, your Unity-Flutter integration will be fully functional!** 