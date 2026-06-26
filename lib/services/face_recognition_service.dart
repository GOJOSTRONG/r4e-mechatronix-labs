import 'dart:convert';
import 'dart:math';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FaceRecognitionService {
  static const String _kRegisteredFacesKey = 'r4e_registered_faces';
  static const double matchThreshold = 0.12;

  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableLandmarks: true,
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

  FaceDetector get detector => _faceDetector;

  /// Detects faces in the given InputImage
  Future<List<Face>> detectFaces(InputImage inputImage) async {
    return await _faceDetector.processImage(inputImage);
  }

  /// Extracts a scale-invariant signature vector using distance ratios of facial landmarks
  List<double>? extractSignature(Face face) {
    final leftEye = face.landmarks[FaceLandmarkType.leftEye];
    final rightEye = face.landmarks[FaceLandmarkType.rightEye];
    final nose = face.landmarks[FaceLandmarkType.noseBase];
    final leftMouth = face.landmarks[FaceLandmarkType.leftMouth];
    final rightMouth = face.landmarks[FaceLandmarkType.rightMouth];

    if (leftEye == null ||
        rightEye == null ||
        nose == null ||
        leftMouth == null ||
        rightMouth == null) {
      return null;
    }

    double dist(Point<int> p1, Point<int> p2) {
      return sqrt(pow(p1.x - p2.x, 2) + pow(p1.y - p2.y, 2));
    }

    final dEE = dist(leftEye.position, rightEye.position);
    if (dEE == 0) return null; // Prevent division by zero

    final dLN = dist(leftEye.position, nose.position);
    final dRN = dist(rightEye.position, nose.position);
    final dLM = dist(leftEye.position, leftMouth.position);
    final dRM = dist(rightEye.position, rightMouth.position);
    final dMM = dist(leftMouth.position, rightMouth.position);

    final mouthCenter = Point<double>(
      (leftMouth.position.x + rightMouth.position.x) / 2.0,
      (leftMouth.position.y + rightMouth.position.y) / 2.0,
    );

    double distToPoint(Point<int> p1, Point<double> p2) {
      return sqrt(pow(p1.x - p2.x, 2) + pow(p1.y - p2.y, 2));
    }

    final dNM = distToPoint(nose.position, mouthCenter);

    // Signature ratio vector: normalize key facial distances against eye-to-eye distance.
    // These ratios remain stable regardless of scale or distance from camera.
    return [
      dLN / dEE, // Ratio 1: Left Eye to Nose / Eye-to-Eye
      dRN / dEE, // Ratio 2: Right Eye to Nose / Eye-to-Eye
      dLM / dEE, // Ratio 3: Left Eye to Left Mouth / Eye-to-Eye
      dRM / dEE, // Ratio 4: Right Eye to Right Mouth / Eye-to-Eye
      dMM / dEE, // Ratio 5: Mouth Width / Eye-to-Eye
      dNM / dEE, // Ratio 6: Nose to Mouth Center / Eye-to-Eye
    ];
  }

  /// Calculates the Euclidean distance between two signature vectors
  double calculateDistance(List<double> sig1, List<double> sig2) {
    if (sig1.length != sig2.length) return double.infinity;
    double sum = 0.0;
    for (int i = 0; i < sig1.length; i++) {
      sum += pow(sig1[i] - sig2[i], 2);
    }
    return sqrt(sum);
  }

  /// Saves a signature for the given name persistently
  Future<void> registerFace(String name, List<double> signature) async {
    final prefs = await SharedPreferences.getInstance();
    final facesMap = await getRegisteredFaces();
    facesMap[name] = signature;

    // Convert map to String format: Map<String, List<double>> -> JSON
    final jsonStr = jsonEncode(facesMap);
    await prefs.setString(_kRegisteredFacesKey, jsonStr);
  }

  /// Identifies a face by finding the closest matching signature in SharedPreferences
  Future<String?> identifyFace(List<double> signature) async {
    final facesMap = await getRegisteredFaces();
    if (facesMap.isEmpty) return null;

    String? matchedName;
    double minDistance = double.infinity;

    facesMap.forEach((name, storedSignature) {
      final distance = calculateDistance(signature, storedSignature);
      if (distance < matchThreshold && distance < minDistance) {
        minDistance = distance;
        matchedName = name;
      }
    });

    return matchedName;
  }

  /// Gets all registered faces and their signatures from SharedPreferences
  Future<Map<String, List<double>>> getRegisteredFaces() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_kRegisteredFacesKey);
    if (jsonStr == null) return {};

    try {
      final Map<String, dynamic> decoded = jsonDecode(jsonStr);
      return decoded.map((key, value) {
        return MapEntry(key, List<double>.from(value));
      });
    } catch (e) {
      print('Error parsing registered faces: $e');
      return {};
    }
  }

  /// Deletes all registered faces from SharedPreferences
  Future<void> clearDatabase() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kRegisteredFacesKey);
  }

  /// Closes the face detector resource
  void dispose() {
    _faceDetector.close();
  }
}
