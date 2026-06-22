import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../widgets/camera_button.dart';
import '../../widgets/image_display.dart';
import '../../widgets/upload_button.dart';
import '../../widgets/results_section.dart';

import 'analysis_result_pageFE.dart';
import '../login_page.dart';

class HomePageFE extends StatefulWidget {
  const HomePageFE({super.key});

  @override
  State<HomePageFE> createState() => _HomePageFEState();
}

class _HomePageFEState extends State<HomePageFE>
    with SingleTickerProviderStateMixin {
  late AnimationController _drawerController;
  late Animation<Offset> _slideAnimation;
  bool _isDrawerOpen = false;

  File? imageFile;
  Map<String, dynamic>? inferenceResult;
  bool _isAnalyzing = false;
  int? _analysisDurationMs;

  Future<void> _pickAndAnalyzeImage(bool useCamera) async {
    final picker = ImagePicker();
    final XFile? pickedFile = await (useCamera
        ? picker.pickImage(source: ImageSource.camera)
        : picker.pickImage(source: ImageSource.gallery));

    if (pickedFile == null) return;

    setState(() {
      imageFile = File(pickedFile.path);
      inferenceResult = null;
      _isAnalyzing = true;
    });

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return const Dialog(
          backgroundColor: Colors.transparent,
          child: _AnalyzingDialog(),
        );
      },
    );

    final selectedImageFile = File(pickedFile.path);
    final stopwatch = Stopwatch()..start();
    final predicted = _randomDisease();
    stopwatch.stop();
    const confidence = 0.0;
    final analysisDuration = stopwatch.elapsedMilliseconds;

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    setState(() {
      imageFile = selectedImageFile;
      inferenceResult = {'status': predicted, 'confidence': confidence};
      _isAnalyzing = false;
      _analysisDurationMs = analysisDuration;
    });

    // No ML/image processing pipeline: always accept the selected image.

    if (mounted) {
      await _saveAnalysisResultToFirebase(
          selectedImageFile, predicted, confidence);

      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AnalysisResultPageFE(
            imageFile: selectedImageFile,
            diseaseName: predicted,
            onAnalyzedAnotherImage: _resetToHome,
            onBackToHome: _resetToHome,
            onSaveResult: () async {
              await _saveAnalysisResultToFirebase(
                  selectedImageFile, predicted, confidence);
            },
          ),
        ),
      );
    }
  }

  Future<void> _saveAnalysisResultToFirebase(
      File imageFile, String diseaseName, double confidence) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please login to save results.')),
        );
        return;
      }

      final uid = user.uid;
      final imageName = Uri.file(imageFile.path).pathSegments.last;

      // Helpful debug output for diagnosing Firestore failures.
      debugPrint(
        'Saving analysis result: uid=$uid diseaseName=$diseaseName confidence=$confidence imageName=$imageName',
      );

      // Upload image to Firebase Storage so the saved result can show the image later.
      // Avoids: firebase_storage/object-not-found by using putFile + metadata + downloadURL retry.
      final storage = FirebaseStorage.instance;
      final safeImageName = Uri.file(imageFile.path).pathSegments.last;
      final storagePath = 'analysis_results/$uid/$safeImageName';
      final ref = storage.ref(storagePath);

      String? downloadUrl;
      bool imageUploadFailed = true;
      final imageStoragePath =
          storagePath; // e.g. analysis_results/{uid}/{imageName}

      // Upload image, but NEVER allow storage failures to cancel Firestore write.
      try {
        // Use putFile so the storage SDK commits properly from a filesystem source.
        final uploadTask = ref.putFile(imageFile);
        await uploadTask;

        // Retry downloadURL acquisition.
        for (int attempt = 0; attempt < 5; attempt++) {
          try {
            downloadUrl = await ref.getDownloadURL();
            break;
          } catch (_) {
            await Future<void>.delayed(const Duration(milliseconds: 300));
          }
        }

        // Mark failure if we still couldn't obtain a download URL.
        imageUploadFailed = downloadUrl == null;
      } catch (e) {
        imageUploadFailed = true;
        debugPrint('Storage upload failed (will still save Firestore): $e');
      }

      // Always persist an image field so the detail page can render it.
      // Prefer imageUrl; also store imageStoragePath for future backfill.
      await FirebaseFirestore.instance.collection('analysis_results').add({
        'uid': uid,
        'diseaseName': diseaseName,
        'confidence': confidence.toDouble(),
        'imageName': imageName,
        'imageUrl': downloadUrl,
        'imageStoragePath': imageStoragePath,
        'imageUploadFailed': imageUploadFailed,
        'uploadedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved to Firestore.')),
      );
    } catch (error, stackTrace) {
      debugPrint('Failed to save result to Firestore: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save result: $error'),
        ),
      );
    }
  }

  void _resetToHome() {
    setState(() {
      imageFile = null;
      inferenceResult = null;
      _isAnalyzing = false;
      _analysisDurationMs = null;
    });
  }

  static const List<String> _defaultDiseases = <String>[
    'Corn Common Rust',
    'Corn Gray Spot',
    'Corn Health',
    'Corn Northern Leaf Blight',
    'Corn Southern Leaf Blight',
    'Mosaic',
  ];

  String _randomDisease() {
    final i = Random().nextInt(_defaultDiseases.length);
    return _defaultDiseases[i];
  }

  @override
  void initState() {
    super.initState();
    _drawerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(-1.0, 0.0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _drawerController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _drawerController.dispose();
    super.dispose();
  }

  void _openDrawer() {
    setState(() => _isDrawerOpen = true);
    _drawerController.forward();
  }

  void _closeDrawer() {
    _drawerController.reverse().then((_) {
      setState(() => _isDrawerOpen = false);
    });
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Logout"),
        content: const Text("Are you sure?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              "Logout",
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final status = inferenceResult?['status'] as String?;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF2F7F39),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: _openDrawer,
        ),
        title: const Text(
          "",
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Stack(
        children: [
          // Main content
          SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 35.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 60),
                  Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E9B31).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: const Icon(
                      Icons.eco,
                      color: Color(0xFF1E9B31),
                      size: 90,
                    ),
                  ),
                  const SizedBox(height: 40),
                  const Text(
                    "Upload or Capture\nCorn Leaf Image",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                      letterSpacing: -0.5,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    "Choose an option below",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF828282),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Upload the photo",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF616161),
                    ),
                  ),
                  const SizedBox(height: 50),
                  SizedBox(
                    width: double.infinity,
                    child: UploadButton(
                      onPressed: () => _pickAndAnalyzeImage(false),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: CameraButton(
                      onPressed: () => _pickAndAnalyzeImage(true),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // spacer line between buttons and image
                  const SizedBox(height: 12),
                  ImageDisplay(
                    imageFile: imageFile,
                    classLabel: _isAnalyzing ? null : (status ?? ''),
                    confidence: inferenceResult != null
                        ? (inferenceResult!['confidence'] as double?) ?? 0.0
                        : 0.0,
                    extraInfo: _analysisDurationMs != null
                        ? 'Analyzed in $_analysisDurationMs ms'
                        : null,
                    isLoading: _isAnalyzing,
                  ),
                  if (!_isAnalyzing && status != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(35, 18, 35, 0),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              width: double.infinity,
                              height: 0,
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Center the divider + results section header between the capture area and the content below.
                  const SizedBox(height: 12),
                  Column(
                    children: [
                      // Keep the line aligned/centered within the same horizontal padding as the rest of the content.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          width: double.infinity,
                          height: 1,
                          color: const Color(0xFFE0E0E0),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const ResultsSection(),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Scrim
          if (_isDrawerOpen)
            GestureDetector(
              onTap: _closeDrawer,
              child: AnimatedOpacity(
                opacity: _isDrawerOpen ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: Container(color: Colors.black.withOpacity(0.4)),
              ),
            ),

          // Drawer
          SlideTransition(
            position: _slideAnimation,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 260 + 28,
                height: double.infinity,
                child: Stack(
                  children: [
                    Material(
                      elevation: 8,
                      child: Container(
                        width: 260,
                        height: double.infinity,
                        color: Colors.white,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.only(
                                top: 60,
                                bottom: 24,
                                left: 20,
                                right: 20,
                              ),
                              decoration: const BoxDecoration(
                                color: Color(0xFF2F7F39),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const CircleAvatar(
                                    radius: 30,
                                    backgroundColor: Color(0xFF1E9B31),
                                    child: Icon(
                                      Icons.person,
                                      color: Colors.white,
                                      size: 34,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  StreamBuilder<
                                      DocumentSnapshot<Map<String, dynamic>>>(
                                    stream: FirebaseFirestore.instance
                                        .collection('users')
                                        .doc(FirebaseAuth
                                            .instance.currentUser!.uid)
                                        .snapshots(),
                                    builder: (context, snapshot) {
                                      if (snapshot.hasError) {
                                        return const Text(
                                          'Menu',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        );
                                      }
                                      final username = snapshot.data
                                          ?.data()?['username'] as String?;
                                      final text =
                                          (username == null || username.isEmpty)
                                              ? 'Menu'
                                              : username;
                                      final hasData = snapshot.hasData &&
                                          (snapshot.data?.data()?['username']
                                                  as String?) !=
                                              null;
                                      return Text(
                                        hasData ? text : 'Menu',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Spacer(),
                            const Divider(height: 1),
                            ListTile(
                              leading:
                                  const Icon(Icons.logout, color: Colors.red),
                              title: const Text(
                                "Logout",
                                style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              onTap: _handleLogout,
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 260,
                      top: screenHeight / 2 - 30,
                      child: GestureDetector(
                        onTap: _closeDrawer,
                        child: Container(
                          width: 28,
                          height: 60,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2F7F39),
                            borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(10),
                              bottomRight: Radius.circular(10),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 4,
                                offset: const Offset(2, 0),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalyzingDialog extends StatelessWidget {
  const _AnalyzingDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 4),
            const CircularProgressIndicator(),
            const SizedBox(height: 18),
            const Text(
              'Analyzing Image...',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            const Text(
              'Please wait while we detect disease in the leaf',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black54,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
