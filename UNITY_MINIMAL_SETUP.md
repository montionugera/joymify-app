# Unity Minimal Setup - Scene Options

## 🎯 Scene Requirements Explained

### **Option 1: Single Scene Setup (Minimal)**
If you only want to test basic Unity-Flutter integration:

#### **What You Need:**
- **1 Scene**: `SampleScene` (already exists)
- **1 Script**: `FlutterCommunicator.cs` (for basic communication)

#### **Setup:**
1. Open Unity → `SampleScene`
2. Add `FlutterCommunicator.cs` to handle Flutter messages
3. Add a simple GameObject (Cube) that changes color when clicked
4. Export to `android/unityLibrary`

#### **Flutter Result:**
- Unity view shows one scene
- Can send/receive messages
- Basic integration confirmed

---

### **Option 2: Multi-Scene Setup (Recommended)**
For full scene management testing:

#### **Why Multiple Scenes?**
- **Visual Proof**: See that scene switching actually works
- **Flutter UI Testing**: Your Flutter app has scene buttons - they need scenes to switch to
- **Development Ready**: Foundation for building actual game content

#### **What Each Scene Does:**
- **SampleScene** (Red Cube) → Default scene, loads automatically
- **MenuScene** (Blue Sphere) → Tests "Load Scene 1" button
- **GameScene** (Green Capsule) → Tests "Load Scene 2" button

---

### **Option 3: Your Own Content**
Replace test scenes with your actual game content:

#### **Example: Game Application**
```
Unity Scenes:
├── MainMenu.unity     → Game main menu
├── GamePlay.unity     → Actual game content  
├── Settings.unity     → Game settings
└── Credits.unity      → Game credits
```

#### **Flutter Integration:**
```dart
// Your custom scene buttons
ElevatedButton(
  onPressed: () => sendMessageToUnity('FlutterSceneManager', 'LoadSceneByName', 'GamePlay'),
  child: Text('Start Game'),
),
ElevatedButton(
  onPressed: () => sendMessageToUnity('FlutterSceneManager', 'LoadSceneByName', 'Settings'),
  child: Text('Settings'),
),
```

---

## 🤔 Do You Actually Need Multiple Scenes?

### **Answer: Depends on Your Goal**

#### **Just Testing Integration?**
- **Use Option 1**: Single scene with basic communication
- **Remove scene buttons** from Flutter app
- **Focus on**: Message passing, Unity rendering

#### **Building Real App?**
- **Use Option 3**: Your actual game scenes
- **Skip test scenes**: Go straight to your content
- **Keep scene management**: You'll need it for navigation

#### **Want Full Demo?**
- **Use Option 2**: Multi-scene test setup
- **Great for**: Learning, testing, showing others

---

## 🎮 Practical Example: Single Scene Setup

### **Unity Setup (Minimal):**
```csharp
// Assets/Scripts/SimpleFlutterHandler.cs
using UnityEngine;

public class SimpleFlutterHandler : MonoBehaviour
{
    public GameObject testCube;
    
    void Start()
    {
        // Create a simple cube
        testCube = GameObject.CreatePrimitive(PrimitiveType.Cube);
        testCube.transform.position = Vector3.zero;
    }
    
    // Handle messages from Flutter
    public void OnFlutterMessage(string message)
    {
        if (message == "change_color")
        {
            // Change cube color
            testCube.GetComponent<Renderer>().material.color = Random.ColorHSV();
            
            // Send response back to Flutter
            SendMessageToFlutter("color_changed");
        }
    }
    
    private void SendMessageToFlutter(string message)
    {
        #if UNITY_ANDROID && !UNITY_EDITOR
        UnityEngine.Object.FindObjectOfType<FlutterUnityIntegration.UnityMessageManager>()
            .SendMessageToFlutter(message);
        #endif
    }
}
```

### **Flutter Setup (Minimal):**
```dart
// Single button instead of scene management
ElevatedButton(
  onPressed: () => sendMessageToUnity('SimpleFlutterHandler', 'OnFlutterMessage', 'change_color'),
  child: Text('Change Unity Cube Color'),
),
```

---

## 🎯 Recommendation

**For your current setup**: Keep the multi-scene approach because:
1. Your Flutter app already has scene management UI
2. It demonstrates full integration capability
3. Easy to replace test scenes with real content later
4. Shows the complete Flutter ↔ Unity communication loop

**Bottom Line**: The scenes are **proof of concept** - once you confirm everything works, replace them with your actual game content! 