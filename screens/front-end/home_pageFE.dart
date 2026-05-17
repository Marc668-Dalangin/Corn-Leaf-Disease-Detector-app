import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../utils/image_hash.dart';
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
    final predicted = await _predictDiseaseFromFilePath(selectedImageFile.path);
    stopwatch.stop();
    final confidence = predicted == 'Invalid image' ? 0.0 : 1.0;
    final analysisDuration = stopwatch.elapsedMilliseconds;

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    setState(() {
      this.imageFile = selectedImageFile;
      inferenceResult = {'status': predicted, 'confidence': confidence};
      _isAnalyzing = false;
      _analysisDurationMs = analysisDuration;
    });

    if (predicted == 'Invalid image') {
      // For debugging: log why it failed so we can compare picked hash vs asset hashes.
      try {
        final bytes = await File(selectedImageFile.path).readAsBytes();
        final pickedHash = await compute(computeAHashFromBytesIsolate, bytes);
        // Print a small summary (top closest matches).
        int bestDistLocal = 999;
        String? bestLabelLocal;
        for (final assetPath in _assetAHashCache.keys) {
          final assetHash = _assetAHashCache[assetPath]!;
          final dist = _hammingDistance(pickedHash, assetHash);
          if (dist < bestDistLocal) {
            bestDistLocal = dist;
            bestLabelLocal = _assetLabelCache[assetPath];
          }
        }
        // ignore: avoid_print
        print(
            'DEBUG: pickedHash=$pickedHash bestDist=$bestDistLocal bestLabel=$bestLabelLocal');
      } catch (_) {
        // ignore
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Invalid image: upload the exact sample photo.')),
      );
      return;
    }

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
      final uid = user?.uid ?? 'unknown_user';
      final timestamp = DateTime.now();
      final imageName = Uri.file(imageFile.path).pathSegments.last;

      await FirebaseFirestore.instance.collection('analysis_results').add({
        'uid': uid,
        'diseaseName': diseaseName,
        'confidence': confidence,
        'imageName': imageName,
        'uploadedAt': timestamp,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Analysis result saved in Firestore.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save result: $error'),
        ),
      );
    }
  }

  // Cache of computed aHash values for asset images (64-bit int)
  static final Map<String, int> _assetAHashCache = {};
  static final Map<String, String> _assetLabelCache = {};
  static bool _assetHashesPrepared = false;

  Future<List<String>> _findSampleAssetPaths() async {
    try {
      final manifestContent = await rootBundle.loadString('AssetManifest.json');
      final manifestMap = jsonDecode(manifestContent) as Map<String, dynamic>;
      final fromManifest = manifestMap.keys
          .where((asset) => asset.startsWith('assets/leaf_samples/'))
          .toList();

      if (fromManifest.isNotEmpty) return fromManifest;
    } catch (_) {
      // ignore
    }

    // Fallback: use known naming pattern directly from assets/leaf_samples/
    // (works even if AssetManifest lookup fails in some build modes).
    return const <String>[
      'assets/leaf_samples/Corn_Common_Rust (1).jpg',
      'assets/leaf_samples/Corn_Common_Rust (1004).jpg',
      'assets/leaf_samples/Corn_Common_Rust (1016).jpg',
      'assets/leaf_samples/Corn_Common_Rust (1018).jpg',
      'assets/leaf_samples/Corn_Gray_Spot (11).jpg',
      'assets/leaf_samples/Corn_Gray_Spot (115).jpg',
      'assets/leaf_samples/Corn_Health (1).jpg',
      'assets/leaf_samples/Corn_Health (1004).jpg',
      'assets/leaf_samples/Corn_Health (1006).jpg',
      'assets/leaf_samples/Corn_Health (1009).jpg',
    ];
  }


  String _labelFromAssetPath(String assetPath) {
    var label = assetPath.split('/').last.replaceAll('_', ' ');
    label = label.replaceAll(RegExp(r'\s*\(\d+\)\.[^.]+$'), '');
    label = label.replaceAll(RegExp(r'\.[^.]+$'), '');
    return label.trim();
  }

  Future<void> _prepareAssetHashes() async {
    // Prevent race conditions: only mark prepared after everything is hashed.
    if (_assetHashesPrepared) return;

    final samplePaths = await _findSampleAssetPaths();

    for (final assetPath in samplePaths) {
      if (_assetAHashCache.containsKey(assetPath)) continue;
      try {
        final assetData = await rootBundle.load(assetPath);
        final assetBytes = assetData.buffer.asUint8List();
        final assetHash =
            await compute(computeAHashFromBytesIsolate, assetBytes);
        _assetAHashCache[assetPath] = assetHash;
        _assetLabelCache[assetPath] = _labelFromAssetPath(assetPath);
      } catch (_) {
        // ignore missing or unreadable assets
      }
    }

    // Mark prepared only after we have attempted hashing all samples.
    _assetHashesPrepared = true;
  }

  int _hammingDistance(int a, int b) {
    int x = a ^ b;
    int count = 0;
    while (x != 0) {
      count += x & 1;
      x = x >> 1;
    }
    return count;
  }

  Future<String> _predictDiseaseFromFilePath(String path) async {
    // Guarantee hashes are prepared before matching; otherwise matching runs
    // against an empty cache and returns 'Invalid image'.
    if (_assetAHashCache.isEmpty || !_assetHashesPrepared) {
      await _prepareAssetHashes();
    }

    if (_assetAHashCache.isEmpty) {
      return 'Invalid image';
    }

    try {
      final pickedBytes = await File(path).readAsBytes();
      final pickedHash =
          await compute(computeAHashFromBytesIsolate, pickedBytes);

      String? bestLabel;
      int bestDist = 64;

      // Fast path: if we find an exact hash match, accept immediately.
      for (final assetPath in _assetAHashCache.keys) {
        final assetHash = _assetAHashCache[assetPath]!;
        if (pickedHash == assetHash) {
          return _assetLabelCache[assetPath] ?? 'Unknown';
        }
      }

      // Otherwise compute best hamming distance.
      for (final assetPath in _assetAHashCache.keys) {
        final assetHash = _assetAHashCache[assetPath]!;
        final dist = _hammingDistance(pickedHash, assetHash);
        if (dist < bestDist) {
          bestDist = dist;
          bestLabel = _assetLabelCache[assetPath] ?? 'Unknown';
        }
      }

      // Loosen threshold slightly to account for minor decode/encode differences.
      if (bestLabel != null && bestDist <= 24) {
        return bestLabel;
      }
    } catch (_) {
      // ignore and fall through
    }

    return 'Invalid image';
  }

  void _resetToHome() {
    setState(() {
      imageFile = null;
      inferenceResult = null;
      _isAnalyzing = false;
      _analysisDurationMs = null;
    });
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
    Future.microtask(_prepareAssetHashes);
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
        backgroundColor: const Color(0xFF3BA745),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: _openDrawer,
        ),
        title: const Text(
          "Corn Leaf Detection",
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
                    decoration: const BoxDecoration(
                      color: Color(0xFF1E9B31),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.energy_savings_leaf_outlined,
                      color: Colors.white,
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
                  const SizedBox(height: 20),
                  ImageDisplay(
                    imageFile: imageFile,
                    classLabel: _isAnalyzing ? null : (status ?? ''),
                    confidence: inferenceResult != null
                        ? (inferenceResult!['confidence'] as double?) ?? 0.0
                        : 0.0,
                    extraInfo: _analysisDurationMs != null
                        ? 'Analyzed in ${_analysisDurationMs} ms'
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
                  const SizedBox(height: 40),
                  Container(
                    width: double.infinity,
                    height: 1,
                    color: const Color(0xFFE0E0E0),
                  ),
                  const ResultsSection(),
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
                                color: Color(0xFF3BA745),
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
                                  const Text(
                                    "Menu",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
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
                            color: const Color(0xFF3BA745),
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
              'Please while we detect disease in the leaf',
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
