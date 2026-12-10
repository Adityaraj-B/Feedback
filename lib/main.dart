import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/di/injection.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // On Android/iOS Firebase reads google-services.json / GoogleService-Info.plist.
  // If they are missing the app still starts and the login screen explains why.
  var firebaseAvailable = true;
  try {
    await Firebase.initializeApp();
  } catch (e) {
    firebaseAvailable = false;
    debugPrint('Firebase initialisation failed: $e');
  }

  configureDependencies(firebaseAvailable: firebaseAvailable);
  runApp(const FeedbackApp());
}
