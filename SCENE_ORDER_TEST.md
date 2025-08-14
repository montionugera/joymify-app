# Scene Order Test Guide

## 🎯 Goal: Prove Which Scene Loads First

Test that Unity always loads the scene at **index 0** first, regardless of scene name.

## 🔧 Test Steps

### **Step 1: Current Scene Order**
Check your current Unity Build Settings:
```
File → Build Settings → Scenes In Build:
[✓] [0] SampleScene     ← Currently first (red cube)
[✓] [1] MenuScene       ← Second (blue sphere)  
[✓] [2] GameScene       ← Third (green capsule)
```

### **Step 2: Change Scene Order**
1. **Drag MenuScene to top** (make it index 0)
2. **New order should be:**
```
[✓] [0] MenuScene       ← Now first (blue sphere)
[✓] [1] SampleScene     ← Now second (red cube)
[✓] [2] GameScene       ← Still third (green capsule)
```

### **Step 3: Re-Export Unity**
1. **Export Project: ✓ ON**
2. **Export to: `android/unityLibrary`**
3. **Click "Export"** (overwrite existing)

### **Step 4: Build Flutter App**
```bash
flutter clean
rm -rf android/build android/app/build android/unityLibrary/build
flutter build apk --debug
```

### **Step 5: Run and Observe**
```bash
flutter run --device-id emulator-5554
```

## 🔍 What to Look For

### **Expected Result:**
- **Unity view should show BLUE SPHERE** (MenuScene)
- **NOT red cube** (SampleScene)
- This proves index 0 loads first, not scene name

### **Visual Confirmation:**
```
Before Change: Red Cube loads first (SampleScene at index 0)
After Change:  Blue Sphere loads first (MenuScene at index 0)
```

### **Console Messages:**
```
Flutter console should show:
"Unity says: unity_ready_MenuScene"
NOT "unity_ready_SampleScene"
```

## 📊 Test Results

### **Test 1: Original Order**
- Scene 0: SampleScene → ✅ Red Cube loads
- First scene: ________________

### **Test 2: Changed Order**  
- Scene 0: MenuScene → ✅ Blue Sphere loads
- First scene: ________________

## ✅ Conclusion

If blue sphere loads after changing MenuScene to index 0, this proves:
1. **Unity loads scene at index 0** (not by name)
2. **Scene order in Build Settings matters**
3. **FlutterManager should go in scene at index 0**

## 🔄 Reset After Testing

After testing, change back to original order:
```
[✓] [0] SampleScene     ← Put back to index 0
[✓] [1] MenuScene       
[✓] [2] GameScene       
```

Then add FlutterManager to SampleScene (index 0). 