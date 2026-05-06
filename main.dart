import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'services/yolo_service.dart';
import 'widgets/image_display.dart';

void main() {
  runApp(const LeafDiseaseDetectorApp());
}

class LeafDiseaseDetectorApp extends StatelessWidget {
  const LeafDiseaseDetectorApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Leaf Disease Detector',
      theme: ThemeData(primarySwatch: Colors.green, useMaterial3: true),
      home: const LeafDiseaseDetectorScreen(),
    );
  }
}

class LeafDiseaseDetectorScreen extends StatefulWidget {
  const LeafDiseaseDetectorScreen({Key? key}) : super(key: key);

  @override
  State<LeafDiseaseDetectorScreen> createState() =>
      _LeafDiseaseDetectorScreenState();
}

class _LeafDiseaseDetectorScreenState extends State<LeafDiseaseDetectorScreen> {
  final YOLOService _yoloService = YOLOService();
  final ImagePicker _imagePicker = ImagePicker();

  File? _selectedImage;
  String? _detectedClass;
  double? _confidence;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeModel();
  }

  /// Initialize the YOLO model
  Future<void> _initializeModel() async {
    try {
      await _yoloService.loadModel();
      setState(() {
        _errorMessage = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Model loaded successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load model: ${e.toString()}';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Pick image from gallery
  Future<void> _pickImageFromGallery() async {
    try {
      final XFile? pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );

      if (pickedFile != null) {
        setState(() {
          _selectedImage = File(pickedFile.path);
          _detectedClass = null;
          _confidence = null;
          _errorMessage = null;
        });
        await _runInference();
      }
    } catch (e) {
      _showError('Failed to pick image: ${e.toString()}');
    }
  }

  /// Pick image from file picker
  Future<void> _pickImageFromFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _selectedImage = File(result.files.first.path!);
          _detectedClass = null;
          _confidence = null;
          _errorMessage = null;
        });
        await _runInference();
      }
    } catch (e) {
      _showError('Failed to pick file: ${e.toString()}');
    }
  }

  /// Run inference on selected image
  Future<void> _runInference() async {
    if (_selectedImage == null) {
      _showError('No image selected');
      return;
    }

    if (!_yoloService.isModelLoaded) {
      _showError('Model not loaded yet');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _yoloService.runInference(_selectedImage!);

      setState(() {
        _detectedClass = result['className'];
        _confidence = result['confidence'];
        _isLoading = false;
      });
    } catch (e) {
      _showError('Inference failed: ${e.toString()}');
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Show error message
  void _showError(String message) {
    setState(() {
      _errorMessage = message;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  /// Clear current detection
  void _clearDetection() {
    setState(() {
      _selectedImage = null;
      _detectedClass = null;
      _confidence = null;
      _errorMessage = null;
    });
  }

  @override
  void dispose() {
    _yoloService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Leaf Disease Detector'),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Header info
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: Colors.green.shade100,
              child: Column(
                children: [
                  const Icon(Icons.eco, size: 48, color: Colors.green),
                  const SizedBox(height: 8),
                  const Text(
                    'Leaf Disease Detection',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Using Local ML Model (Offline)',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _yoloService.isModelLoaded
                          ? Colors.green
                          : Colors.orange,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _yoloService.isModelLoaded
                          ? '✓ Model Ready'
                          : '⏳ Loading Model',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Error message display
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  border: Border.all(color: Colors.red),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),

            // Image display widget
            ImageDisplay(
              imageFile: _selectedImage,
              classLabel: _detectedClass,
              confidence: _confidence,
              isLoading: _isLoading,
            ),

            // Action buttons
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Upload buttons row
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _yoloService.isModelLoaded
                              ? _pickImageFromGallery
                              : null,
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Upload from Gallery'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            backgroundColor: Colors.blue,
                            disabledBackgroundColor: Colors.grey,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _yoloService.isModelLoaded
                              ? _pickImageFromFile
                              : null,
                          icon: const Icon(Icons.folder_open),
                          label: const Text('Upload File'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            backgroundColor: Colors.indigo,
                            disabledBackgroundColor: Colors.grey,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Clear button
                  if (_selectedImage != null)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _clearDetection,
                        icon: const Icon(Icons.clear),
                        label: const Text('Clear'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Class labels info
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Detectable Diseases:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...YOLOService.getClassLabels().map(
                      (label) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle,
                              size: 16,
                              color: Colors.green,
                            ),
                            const SizedBox(width: 8),
                            Text(label),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
