import 'package:flutter/material.dart';
import 'screens/text_recognition_screen.dart';

void main() {
  runApp(const R4EMechatronixApp());
}

class R4EMechatronixApp extends StatelessWidget {
  const R4EMechatronixApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'R4E Mechatronix OCR',
      theme: ThemeData(
        brightness: Brightness.light,
        primarySwatch: Colors.teal,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.teal,
        useMaterial3: true,
      ),
      themeMode: ThemeMode.system,
      home: const TextRecognitionScreen(),
    );
  }
}
