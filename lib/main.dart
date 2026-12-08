import 'package:material_ui/material_ui.dart';
import 'package:sample_app/firebase_config.dart';

import 'screens/auth_screen.dart';
import 'screens/chat_screen.dart';

/// Initializes Firebase before displaying the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeFirebase();
  runApp(const StudentAssistantApp());
}

/// Root widget that switches between the account and chat screens.
class StudentAssistantApp extends StatefulWidget {
  const StudentAssistantApp({super.key});

  @override
  State<StudentAssistantApp> createState() => _StudentAssistantAppState();
}

// Holds the local sign-in state; this is not a Firebase session.
class _StudentAssistantAppState extends State<StudentAssistantApp> {
  bool _signedIn = false;

  // Builds the themed app and selects the screen for the current state.
  @override
  Widget build(BuildContext context) {
    final darkColors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF8C7BFF),
      brightness: Brightness.dark,
    );

    return MaterialApp(
      title: 'AI Student Assistant',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: darkColors,
        scaffoldBackgroundColor: const Color(0xFF10111B),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: darkColors.surfaceContainerHighest,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: _signedIn
          ? ChatScreen(onSignOut: () => setState(() => _signedIn = false))
          : AuthScreen(onSignIn: () => setState(() => _signedIn = true)),
    );
  }
}
