import 'package:chat_app/screens/chat.dart';
import 'package:chat_app/screens/inbox.dart';
import 'package:chat_app/screens/landing_page.dart';
import 'package:chat_app/screens/splash.dart';
import 'package:chat_app/service/notification_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables
  await dotenv.load(fileName: ".env");

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const App());
}

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  bool _notificationsInitialized = false;

  @override
  void initState() {
    super.initState();

    // Listen to auth state changes to initialize notifications only when logged in
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (user != null && !_notificationsInitialized && mounted) {
        // User is logged in, initialize notifications
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            NotificationService().initialize(context);
            setState(() {
              _notificationsInitialized = true;
            });
          }
        });
      } else if (user == null) {
        // User logged out, reset the flag
        if (mounted) {
          setState(() {
            _notificationsInitialized = false;
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Contact&Chat',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Montserrat',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 63, 17, 177),
        ),
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
          displayMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w500),
          displaySmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
          titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
          titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w400),
          titleSmall: TextStyle(fontSize: 16, fontWeight: FontWeight.w300),
          bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400),
          bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w300),
          bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w300),
          labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
        ),
      ),
      routes: {
        '/chat': (context) {
          final args = ModalRoute.of(context)!.settings.arguments
              as Map<String, dynamic>;
          return ChatScreen(
            conversationId: args['conversationId'],
            otherUserId: args['otherUserId'],
            otherUserName: args['otherUserName'],
            otherUserImage: args['otherUserImage'],
          );
        },
      },
      home: StreamBuilder(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (ctx, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SplashScreen();
          }

          if (snapshot.hasData) {
            return const InboxScreen();
          }

          return const WelcomeScreen();
        },
      ),
    );
  }
}
