import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ims/core/app_scaffold_messenger.dart';
import 'package:ims/core/theme/app_theme.dart';
import 'package:ims/firebase_options.dart';
import 'package:ims/features/splash/presentation/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );
  runApp(const InventoryApp());
}

class InventoryApp extends StatelessWidget {
  const InventoryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'IIAP IMS',
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      theme: buildAppTheme(),
      home: const SplashScreen(),
    );
  }
}
