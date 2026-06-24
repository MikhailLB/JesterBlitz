import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'screens/loading_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.edgeToEdge,
  );
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: JBColors.bgDeep,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const JesterBlitzApp());
}

class JesterBlitzApp extends StatelessWidget {
  const JesterBlitzApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Jester Blitz',
      debugShowCheckedModeBanner: false,
      theme: buildJesterTheme(),
      home: const LoadingScreen(),
    );
  }
}

/// Helper used across the app to lock the gameplay to portrait while the
/// loading screen is allowed to be shown in any orientation.
class OrientationLock {
  static Future<void> portraitOnly() {
    return SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
  }

  static Future<void> allowAll() {
    return SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }
}
