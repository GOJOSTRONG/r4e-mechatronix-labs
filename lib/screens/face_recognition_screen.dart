import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/face_recognition_service.dart';

class FaceRecognitionScreen extends StatefulWidget {
  const FaceRecognitionScreen({super.key});

  @override
  State<FaceRecognitionScreen> createState() => _FaceRecognitionScreenState();
}

class _FaceRecognitionScreenState extends State<FaceRecognitionScreen> {
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  bool _isCameraInitialized = false;
  bool _isScanning = false;
  Timer? _scanTimer;

  final FaceRecognitionService _faceService = FaceRecognitionService();
  
  List<Face> _detectedFaces = [];
  List<String> _identifiedNames = [];
  Size _currentImageSize = Size.zero;
  Map<String, List<double>> _registeredFacesMap = {};

  @override
  void initState() {
    super.initState();
    _setupCameras();
    _loadRegisteredFaces();
  }

  Future<void> _setupCameras() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isNotEmpty) {
        // Face recognition typically defaults to front camera
        final frontCameraIndex = _cameras.indexWhere(
          (camera) => camera.lensDirection == CameraLensDirection.front,
        );
        _selectedCameraIndex = frontCameraIndex != -1 ? frontCameraIndex : 0;
        await _initCamera();
      }
    } catch (e) {
      debugPrint('Error setting up face cameras: $e');
    }
  }

  Future<void> _initCamera() async {
    if (_cameraController != null) {
      await _cameraController!.dispose();
    }

    _cameraController = CameraController(
      _cameras[_selectedCameraIndex],
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await _cameraController!.initialize();
      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
        });
        _startScanLoop();
      }
    } catch (e) {
      debugPrint('Error initializing face camera: $e');
    }
  }

  void _startScanLoop() {
    _scanTimer?.cancel();
    _scanTimer = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (!_isScanning && mounted) {
        _scanFrame();
      }
    });
  }

  Future<void> _scanFrame() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized || _isScanning) {
      return;
    }

    _isScanning = true;

    try {
      final XFile photo = await _cameraController!.takePicture();
      final File file = File(photo.path);

      if (!await file.exists()) {
        _isScanning = false;
        return;
      }

      // 1. Decode image size to scale bounding boxes accurately
      final bytes = await file.readAsBytes();
      final decodedImage = await _decodeImage(bytes);
      final size = Size(decodedImage.width.toDouble(), decodedImage.height.toDouble());

      // 2. Perform ML Kit Face Detection
      final inputImage = InputImage.fromFile(file);
      final faces = await _faceService.detectFaces(inputImage);

      // Clean up temporary photo
      await file.delete();

      // 3. Match geometric signatures
      final List<String> names = [];
      for (final face in faces) {
        final signature = _faceService.extractSignature(face);
        if (signature != null) {
          final matchedName = await _faceService.identifyFace(signature);
          names.add(matchedName ?? 'Unknown');
        } else {
          names.add('Unknown');
        }
      }

      if (mounted) {
        setState(() {
          _detectedFaces = faces;
          _identifiedNames = names;
          _currentImageSize = size;
        });
      }
    } catch (e) {
      debugPrint('Error in face scanning frame: $e');
    } finally {
      _isScanning = false;
    }
  }

  Future<ui.Image> _decodeImage(Uint8List bytes) {
    final Completer<ui.Image> completer = Completer();
    ui.decodeImageFromList(bytes, (ui.Image img) {
      completer.complete(img);
    });
    return completer.future;
  }

  Future<void> _loadRegisteredFaces() async {
    final faces = await _faceService.getRegisteredFaces();
    if (mounted) {
      setState(() {
        _registeredFacesMap = faces;
      });
    }
  }

  Future<void> _toggleCamera() async {
    if (_cameras.length < 2) return;
    setState(() {
      _isCameraInitialized = false;
    });
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _initCamera();
  }

  Future<void> _registerCurrentFace() async {
    if (_detectedFaces.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No face detected in the frame. Please align your face.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (_detectedFaces.length > 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Multiple faces detected. Please make sure only one person is in view to register.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    final Face targetFace = _detectedFaces.first;
    final signature = _faceService.extractSignature(targetFace);

    if (signature == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not extract high-quality features. Ensure face is well-lit and looking straight.'),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    final TextEditingController nameController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Register Face Signature'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter a label or name to register this face signature.'),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'e.g. John Doe',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isNotEmpty) {
                  await _faceService.registerFace(name, signature);
                  await _loadRegisteredFaces();
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Successfully registered face for "$name"!'),
                        backgroundColor: Colors.teal,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
              child: const Text('Register'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _clearAllFaces() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Face Database?'),
        content: const Text('Are you sure you want to delete all registered faces? This action is permanent.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _faceService.clearDatabase();
      await _loadRegisteredFaces();
      if (mounted) {
        setState(() {
          _detectedFaces = [];
          _identifiedNames = [];
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Face database cleared.')),
        );
      }
    }
  }

  Future<void> _deleteFace(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final facesMap = await _faceService.getRegisteredFaces();
    facesMap.remove(name);
    await prefs.setString('r4e_registered_faces', jsonEncode(facesMap));
    await _loadRegisteredFaces();
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _cameraController?.dispose();
    _faceService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryColor = Colors.teal;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Face ID Recognition'),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        actions: [
          if (_cameras.length > 1)
            IconButton(
              icon: const Icon(Icons.flip_camera_ios_rounded),
              onPressed: _toggleCamera,
              tooltip: 'Switch Camera',
            ),
          IconButton(
            icon: const Icon(Icons.delete_sweep_rounded),
            onPressed: _clearAllFaces,
            tooltip: 'Clear Database',
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Camera Viewport
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                if (_isCameraInitialized && _cameraController != null)
                  Positioned.fill(
                    child: AspectRatio(
                      aspectRatio: _cameraController!.value.aspectRatio,
                      child: CameraPreview(_cameraController!),
                    ),
                  )
                else
                  const Center(
                    child: CircularProgressIndicator(),
                  ),

                // Canvas overlay for bounding boxes & labels
                if (_isCameraInitialized && _detectedFaces.isNotEmpty && _currentImageSize != Size.zero)
                  Positioned.fill(
                    child: CustomPaint(
                      painter: FacePainter(
                        faces: _detectedFaces,
                        names: _identifiedNames,
                        imageSize: _currentImageSize,
                      ),
                    ),
                  ),

                // Indicator
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _detectedFaces.isNotEmpty ? Colors.greenAccent : Colors.amberAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _detectedFaces.isNotEmpty
                              ? '${_detectedFaces.length} Face Detected'
                              : 'No Face Detected',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),

                Positioned(
                  bottom: 12,
                  left: 20,
                  right: 20,
                  child: Center(
                    child: ElevatedButton.icon(
                      onPressed: _registerCurrentFace,
                      icon: const Icon(Icons.add_photo_alternate_rounded),
                      label: const Text('Register Face'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                        elevation: 4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Database Explorer / Registered Faces List
          Expanded(
            flex: 3,
            child: Container(
              color: isDark ? Colors.grey.shade900 : Colors.grey.shade100,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Text(
                      'Registered Faces Database (${_registeredFacesMap.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: primaryColor,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _registeredFacesMap.isEmpty
                        ? const Center(
                            child: Text(
                              'No registered faces yet.\nAlign a face and tap "Register Face" to get started.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            itemCount: _registeredFacesMap.length,
                            itemBuilder: (context, index) {
                              final name = _registeredFacesMap.keys.elementAt(index);
                              final sig = _registeredFacesMap[name]!;
                              return Card(
                                elevation: 1,
                                margin: const EdgeInsets.only(bottom: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: primaryColor.withOpacity(0.2),
                                    child: const Icon(Icons.person_rounded, color: primaryColor),
                                  ),
                                  title: Text(
                                    name,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text(
                                    'Signature: [${sig.map((d) => d.toStringAsFixed(2)).join(', ')}]',
                                    style: const TextStyle(fontSize: 10, fontFamily: 'monospace'),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                                    onPressed: () => _deleteFace(name),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FacePainter extends CustomPainter {
  final List<Face> faces;
  final List<String> names;
  final Size imageSize;

  FacePainter({
    required this.faces,
    required this.names,
    required this.imageSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (imageSize.width == 0 || imageSize.height == 0) return;

    // Determine scale ratios between image space and widget display space
    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = Colors.tealAccent.shade400;

    final shadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = Colors.black.withOpacity(0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);

    for (int i = 0; i < faces.length; i++) {
      final face = faces[i];
      final name = i < names.length ? names[i] : 'Unknown';

      // Map boundingBox coordinates
      final rect = Rect.fromLTRB(
        face.boundingBox.left * scaleX,
        face.boundingBox.top * scaleY,
        face.boundingBox.right * scaleX,
        face.boundingBox.bottom * scaleY,
      );

      // Draw shadow first
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.translate(1, 1), const Radius.circular(8)),
        shadowPaint,
      );

      // Draw primary bounding box
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        paint,
      );

      // Draw identifier badge above box
      final tp = TextPainter(
        text: TextSpan(
          text: ' $name ',
          style: const TextStyle(
            color: Colors.black,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      tp.layout();

      // Background card for text
      final textBgPaint = Paint()..color = Colors.tealAccent.shade400;
      final textRect = Rect.fromLTWH(
        rect.left,
        rect.top - 18,
        tp.width,
        18,
      );
      canvas.drawRect(textRect, textBgPaint);

      // Draw text
      tp.paint(canvas, Offset(rect.left, rect.top - 17));
    }
  }

  @override
  bool shouldRepaint(covariant FacePainter oldDelegate) {
    return oldDelegate.faces != faces || oldDelegate.names != names || oldDelegate.imageSize != imageSize;
  }
}
