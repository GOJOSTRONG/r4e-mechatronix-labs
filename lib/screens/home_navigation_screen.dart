import 'package:flutter/material.dart';
import 'text_recognition_screen.dart';
import 'face_recognition_screen.dart';
import 'biometric_screen.dart';

class HomeNavigationScreen extends StatefulWidget {
  const HomeNavigationScreen({super.key});

  @override
  State<HomeNavigationScreen> createState() => _HomeNavigationScreenState();
}

class _HomeNavigationScreenState extends State<HomeNavigationScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const TextRecognitionScreen(),
    const FaceRecognitionScreen(),
    const BiometricScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: Colors.teal,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.text_fields_rounded),
            label: 'Text OCR',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.face_unlock_rounded),
            label: 'Face ID',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.fingerprint_rounded),
            label: 'Biometrics',
          ),
        ],
      ),
    );
  }
}
