# Unity Scene Management in Flutter

## Overview
Flutter apps integrate with Unity through scene-based rendering. Here's how scene selection and management works:

## 1. Default Scene Selection

### Boot Scene (Automatic)
Unity automatically loads the **first scene** from the Build Settings when the Unity engine initializes:

```
Unity Build Settings → Scenes in Build:
[0] SampleScene ← This loads automatically
[1] MenuScene
[2] GameScene
```

### Current Implementation
```dart
// In lib/main.dart
EmbedUnity(
  onMessageFromUnity: _handleUnityMessage,
)
// Loads the default scene (index 0) automatically
```

## 2. Programmatic Scene Control

### A. Scene Loading by Index
```dart
// Load scene by build index
sendMessageToUnity('SceneManager', 'LoadScene', '0');
sendMessageToUnity('SceneManager', 'LoadScene', '1');
```

### B. Scene Loading by Name
```dart
// Load scene by name
sendMessageToUnity('SceneManager', 'LoadSceneByName', 'MainScene');
sendMessageToUnity('SceneManager', 'LoadSceneByName', 'MenuScene');
```

### C. Additive Scene Loading
```dart
// Load scene additively (keeps current scene)
sendMessageToUnity('SceneManager', 'LoadSceneAdditive', 'UIScene');
```

## 3. Unity-Side Scene Manager Script

Create this C# script in Unity to handle scene switching:

```csharp
// Assets/Scripts/FlutterSceneManager.cs
using UnityEngine;
using UnityEngine.SceneManagement;

public class FlutterSceneManager : MonoBehaviour
{
    // Load scene by index
    public void LoadScene(string sceneIndex)
    {
        int index = int.Parse(sceneIndex);
        SceneManager.LoadScene(index);
        SendMessageToFlutter($"scene_loaded_{index}");
    }
    
    // Load scene by name
    public void LoadSceneByName(string sceneName)
    {
        SceneManager.LoadScene(sceneName);
        SendMessageToFlutter($"scene_loaded_{sceneName}");
    }
    
    // Load scene additively
    public void LoadSceneAdditive(string sceneName)
    {
        SceneManager.LoadScene(sceneName, LoadSceneMode.Additive);
        SendMessageToFlutter($"scene_added_{sceneName}");
    }
    
    // Unload scene
    public void UnloadScene(string sceneName)
    {
        SceneManager.UnloadSceneAsync(sceneName);
        SendMessageToFlutter($"scene_unloaded_{sceneName}");
    }
    
    private void SendMessageToFlutter(string message)
    {
        // Send message back to Flutter
        #if UNITY_ANDROID && !UNITY_EDITOR
        UnityEngine.Object.FindObjectOfType<FlutterUnityIntegration.UnityMessageManager>()
            .SendMessageToFlutter(message);
        #endif
    }
}
```

## 4. Flutter Scene Manager Widget

```dart
class UnitySceneController {
  static void loadScene(int sceneIndex) {
    sendMessageToUnity('FlutterSceneManager', 'LoadScene', sceneIndex.toString());
  }
  
  static void loadSceneByName(String sceneName) {
    sendMessageToUnity('FlutterSceneManager', 'LoadSceneByName', sceneName);
  }
  
  static void loadSceneAdditive(String sceneName) {
    sendMessageToUnity('FlutterSceneManager', 'LoadSceneAdditive', sceneName);
  }
  
  static void unloadScene(String sceneName) {
    sendMessageToUnity('FlutterSceneManager', 'UnloadScene', sceneName);
  }
}
```

## 5. Advanced Scene Management

### Scene Preloading
```dart
// Preload scenes for faster switching
sendMessageToUnity('SceneManager', 'PreloadScene', 'GameScene');
```

### Scene State Management
```dart
class SceneState {
  String currentScene = 'SampleScene';
  List<String> loadedScenes = [];
  
  void updateCurrentScene(String sceneName) {
    currentScene = sceneName;
    // Update UI or navigation
  }
}
```

### Scene-Based Navigation
```dart
class UnitySceneNavigator extends StatefulWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Scene selection buttons
        SceneButton(
          title: 'Menu',
          sceneName: 'MenuScene',
          onTap: () => UnitySceneController.loadSceneByName('MenuScene'),
        ),
        SceneButton(
          title: 'Game',
          sceneName: 'GameScene', 
          onTap: () => UnitySceneController.loadSceneByName('GameScene'),
        ),
        SceneButton(
          title: 'Settings',
          sceneName: 'SettingsScene',
          onTap: () => UnitySceneController.loadSceneByName('SettingsScene'),
        ),
      ],
    );
  }
}
```

## 6. Scene Configuration Methods

### Method 1: Unity Build Settings
1. Open Unity → File → Build Settings
2. Add scenes to "Scenes in Build"
3. Reorder scenes (index 0 = default)
4. Export to Android/iOS

### Method 2: Runtime Scene Registry
```csharp
// In Unity - Dynamic scene registration
public class SceneRegistry : MonoBehaviour
{
    public Dictionary<string, string> sceneMap = new Dictionary<string, string>
    {
        {"menu", "MenuScene"},
        {"game", "GameplayScene"},
        {"settings", "SettingsScene"}
    };
    
    public void LoadSceneByKey(string key)
    {
        if (sceneMap.ContainsKey(key))
        {
            SceneManager.LoadScene(sceneMap[key]);
        }
    }
}
```

### Method 3: Config-Based Loading
```dart
// Scene configuration in Flutter
const Map<String, dynamic> sceneConfig = {
  'scenes': [
    {'name': 'MenuScene', 'index': 0, 'type': 'menu'},
    {'name': 'GameScene', 'index': 1, 'type': 'gameplay'},
    {'name': 'SettingsScene', 'index': 2, 'type': 'ui'},
  ]
};
```

## 7. Best Practices

### Scene Loading Order
1. **Boot Scene**: Loads automatically (Unity Build Settings index 0)
2. **Menu Scene**: Load via Flutter after Unity initialization
3. **Game Scenes**: Load based on user interaction
4. **UI Scenes**: Load additively for overlays

### Performance Tips
- Preload frequently used scenes
- Use additive loading for UI overlays
- Unload unused scenes to free memory
- Implement scene pooling for complex apps

### Error Handling
```dart
void _handleUnityMessage(String message) {
  if (message.startsWith('scene_loaded_')) {
    String sceneName = message.replaceFirst('scene_loaded_', '');
    setState(() {
      _currentScene = sceneName;
      _lastMessage = 'Scene loaded: $sceneName';
    });
  } else if (message.startsWith('scene_error_')) {
    String error = message.replaceFirst('scene_error_', '');
    debugPrint('Scene loading error: $error');
  }
}
```

## 8. Current Project Setup

Your current project uses:
- **Default Scene**: Whatever is set as index 0 in Unity Build Settings
- **Scene Control**: Added buttons in Flutter UI to switch scenes
- **Communication**: `sendMessageToUnity()` for scene commands

To implement full scene management:
1. Add the `FlutterSceneManager.cs` script to your Unity project
2. Configure scenes in Unity Build Settings
3. Use the scene control buttons in your Flutter app
4. Handle scene change messages in `_handleUnityMessage()` 