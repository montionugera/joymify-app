# Flutter Unity POC - Quick Start Guide

## Prerequisites Setup (30 minutes)

### 1. Install Unity 6000.0
```bash
# Unity 6000.0 (Required for optimal flutter_embed_unity compatibility)
# Download from: https://unity.com/releases/editor/whats-new/6000.0
# Check Unity Hub for direct download link
```

### 2. Update Flutter Project
```yaml
# pubspec.yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  flutter_embed_unity: ^1.3.1  # Add this line
```

Run: `flutter pub get`

## Step 1: Create Unity Project (45 minutes)

### 1.1 Project Structure
```bash
# In your Flutter project root, create:
mkdir -p unity/poc-project
cd unity/poc-project
```

### 1.2 Unity Project Setup
1. Open Unity Hub
2. Create new project → **3D (URP) Core** template
3. Name: `poc-project`
4. Location: `your-flutter-project/unity/poc-project`

### 1.3 Download Unity Package
1. Go to: https://github.com/learntoflutter/flutter_embed_unity/releases
2. Download: `flutter_embed_unity_6000.unitypackage` (for Unity 6000 compatibility)
3. In Unity: **Assets → Import Package → Custom Package**
4. Import all files (required for flutter_embed_unity to work)

### 1.4 Basic Scene Setup
```csharp
// Create a new script: Assets/Scripts/CubeController.cs
using UnityEngine;
using System.Globalization;

public class CubeController : MonoBehaviour
{
    private float rotationSpeed = 0f;
    private Renderer cubeRenderer;
    
    void Start()
    {
        cubeRenderer = GetComponent<Renderer>();
    }
    
    void Update()
    {
        transform.Rotate(0, rotationSpeed * Time.deltaTime, 0);
    }
    
    // Called from Flutter
    public void SetRotationSpeed(string speed)
    {
        rotationSpeed = float.Parse(speed, CultureInfo.InvariantCulture);
        SendToFlutter.Send($"rotation_speed_set:{speed}");
    }
    
    // Called from Flutter  
    public void ChangeColor(string colorName)
    {
        Color color = Color.white;
        switch(colorName.ToLower())
        {
            case "red": color = Color.red; break;
            case "green": color = Color.green; break;
            case "blue": color = Color.blue; break;
        }
        cubeRenderer.material.color = color;
        SendToFlutter.Send($"color_changed:{colorName}");
    }
    
    void OnMouseDown()
    {
        SendToFlutter.Send("cube_touched");
    }
}
```

### 1.5 Scene Setup
1. Create a **Cube** in the scene (GameObject → 3D Object → Cube)
2. Attach `CubeController` script to the Cube
3. Add a **Collider** component if not present
4. Position camera to view the cube
5. Save scene as `MainScene`

### 1.6 Unity Player Settings
1. **File → Build Settings → Player Settings**
2. **Other Settings:**
   - Scripting Backend: **IL2CPP**
   - Target Architectures: **ARMv7 + ARM64** (Android)
   - Target SDK: **Device SDK** (iOS)
   - API Compatibility Level: **.NET Standard 2.1**

## Step 2: Export Unity Project (15 minutes)

### 2.1 Export for Android
1. **File → Build Settings** → Select **Android**
2. Click **Switch Platform**
3. **Flutter → Export Android (Debug)**
4. Select folder: `your-flutter-project/android/unityLibrary`
5. Wait for export completion

### 2.2 Export for iOS (if needed)
1. **File → Build Settings** → Select **iOS**
2. Click **Switch Platform**  
3. **Flutter → Export iOS (Debug)**
4. Select folder: `your-flutter-project/ios/unityLibrary`

## Step 3: Configure Flutter App (30 minutes)

### 3.1 Update pubspec.yaml
```yaml
name: flutter_unity_view
description: "Flutter Unity POC"
publish_to: 'none'

version: 1.0.0+1

environment:
  sdk: ^3.7.0

dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  flutter_embed_unity: ^1.3.1

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0

flutter:
  uses-material-design: true
```

### 3.2 Create Unity Demo Screen
```dart
// lib/unity_demo_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_embed_unity/flutter_embed_unity.dart';

class UnityDemoScreen extends StatefulWidget {
  const UnityDemoScreen({super.key});

  @override
  State<UnityDemoScreen> createState() => _UnityDemoScreenState();
}

class _UnityDemoScreenState extends State<UnityDemoScreen> {
  String _lastMessage = 'No messages yet';
  double _rotationSpeed = 0.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter Unity POC'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Unity Widget (fullscreen)
          EmbedUnity(
            onMessageFromUnity: (String message) {
              setState(() {
                _lastMessage = message;
              });
              print('Unity Message: $message');
            },
          ),
          
          // Flutter UI Overlay
          Positioned(
            bottom: 50,
            left: 20,
            right: 20,
            child: Card(
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Last Message: $_lastMessage',
                      style: const TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    
                    // Rotation Speed Slider
                    Row(
                      children: [
                        const Text('Rotation: '),
                        Expanded(
                          child: Slider(
                            value: _rotationSpeed,
                            min: 0,
                            max: 100,
                            onChanged: (value) {
                              setState(() => _rotationSpeed = value);
                              sendToUnity('Cube', 'SetRotationSpeed', value.toString());
                            },
                          ),
                        ),
                        Text(_rotationSpeed.toStringAsFixed(0)),
                      ],
                    ),
                    
                    // Color Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton(
                          onPressed: () => sendToUnity('Cube', 'ChangeColor', 'red'),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                          child: const Text('Red', style: TextStyle(color: Colors.white)),
                        ),
                        ElevatedButton(
                          onPressed: () => sendToUnity('Cube', 'ChangeColor', 'green'),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                          child: const Text('Green', style: TextStyle(color: Colors.white)),
                        ),
                        ElevatedButton(
                          onPressed: () => sendToUnity('Cube', 'ChangeColor', 'blue'),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                          child: const Text('Blue', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```

### 3.3 Update main.dart
```dart
// lib/main.dart
import 'package:flutter/material.dart';
import 'unity_demo_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Unity POC',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter Unity POC'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.gamepad,
              size: 100,
              color: Colors.deepPurple,
            ),
            const SizedBox(height: 20),
            const Text(
              'Flutter Unity Integration POC',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 40),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const UnityDemoScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.play_arrow),
              label: const Text('Launch Unity Demo'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

## Step 4: Platform Configuration (20 minutes)

### 4.1 Android Setup

**Architecture Support**: This configuration supports both ARMv7 and ARM64 architectures for maximum device compatibility. If you only need to support newer devices, you can use just `'arm64-v8a'`.
Update `android/app/build.gradle`:
```gradle
android {
    compileSdkVersion 34
    ndkVersion "27.2.12479018"  // Unity 6000.0 compatible NDK

    defaultConfig {
        applicationId "com.example.flutter_unity_view"
        minSdkVersion 23  // Minimum for Unity 6000.0
        targetSdkVersion 34
        versionCode 1
        versionName "1.0"
        
        ndk {
            abiFilters 'armeabi-v7a', 'arm64-v8a'  // Support both architectures for maximum compatibility
        }
    }
}

dependencies {
    implementation "org.jetbrains.kotlin:kotlin-stdlib-jdk7:$kotlin_version"
    implementation project(':unityLibrary')  // Add this line
}
```

Update `android/settings.gradle`:
```gradle
include ':app'
include ':unityLibrary'  // Add this line

def localPropertiesFile = new File(rootProject.projectDir, "local.properties")
def properties = new Properties()

assert localPropertiesFile.exists()
localPropertiesFile.withReader("UTF-8") { reader -> properties.load(reader) }

def flutterSdkPath = properties.getProperty("flutter.sdk")
assert flutterSdkPath != null, "flutter.sdk not set in local.properties"
apply from: "$flutterSdkPath/packages/flutter_tools/gradle/app_plugin_loader.gradle"
```

Update `android/build.gradle`:
```gradle
allprojects {
    repositories {
        google()
        mavenCentral()
        flatDir {                                    // Add this block
            dirs "${project(':unityLibrary').projectDir}/libs"
        }
    }
}
```

## Step 5: Test the POC (10 minutes)

### 5.1 Run on Android Device
```bash
flutter run
```

### 5.2 Test Features
1. **Navigation**: Tap "Launch Unity Demo" button
2. **Unity Scene**: Verify cube appears and rotates
3. **Flutter → Unity**: 
   - Use rotation slider
   - Tap color buttons
4. **Unity → Flutter**: 
   - Touch the cube in Unity
   - Watch messages appear in Flutter UI

### 5.3 Expected Results
- ✅ Unity scene loads in Flutter
- ✅ Cube responds to Flutter controls
- ✅ Touch events in Unity trigger Flutter UI updates
- ✅ Smooth performance (30+ FPS)

## Troubleshooting

### Common Issues

**Unity Export Fails:**
```bash
# Ensure Unity packages are imported
# Check Unity console for errors
# Verify folder permissions
```

**Android Build Fails:**
```bash
# Check NDK version matches Unity 6000.0 requirements (27.2.12479018)
# Verify minSdkVersion is 23+
# Ensure unityLibrary folder exists
```

**Unity Scene Not Loading:**
```bash
# Check that scene is added to Build Settings
# Verify EmbedUnity widget is properly configured
# Check Flutter console for errors
```

**Communication Not Working:**
```bash
# Verify GameObject name matches sendToUnity calls
# Check that Unity script methods are public
# Ensure SendToFlutter is called correctly
```

## Next Steps

After completing this quick start:

1. **Explore Advanced Features**:
   - Multiple scenes
   - Complex animations
   - AR integration

2. **Performance Optimization**:
   - Profile memory usage
   - Optimize Unity assets
   - Configure quality settings

3. **Production Preparation**:
   - Add error handling
   - Implement proper lifecycle management
   - Create release builds

## Resources

- **flutter_embed_unity Documentation**: https://pub.dev/packages/flutter_embed_unity
- **Unity Packages**: https://github.com/learntoflutter/flutter_embed_unity/releases
- **Flutter Unity Examples**: Check the package example folder
- **Community Support**: https://github.com/learntoflutter/flutter_embed_unity/issues

---

**Estimated Completion Time: 2-3 hours**

This guide will get you a working Flutter Unity POC that demonstrates:
- ✅ Unity embedded in Flutter
- ✅ Bi-directional communication
- ✅ Interactive 3D content
- ✅ Platform compatibility 