import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

Future<FirebaseApp> initializeFirebase() => Firebase.initializeApp(
  options: kIsWeb
      ? const FirebaseOptions(
          apiKey: 'AIzaSyCu5Hz5eMHbryAzKYu8jeq39Dz7oKnDw9s',
          appId: '1:3260689162:web:9e082d87ec0282b8d168f3',
          messagingSenderId: '3260689162',
          projectId: 'ai-student-assistant-e2c0f',
          authDomain: 'ai-student-assistant-e2c0f.firebaseapp.com',
          storageBucket: 'ai-student-assistant-e2c0f.firebasestorage.app',
        )
      : null,
);
