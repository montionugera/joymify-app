import 'package:flutter/material.dart';
import 'package:flutter_embed_unity/flutter_embed_unity.dart';
import 'dart:async';

/// Global function to send messages to Unity with error handling
void sendMessageToUnity(
  String gameObject,
  String methodName, [
  String? message,
]) {
  try {
    sendToUnity(gameObject, methodName, message ?? '');
  } catch (e) {
    debugPrint('Error sending message to Unity: $e');
  }
}

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Joymify App - Unity Integration',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const UnityDemoScreen(),
    );
  }
}

class UnityDemoScreen extends StatefulWidget {
  const UnityDemoScreen({super.key});

  @override
  State<UnityDemoScreen> createState() => _UnityDemoScreenState();
}

class _UnityDemoScreenState extends State<UnityDemoScreen> {
  String _lastMessage = 'No messages yet';
  bool _unityLoaded = false;
  String _errorMessage = '';
  bool _showUnity = false;
  Timer? _initTimer;

  @override
  void initState() {
    super.initState();
    _initUnity();
  }

  @override
  void dispose() {
    _initTimer?.cancel();
    // Force Unity cleanup
    try {
      debugPrint('Disposing Unity view...');
    } catch (e) {
      debugPrint('Error disposing Unity: $e');
    }
    super.dispose();
  }

  void _initUnity() {
    // Reset state first
    setState(() {
      _unityLoaded = false;
      _lastMessage = 'Initializing Unity...';
      _errorMessage = '';
      _showUnity = false;
    });

    // Delay Unity initialization to avoid crashes
    _initTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _showUnity = true;
        });
      }
    });
  }

  void _handleUnityMessage(String message) {
    setState(() {
      _lastMessage = message;
      if (message == 'scene_loaded' || message.contains('loaded')) {
        _unityLoaded = true;
      }
      if (message.startsWith('error:')) {
        _errorMessage = message.substring(6);
      }
    });
    print('Unity Message: $message');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🎮 Joymify App - Unity Integration'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Stack(
        children: [
          // Unity Widget (fullscreen) - Force recreate with key
          if (_showUnity)
            EmbedUnity(
              key: ValueKey('unity_${DateTime.now().millisecondsSinceEpoch}'),
              onMessageFromUnity: _handleUnityMessage,
            )
          else
            const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Loading Unity...'),
                ],
              ),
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
                      'Unity Status: ${_unityLoaded ? "✅ Loaded" : "⏳ Loading..."}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text('Last Message: $_lastMessage'),
                    if (_errorMessage.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Error: $_errorMessage',
                          style: const TextStyle(color: Colors.pinkAccent),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton(
                          onPressed:
                              _unityLoaded
                                  ? () {
                                    sendMessageToUnity(
                                      'Cube',
                                      'ChangeColor',
                                      'red',
                                    );
                                  }
                                  : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                          ),
                          child: const Text(
                            'Red',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        ElevatedButton(
                          onPressed:
                              _unityLoaded
                                  ? () {
                                    sendMessageToUnity(
                                      'Cube',
                                      'ChangeColor',
                                      'green',
                                    );
                                  }
                                  : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                          ),
                          child: const Text(
                            'Green',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        ElevatedButton(
                          onPressed:
                              _unityLoaded
                                  ? () {
                                    sendMessageToUnity(
                                      'Cube',
                                      'ChangeColor',
                                      'blue',
                                    );
                                  }
                                  : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                          ),
                          child: const Text(
                            'Blue',
                            style: TextStyle(color: Colors.white),
                          ),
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
