# How Flutter-Unity Scripts Work

## 🔄 Communication Flow

### **1. Flutter → Unity Message Flow**
```
Flutter App → Unity Engine → Unity Script → Action → Response → Flutter App
```

### **2. Complete Message Lifecycle**
```
[Flutter Button Press] 
       ↓
[sendMessageToUnity('FlutterSceneManager', 'LoadScene', '1')]
       ↓
[Unity receives message]
       ↓
[FlutterSceneManager.LoadScene('1') called]
       ↓
[Unity loads Scene 1]
       ↓
[SendMessageToFlutter('scene_loaded_1')]
       ↓
[Flutter receives confirmation]
```

## 🎯 Script Breakdown

### **Flutter Side: `lib/main.dart`**

#### **Sending Messages to Unity:**
```dart
// This function sends commands to Unity
void sendMessageToUnity(String gameObject, String methodName, String message) {
  unityWidgetController.postMessage(
    gameObject,    // Which Unity GameObject to target
    methodName,    // Which method to call on that GameObject
    message,       // What data to send
  );
}

// Example usage:
sendMessageToUnity('FlutterSceneManager', 'LoadScene', '1');
//                 ↑                     ↑            ↑
//                 Unity GameObject      Method       Parameter
```

#### **Receiving Messages from Unity:**
```dart
// This function handles responses from Unity
void _handleUnityMessage(String message) {
  print('Unity says: $message');
  
  if (message.startsWith('scene_loaded_')) {
    // Unity successfully loaded a scene
    String sceneInfo = message.replace('scene_loaded_', '');
    // Update Flutter UI accordingly
  }
}
```

### **Unity Side: C# Scripts**

#### **A. `FlutterSceneManager.cs` - Scene Control**

```csharp
public class FlutterSceneManager : MonoBehaviour
{
    // 🎯 This method is called when Flutter sends a message
    public void LoadScene(string sceneIndex)
    {
        // 1. Convert string to number
        int index = int.Parse(sceneIndex);
        
        // 2. Load the Unity scene
        SceneManager.LoadScene(index);
        
        // 3. Send confirmation back to Flutter
        SendMessageToFlutter($"scene_loaded_{index}");
    }
    
    // 📤 This sends messages back to Flutter
    private void SendMessageToFlutter(string message)
    {
        #if UNITY_ANDROID && !UNITY_EDITOR
        UnityEngine.Object.FindObjectOfType<FlutterUnityIntegration.UnityMessageManager>()
            .SendMessageToFlutter(message);
        #endif
    }
}
```

#### **B. `FlutterCommunicator.cs` - Message Hub**

```csharp
public class FlutterCommunicator : MonoBehaviour
{
    // 🎯 Central message handler - receives ALL messages from Flutter
    public void OnFlutterMessage(string message)
    {
        Debug.Log($"Message from Flutter: {message}");
        
        // Route messages to appropriate handlers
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
        // Process button press and send response
        SendMessageToFlutter($"button_received_{message}");
    }
}
```

#### **C. `TestGameObject.cs` - Interactive Objects**

```csharp
public class TestGameObject : MonoBehaviour
{
    void OnMouseDown()
    {
        // When Unity object is clicked, tell Flutter
        FlutterCommunicator.Instance?.SendMessageToFlutter($"object_clicked_{gameObject.name}");
    }
    
    void Update()
    {
        // Animate the object (rotate)
        transform.Rotate(0, 50 * Time.deltaTime, 0);
    }
}
```

## 🎮 Real-World Example

### **Scenario**: User presses "Load Scene 1" in Flutter

#### **Step 1: Flutter Button Press**
```dart
ElevatedButton(
  onPressed: () => sendMessageToUnity('FlutterSceneManager', 'LoadScene', '1'),
  child: Text('Load Scene 1'),
)
```

#### **Step 2: Unity Receives Message**
```csharp
// Unity automatically calls this method:
FlutterSceneManager.LoadScene("1")
```

#### **Step 3: Unity Loads Scene**
```csharp
public void LoadScene(string sceneIndex)
{
    int index = int.Parse(sceneIndex);        // "1" → 1
    SceneManager.LoadScene(index);            // Load scene at index 1
    SendMessageToFlutter($"scene_loaded_{index}"); // Tell Flutter it worked
}
```

#### **Step 4: Flutter Gets Confirmation**
```dart
void _handleUnityMessage(String message) {
    if (message == "scene_loaded_1") {
        print("✅ Scene 1 loaded successfully!");
        // Update UI, show success message, etc.
    }
}
```

## 🔧 Script Setup in Unity

### **GameObject Structure**
```
Scene Hierarchy:
├── FlutterManager (Empty GameObject)
│   ├── FlutterSceneManager.cs (Component)
│   └── FlutterCommunicator.cs (Component)
├── TestCube (Cube GameObject)
│   └── TestGameObject.cs (Component)
└── Main Camera
```

### **Script Connections**
```
Flutter App
    ↕ (messages)
UnityMessageManager (Built-in)
    ↕ (method calls)
FlutterCommunicator (Your script)
    ↕ (internal routing)
FlutterSceneManager (Your script)
    ↕ (scene actions)
Unity Scene System
```

## 🎯 Message Types

### **Flutter → Unity**
```dart
// Scene management
sendMessageToUnity('FlutterSceneManager', 'LoadScene', '0');
sendMessageToUnity('FlutterSceneManager', 'LoadSceneByName', 'MenuScene');

// Custom interactions
sendMessageToUnity('FlutterCommunicator', 'OnFlutterMessage', 'button_pressed_start');
sendMessageToUnity('TestGameObject', 'ChangeColor', 'red');
```

### **Unity → Flutter**
```csharp
// Scene confirmations
SendMessageToFlutter("scene_loaded_1");
SendMessageToFlutter("scene_loaded_MenuScene");

// Object interactions
SendMessageToFlutter("object_clicked_Cube");
SendMessageToFlutter("game_over_score_150");
```

## 🚨 Common Issues

### **1. Script Not Found**
```
Error: FlutterSceneManager not found
Fix: Ensure script is attached to GameObject in scene
```

### **2. Method Not Called**
```
Error: LoadScene method not called
Fix: Check method name spelling and parameters
```

### **3. Messages Not Received**
```
Error: No response from Unity
Fix: Verify SendMessageToFlutter is called correctly
```

## 🎮 Testing the Scripts

### **In Unity Editor**
1. Add Debug.Log statements to see message flow
2. Test methods manually in Inspector
3. Check Console for errors

### **In Flutter App**
1. Use print statements to log messages
2. Check button functionality
3. Verify Unity responses

**The scripts create a two-way communication bridge between Flutter and Unity, allowing full control of Unity scenes from Flutter UI!** 