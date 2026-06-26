import 'package:flutter/material.dart';
import 'screens/text_recognition_screen.dart';

void main() {
  runApp(const ElieOcrApp());
}

class ElieOcrApp extends StatelessWidget {
  const ElieOcrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ELIE OCR Testing',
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
