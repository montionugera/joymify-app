# Joymify App - Flutter Unity 6000 Integration

A working proof of concept demonstrating Unity 6000 integration within a Flutter application using the `flutter_embed_unity` package.

[![Flutter](https://img.shields.io/badge/Flutter-3.24.0+-blue.svg)](https://flutter.dev/)
[![Unity](https://img.shields.io/badge/Unity-6000.0+-black.svg)](https://unity.com/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

## 🎯 Project Overview

This project demonstrates:
- ✅ Unity 6000 scene embedded as a Flutter widget
- ✅ Bi-directional communication between Flutter and Unity
- ✅ Interactive 3D cube with color-changing functionality
- ✅ Full platform compatibility (Android/iOS) with documented solutions
- ✅ Cursor IDE rules for consistent development

## 🚀 Quick Start

### Prerequisites

- Flutter 3.22.x or later
- Unity 6000.0
- Android SDK 34
- NDK 27.2.12479018 (required for Unity 6000.0)
- iOS 13.0+ (for iOS builds)
- Xcode 14+ (for iOS builds)

### Setup

1. **Clone the repository**
   ```bash
   git clone https://github.com/montionugera/joymify-app.git
   cd joymify-app
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **iOS setup** (if building for iOS)
   ```bash
   cd ios
   pod install
   cd ..
   ```

4. **Run the app**
   ```bash
   # Android
   flutter run --device-id emulator-5554
   
   # iOS
   flutter run
   ```

## 🏗️ Architecture

### Project Structure
```
joymify-app/
├── lib/                    # Flutter source code
│   └── main.dart          # App entry point
├── android/               # Android platform code
├── ios/                   # iOS platform code
├── .cursor/rules/         # Cursor IDE rules
│   ├── flutter-unity.mdc  # Unity integration rules
│   ├── git-workflow.mdc   # Git workflow rules
│   ├── planning.mdc       # Project planning rules
│   └── code-quality.mdc   # Code quality standards
└── docs/                  # Documentation
```

### Unity Integration
- Unity scenes embedded as Flutter widgets
- Bi-directional message passing
- Platform-specific configurations
- Lifecycle management

## 🔧 Development

### Build Commands
```bash
# Android Debug
flutter build apk --debug

# Android Release
flutter build apk --release

# iOS Debug
flutter build ios --debug

# iOS Release
flutter build ios --release
```

### Key Dependencies
- `flutter_embed_unity: ^1.3.1`
- `flutter_embed_unity_6000_0_android: ^1.2.1-beta.1`
- `flutter_lints: ^5.0.0`

## 📱 Platform Support

### ✅ Android
- **Status**: Fully working
- **Requirements**: Java 17, Android SDK 34, NDK 27.2.12479018
- **Build Time**: ~207 seconds
- **Issues Fixed**: Java version compatibility, mobile notifications module

### ⏳ iOS
- **Status**: In progress
- **Requirements**: Xcode 14+, iOS 13.0+
- **Known Issues**: Similar Java version compatibility expected

### ⏳ Web
- **Status**: Planned
- **Requirements**: WebGL support

## 🛠️ Configuration

### Android Configuration
Key fixes applied for Unity 6000 compatibility:

1. **Java Version Compatibility**
   ```kotlin
   compileOptions {
       sourceCompatibility = JavaVersion.VERSION_17
       targetCompatibility = JavaVersion.VERSION_17
   }
   ```

2. **Mobile Notifications Module**
   ```kotlin
   include(":unityLibrary:mobilenotifications.androidlib")
   ```

### Unity Configuration
- IL2CPP compilation enabled
- Platform-specific build settings
- Proper asset management

## 🧪 Testing

### Unity-Flutter Communication
- Test message passing between platforms
- Verify scene loading/unloading
- Validate widget lifecycle management

### Build Validation
- Test on target devices
- Validate platform-specific configurations
- Performance profiling

## 📚 Documentation

- [Quick Start Guide](QUICK_START_GUIDE.md)
- [Unity Setup Checklist](UNITY_SETUP_CHECKLIST.md)
- [Unity Scene Management](UNITY_SCENE_MANAGEMENT.md)
- [Unity Minimal Setup](UNITY_MINIMAL_SETUP.md)
- [Script Workflow Explained](SCRIPT_WORKFLOW_EXPLAINED.md)
- [Scene Order Test](SCENE_ORDER_TEST.md)
- [POC Plan](POC_PLAN.md)

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'feat: add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Development Rules
- Follow the Cursor rules in `.cursor/rules/`
- Use trunk-based development
- Squash and merge PRs only
- Test on both Android and iOS

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- [flutter_embed_unity](https://pub.dev/packages/flutter_embed_unity) package
- Unity 6000 documentation and community
- Flutter team for excellent cross-platform framework

## 📞 Support

- **Issues**: [GitHub Issues](https://github.com/montionugera/joymify-app/issues)
- **Discussions**: [GitHub Discussions](https://github.com/montionugera/joymify-app/discussions)
- **Wiki**: [Project Wiki](https://github.com/montionugera/joymify-app/wiki)

---

**Made with ❤️ using Flutter and Unity 6000**
