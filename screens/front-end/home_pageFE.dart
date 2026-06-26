import 'dart:io';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../widgets/camera_button.dart';

import '../../widgets/image_display.dart';
import '../../widgets/upload_button.dart';
import '../../widgets/results_section.dart';
import '../../widgets/app_loading_overlay.dart';

import 'analysis_result_pageFE.dart';
import '../login_page.dart';
import '../../main.dart';

import '../../storage/offline_analysis_storage.dart';
import '../../storage/offline_image_store.dart';
import '../../storage/offline_sync_service.dart';
import '../../services/corn_leaf_matcher.dart';
import '../../services/yolo_detector.dart';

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
  bool _isPickingImage = false;
  int? _analysisDurationMs;
  static const double _referenceMatchThreshold = 0.60;
  static const Duration _modelInferenceTimeout = Duration(seconds: 12);
  static const Duration _referenceMatchTimeout = Duration(seconds: 8);

  int _targetImageSize() {
    final cores = Platform.numberOfProcessors;
    return cores <= 6 ? 768 : 1024;
  }

  Future<void> _pickAndAnalyzeImage(bool useCamera) async {
    if (_isPickingImage || _isAnalyzing) return;

    try {
      _isPickingImage = true;
      final picker = ImagePicker();
      final targetSize = _targetImageSize();
      final XFile? pickedFile = await (useCamera
          ? picker.pickImage(
              source: ImageSource.camera,
              maxWidth: targetSize.toDouble(),
              maxHeight: targetSize.toDouble(),
              imageQuality: 85,
            )
          : picker.pickImage(
              source: ImageSource.gallery,
              maxWidth: targetSize.toDouble(),
              maxHeight: targetSize.toDouble(),
              imageQuality: 85,
            ));
      _isPickingImage = false;

      if (pickedFile == null) return;

      final selectedImageFile = File(pickedFile.path);

      setState(() {
        imageFile = null;
        inferenceResult = null;
        _isAnalyzing = true;
      });

      await Future<void>.delayed(Duration.zero);

      final stopwatch = Stopwatch()..start();
      debugPrint(
          'Reference identification started for ${selectedImageFile.path}');

      final modelResult = await YoloDetector.instance
          .classifyCornLeaf(selectedImageFile)
          .timeout(_modelInferenceTimeout, onTimeout: () => null);
      var isAccepted = modelResult?.isCornLeaf ?? false;
      var confidence = modelResult?.cornLeafConfidence ?? 0.0;
      var topLabel = modelResult?.topLabel ?? 'model_unavailable';
      var topLabelConfidence = modelResult?.topLabelConfidence ?? confidence;
      var usedGreenFallback = modelResult?.usedGreenFallback ?? false;
      var usedReferenceMatch = false;
      var referenceCount = 0;

      double debugRefSim = 0.0;
      double debugCombinedScore = 0.0;
      // Immediate accept when model reports a very high confidence.
      try {
        if (modelResult != null) {
          debugPrint(
              'ModelResult: isCornLeaf=${modelResult.isCornLeaf} score=${modelResult.cornLeafConfidence.toStringAsFixed(4)} top=${modelResult.topLabel} green=${modelResult.greenRatio.toStringAsFixed(4)} usedGreenFallback=${modelResult.usedGreenFallback}');
        }
      } catch (e) {
        debugPrint('Model debug logging failed: $e');
      }

      if (!isAccepted) {
        final modelScore = modelResult?.cornLeafConfidence ?? 0.0;
        final modelGreenRatio = modelResult?.greenRatio ?? 0.0;
        const weakModelThreshold = 0.20;
        const strongReferenceThreshold = 0.70;
        const combinedThreshold = 0.70;
        const minimumGreenRatioForReference = 0.10;

        if (modelScore >= weakModelThreshold ||
            modelGreenRatio >= minimumGreenRatioForReference) {
          final matchResult = await CornLeafMatcher.instance
              .match(
                selectedImageFile,
                threshold: _referenceMatchThreshold,
              )
              .timeout(
                _referenceMatchTimeout,
                onTimeout: () => const CornLeafMatchResult(
                  isMatch: false,
                  bestSimilarity: 0.0,
                  referenceCount: 0,
                ),
              );

          final refSim = matchResult.bestSimilarity;
          final strongRef = refSim >= strongReferenceThreshold ||
              (matchResult.bestColorSimilarity >= 0.80 &&
                  matchResult.bestGreenSimilarity >= 0.75);

          final modelWeight = 0.7;
          final refWeight = 0.3;
          final combinedScore =
              (modelWeight * modelScore) + (refWeight * refSim);
          debugRefSim = refSim;
          debugCombinedScore = combinedScore;

          if (matchResult.isMatch ||
              strongRef ||
              (modelScore >= 0.35 &&
                  modelGreenRatio >= minimumGreenRatioForReference &&
                  combinedScore >= combinedThreshold)) {
            isAccepted = true;
            usedReferenceMatch = true;
            confidence = math.max(confidence, refSim);
            topLabel = 'healthy_reference_match';
            topLabelConfidence = math.max(topLabelConfidence, refSim);
          }
          referenceCount = matchResult.referenceCount;

          debugPrint(
            'Reference fallback details: match=${matchResult.isMatch} refSim=${refSim.toStringAsFixed(3)} modelScore=${modelScore.toStringAsFixed(3)} combined=${combinedScore.toStringAsFixed(3)} shape=${matchResult.bestShapeSimilarity.toStringAsFixed(3)} color=${matchResult.bestColorSimilarity.toStringAsFixed(3)} green=${matchResult.bestGreenSimilarity.toStringAsFixed(3)} refs=${matchResult.referenceCount}',
          );
        } else {
          debugRefSim = 0.0;
          debugCombinedScore = 0.0;
          referenceCount = 0;
          debugPrint(
            'Reference fallback skipped: modelScore=${modelScore.toStringAsFixed(3)} greenRatio=${modelGreenRatio.toStringAsFixed(3)} below thresholds',
          );
        }
      }

      stopwatch.stop();
      debugPrint(
          'Total pipeline completed in ${stopwatch.elapsedMilliseconds} ms');
      final predicted = isAccepted ? 'Corn Health' : 'Not Corn Leaf';
      final analysisDuration = stopwatch.elapsedMilliseconds;

      if (!mounted) return;

      setState(() {
        imageFile = selectedImageFile;
        inferenceResult = {
          'status': predicted,
          'confidence': confidence,
          'topLabel': topLabel,
          'topLabelConfidence': topLabelConfidence,
          'usedReferenceMatch': usedReferenceMatch,
          'usedGreenFallback': usedGreenFallback,
          'referenceCount': referenceCount,
          'referenceSimilarity':
              topLabel == 'healthy_reference_match' ? topLabelConfidence : 0.0,
          'debugModelScore': modelResult?.cornLeafConfidence ?? 0.0,
          'debugTopLabel': modelResult?.topLabel ?? 'none',
          'debugGreenRatio': modelResult?.greenRatio ?? 0.0,
          'debugRefSim': debugRefSim,
          'debugCombinedScore': debugCombinedScore,
          'autoSaved': isAccepted,
        };
        _isAnalyzing = false;
        _analysisDurationMs = analysisDuration;
      });

      if (isAccepted) {
        unawaited(_saveAnalysisResultToJson(
          selectedImageFile,
          predicted,
          confidence,
        ));
      }

      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AnalysisResultPageFE(
              imageFile: selectedImageFile,
              diseaseName: predicted,
              onAnalyzedAnotherImage: _resetToHome,
              onBackToHome: _resetToHome,
              onSaveResult: () async {
                await _saveAnalysisResultToJson(
                    selectedImageFile, predicted, confidence);
              },
            ),
          ),
        );
      }
    } catch (e) {
      _isPickingImage = false;
      debugPrint('Analyze flow failed: $e');
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Image analysis failed: $e')),
      );
    }
  }

  Future<void> _saveAnalysisResultToJson(
      File imageFile, String diseaseName, double confidence) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to save results.')),
      );
      return;
    }

    try {
      final uid = user.uid;
      final localImagePath = await OfflineImageStore.instance
          .saveImageFile(sourceImage: imageFile, uid: uid);

      await OfflineAnalysisStorage.instance.insertPending(
        uid: uid,
        diseaseName: diseaseName,
        confidence: confidence,
        localImagePath: localImagePath,
      );

      // Best-effort background sync. Local save should succeed even without cloud.
      unawaited(OfflineSyncService.instance.syncPending());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Saved locally.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save result: $e')),
        );
      }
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

  String? _buildAnalysisExtraInfo() {
    if (inferenceResult == null && _analysisDurationMs == null) {
      return null;
    }

    final lines = <String>[];
    if (_analysisDurationMs != null) {
      lines.add('Processed in ${_analysisDurationMs!} ms');
    }

    final result = inferenceResult;
    if (result != null) {
      final topLabel = result['topLabel'] as String?;
      final topLabelConfidence =
          (result['topLabelConfidence'] as double?) ?? 0.0;
      final usedReferenceMatch =
          (result['usedReferenceMatch'] as bool?) ?? false;
      final usedGreenFallback = (result['usedGreenFallback'] as bool?) ?? false;
      final referenceCount = (result['referenceCount'] as int?) ?? 0;
      final referenceSimilarity =
          (result['referenceSimilarity'] as double?) ?? 0.0;
      final debugModelScore = (result['debugModelScore'] as double?) ?? 0.0;
      final debugTopLabel = result['debugTopLabel'] as String?;
      final debugGreenRatio = (result['debugGreenRatio'] as double?) ?? 0.0;

      if (topLabel != null && topLabel.isNotEmpty) {
        lines.add(
          'Model label: $topLabel (${(topLabelConfidence * 100).toStringAsFixed(0)}%)',
        );
      }
      if (debugTopLabel != null && debugTopLabel.isNotEmpty) {
        lines.add(
          'Raw label: $debugTopLabel, score: ${(debugModelScore * 100).toStringAsFixed(0)}%',
        );
      }
      if (debugGreenRatio > 0) {
        lines.add(
          'Green ratio: ${(debugGreenRatio * 100).toStringAsFixed(0)}%',
        );
      }

      if (usedReferenceMatch) {
        lines.add(
          'Decision: accepted by healthy reference match ($referenceCount refs, ${(referenceSimilarity * 100).toStringAsFixed(0)}%)',
        );
      } else if (usedGreenFallback) {
        lines.add('Decision: accepted by model green fallback');
      }
    }

    return lines.isEmpty ? null : lines.join('\n');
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

    _syncLegacyPendingResults();
    unawaited(_warmAnalyzers());
  }

  Future<void> _syncLegacyPendingResults() async {
    try {
      await OfflineSyncService.instance.syncPending();
    } catch (e) {
      debugPrint('Legacy pending sync failed: $e');
    }
  }

  Future<void> _warmAnalyzers() async {
    try {
      await Future.wait<void>([
        YoloDetector.instance.loadModel(),
        CornLeafMatcher.instance.loadReferences(),
      ]);
      debugPrint('Analyzers warmed successfully');
    } catch (e) {
      debugPrint('Analyzer warmup failed: $e');
    }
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
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      return;
    }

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
          MaterialPageRoute(builder: (_) => const AuthWrapper()),
        );
      }
    }
  }

  Future<void> _showThemeDialog() async {
    final appState = App.of(context);
    if (appState == null) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Choose Theme'),
          content: const Text('Select Light or Dark mode.'),
          actions: [
            TextButton(
              onPressed: () async {
                await appState.setThemeMode(ThemeMode.light);
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                _closeDrawer();
              },
              child: const Text('Light'),
            ),
            TextButton(
              onPressed: () async {
                await appState.setThemeMode(ThemeMode.dark);
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                _closeDrawer();
              },
              child: const Text('Dark'),
            ),
          ],
        );
      },
    );
  }

  double _uiScale(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;

    if (!isTablet) return 1.0;
    return isLandscape ? 0.88 : 0.92;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final screenHeight = size.height;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;
    final uiScale = _uiScale(context);
    final contentMaxWidth = isTablet ? (isLandscape ? 760.0 : 640.0) : 560.0;
    final horizontalPadding = isTablet ? (isLandscape ? 20.0 : 24.0) : 30.0;
    final topSpacing = (60 * uiScale).clamp(34.0, 60.0).toDouble();
    final status = inferenceResult?['status'] as String?;
    final colorScheme = Theme.of(context).colorScheme;
    final onSurface = colorScheme.onSurface;
    final currentUser = FirebaseAuth.instance.currentUser;
    final isGuest = currentUser == null;

    return AppLoadingOverlay(
      isLoading: _isAnalyzing,
      message: 'Analyzing image...',
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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
            SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: contentMaxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(height: topSpacing),
                        Container(
                          width: 130 * uiScale,
                          height: 130 * uiScale,
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF1E9B31).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Icon(
                            Icons.eco,
                            color: const Color(0xFF1E9B31),
                            size: 90 * uiScale,
                          ),
                        ),
                        SizedBox(height: 40 * uiScale),
                        Text(
                          "Upload or Capture\nCorn Leaf Image",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 24 * uiScale,
                            fontWeight: FontWeight.w900,
                            color: colorScheme.onSurface,
                            letterSpacing: -0.5,
                            height: 1.2,
                          ),
                        ),
                        SizedBox(height: 15 * uiScale),
                        Text(
                          "Choose an option below",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15 * uiScale,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        SizedBox(height: 8 * uiScale),
                        Text(
                          "Upload the photo",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12 * uiScale,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        SizedBox(height: 50 * uiScale),
                        SizedBox(
                          width: double.infinity,
                          child: UploadButton(
                            onPressed: () => _pickAndAnalyzeImage(false),
                          ),
                        ),
                        SizedBox(height: 20 * uiScale),
                        SizedBox(
                          width: double.infinity,
                          child: CameraButton(
                            onPressed: () => _pickAndAnalyzeImage(true),
                          ),
                        ),
                        SizedBox(height: 20 * uiScale),
                        SizedBox(height: 12 * uiScale),
                        ImageDisplay(
                          imageFile: imageFile,
                          classLabel: _isAnalyzing ? null : (status ?? ''),
                          confidence: inferenceResult != null
                              ? (inferenceResult!['confidence'] as double?) ??
                                  0.0
                              : 0.0,
                          extraInfo: _buildAnalysisExtraInfo(),
                          isLoading: _isAnalyzing,
                        ),
                        if (!_isAnalyzing && status != null)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                                35 * uiScale, 18 * uiScale, 35 * uiScale, 0),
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
                        SizedBox(height: 12 * uiScale),
                        Column(
                          children: [
                            Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 20 * uiScale),
                              child: Container(
                                width: double.infinity,
                                height: 1,
                                color: const Color(0xFFE0E0E0),
                              ),
                            ),
                            SizedBox(height: 6 * uiScale),
                            const ResultsSection(),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_isDrawerOpen)
              GestureDetector(
                onTap: _closeDrawer,
                child: AnimatedOpacity(
                  opacity: _isDrawerOpen ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 300),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.4),
                  ),
                ),
              ),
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
                          color: colorScheme.surface,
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
                                    Text(
                                      isGuest ? 'Guest Menu' : 'Menu',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isGuest
                                          ? 'You are browsing without an account'
                                          : (currentUser.email ??
                                              'Signed in account'),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Spacer(),
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(Icons.person),
                                title: Text(
                                  "Profile",
                                  style: TextStyle(
                                    color: onSurface,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.of(context).pushNamed('/profile');
                                  _closeDrawer();
                                },
                              ),
                              ListTile(
                                leading: const Icon(Icons.notifications),
                                title: Text(
                                  "Notifications",
                                  style: TextStyle(
                                    color: onSurface,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.of(context)
                                      .pushNamed('/notification_preferences');
                                  _closeDrawer();
                                },
                              ),
                              ListTile(
                                leading: const Icon(Icons.dark_mode),
                                title: Text(
                                  "Theme",
                                  style: TextStyle(
                                    color: onSurface,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                onTap: _showThemeDialog,
                              ),
                              const SizedBox(height: 6),
                              ListTile(
                                leading: Icon(
                                    isGuest ? Icons.login : Icons.logout,
                                    color: Colors.red),
                                title: Text(
                                  isGuest ? "Login" : "Logout",
                                  style: const TextStyle(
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
                                  color: Colors.black.withValues(alpha: 0.2),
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
      ),
    );
  }
}
