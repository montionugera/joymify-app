# Flutter Unity 6000 Integration

A working proof of concept demonstrating Unity 6000 integration within a Flutter application using the `flutter_embed_unity` package.

## Project Overview

This project demonstrates:
- Unity 6000 scene embedded as a Flutter widget
- Bi-directional communication between Flutter and Unity
- Interactive 3D cube with color-changing functionality
- Full platform compatibility (Android/iOS) with documented solutions

## Prerequisites

- Flutter 3.22.x or later
- Unity 6000.0
- Android SDK 34
- NDK 27.2.12479018 (required for Unity 6000.0)
- iOS 13.0+ (for iOS builds)
- Xcode 14+ (for iOS builds)

## Quick Setup

1. **Clone and setup Flutter**
   ```bash
   git clone https://github.com/yourusername/flutter-unity-view-6000.git
   cd flutter-unity-view-6000
   flutter pub get
   ```

2. **iOS setup**
   ```bash
   cd ios
   pod install
   cd ..
   ```

## Flutter Unity Integration (Unity 6000) - Working Setup

### ✅ Android Build - Successfully Configured

This Flutter project integrates Unity 6000 with proper Android build configuration.

### Key Fixes Applied:

#### 1. Java Version Compatibility
- **Issue**: Unity 6000 requires Java 17, but Flutter defaults to Java 11
- **Solution**: Updated both `android/app/build.gradle.kts` and `android/unityLibrary/build.gradle`
```kotlin
compileOptions {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}
```

#### 2. Mobile Notifications Module
- **Issue**: Unity export included mobile notifications dependency
- **Solution**: Added to `android/settings.gradle.kts`
```kotlin
include(":unityLibrary:mobilenotifications.androidlib")
```

#### 3. Build Configuration
- **Unity Library**: Properly configured with all dependencies
- **IL2CPP Compilation**: Successfully compiles 618 items
- **NDK Libraries**: Built for arm64-v8a architecture

### Build Results:
- ✅ APK builds successfully in ~207 seconds
- ✅ Unity IL2CPP compilation completed
- ✅ All native libraries properly linked

### Usage:
```bash
# Clean and build
flutter clean
flutter build apk --debug

# Run on Android device/emulator
flutter run --device-id emulator-5554
```

### Dependencies:
- Unity 6000 with Android build support
- Flutter 3.24.0+
- Android SDK 34+
- NDK 27.2.12479018
- Java 17

### Files Modified:
- `android/app/build.gradle.kts` - Java 17 compatibility
- `android/settings.gradle.kts` - Mobile notifications module
- `android/unityLibrary/build.gradle` - Unity library configuration

### Next Steps:
- [ ] Test Unity-Flutter communication
- [ ] Configure iOS build (similar Java version issues expected)
- [ ] Add production build configuration

## Building for iOS

### Unity Player Settings (Critical)
Before building, configure Unity Player Settings:

1. **Player Settings > Rendering**
   - ✅ Disable "Multithreaded Rendering" (prevents IL2CPP hangs)

2. **Player Settings > Publishing Settings**
   - ✅ Disable "Run In Background" (prevents Metal GPU errors)

3. **Export Unity iOS build**
   - Use IL2CPP scripting backend
   - Target iOS 13.0+

### iOS Build Process

1. **Generate Flutter files**
   ```bash
   flutter pub get
   cd ios && pod install && cd ..
   ```

2. **Open in Xcode**
   ```bash
   open ios/Runner.xcworkspace
   ```

3. **Xcode Configuration**
   - Product > Scheme > Edit Scheme
   - Run > Diagnostics > Uncheck "Thread Performance Checker"
   - Set deployment target to iOS 13.0+

4. **Build and run from Xcode**

## Key Solutions Implemented

### 1. Dependency Fix
**Problem**: Wrong Unity 6000 package version
**Solution**: Updated to `flutter_embed_unity_6000_0_android: ^1.2.1-beta.1`

### 2. iOS Crash Fix
**Problem**: IL2CPP initialization hangs with thread priority inversion
**Solution**: 
- Disabled Unity "Multithreaded Rendering"
- Disabled Xcode "Thread Performance Checker"

### 3. Unity Wrapper Implementation
**Problem**: Race conditions in Unity initialization
**Solution**: Created `lib/unity_wrapper.dart` with:
- 2-second delayed initialization
- Proper lifecycle management
- Global message handling

### 4. Metal GPU Warnings
**Problem**: kIOGPUCommandBufferCallbackErrorBackgroundExecutionNotPermitted
**Solution**: Disabled Unity "Run In Background" setting

## Project Structure

```
flutter-unity-view-6000/
├── android/
│   └── unityLibrary/         # Unity Android export
├── ios/
│   └── unityLibrary/         # Unity iOS export
├── lib/
│   ├── main.dart             # Flutter app with Unity integration
│   └── unity_wrapper.dart    # Custom Unity lifecycle wrapper
├── POC_PLAN.md               # Complete troubleshooting guide
└── QUICK_START_GUIDE.md      # Unity setup instructions
```

## Interactive Features

- **Red Button**: Changes Unity cube to red
- **Blue Button**: Changes Unity cube to blue
- **Green Button**: Changes Unity cube to green
- **Reset Button**: Returns cube to original white color

All interactions use bi-directional Flutter ↔ Unity communication.

## Verified Platforms

- ✅ **iOS**: iPhone device, iOS 13.0+, stable performance
- ✅ **Android**: API 23+, NDK 27.2.12479018

## Development Workflow

### Hot Reload vs Hot Restart

When developing with Unity integration:

- **Hot Reload (r)** - Does NOT properly refresh Unity views. The Unity view will remain in its previous state.
- **Hot Restart (R)** - RECOMMENDED. Completely rebuilds the app and properly reinitializes Unity.

Always use Hot Restart when making changes that affect Unity integration.

## Troubleshooting

### iOS Build Issues
- **IL2CPP hangs**: Disable Unity Multithreaded Rendering
- **Thread warnings**: Disable Xcode Thread Performance Checker
- **Missing files**: Run `flutter pub get && pod install`

### Android Build Issues
- **Wrong NDK**: Ensure NDK 27.2.12479018 is installed
- **Package conflicts**: Use exact version `^1.2.1-beta.1`

See [POC_PLAN.md](./POC_PLAN.md) Phase 8 for complete troubleshooting guide.

## Resources

- [flutter_embed_unity package](https://pub.dev/packages/flutter_embed_unity)
- [Unity 6000 iOS Requirements](https://docs.unity3d.com/6000.0/Documentation/Manual/ios-requirements-and-compatibility.html)
- [Flutter Platform Integration](https://docs.flutter.dev/platform-integration)
