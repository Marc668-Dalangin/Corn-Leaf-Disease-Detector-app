import 'dart:io';
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../widgets/camera_button.dart';

import '../../widgets/image_display.dart';
import '../../widgets/upload_button.dart';
import '../../widgets/app_loading_overlay.dart';

import 'analysis_result_pageFE.dart';
import '../login_page.dart';
import 'history_pageFE.dart';
import 'notification_preferences_pageFE.dart';
import 'profile_pageFE.dart';
import 'trash_pageFE.dart';

import '../../storage/offline_analysis_storage.dart';
import '../../storage/offline_image_store.dart';
import '../../storage/offline_sync_service.dart';
import '../../services/analysis_result_view_model.dart';
import '../../services/detection_annotation_service.dart';
import '../../services/detection_image_upload_service.dart';
import '../../services/guest_session_service.dart';
import '../../services/object_detector.dart';
import '../../services/yolo_detector.dart';
import '../../data/disease_data.dart';

class HomePageFE extends StatefulWidget {
  const HomePageFE({super.key});

  @override
  State<HomePageFE> createState() => _HomePageFEState();
}

class _HomePageFEState extends State<HomePageFE> {
  int _selectedTabIndex = 0;

  File? imageFile;
  ImageAnalysisResult? analysisResult;
  bool _isAnalyzing = false;
  bool _isPickingImage = false;
  int? _analysisDurationMs;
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
      try {
        DetectionImageUploadService.validateImageExtension(
          selectedImageFile.path,
        );
      } on FormatException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error.message.toString())),
          );
        }
        return;
      }

      setState(() {
        imageFile = null;
        analysisResult = null;
        _isAnalyzing = true;
      });

      await Future<void>.delayed(Duration.zero);

      final stopwatch = Stopwatch()..start();
      debugPrint('Image analysis started for ${selectedImageFile.path}');

      final minimumAnalysisDuration = const Duration(seconds: 2);
      final ImageAnalysisResult? result = await YoloDetector.instance
          .analyzeImageWithFallback(selectedImageFile, verbose: true);

      final bool isAccepted =
          result != null ? AnalysisResultViewModel.isAccepted(result) : false;
      final String predicted = result != null
          ? AnalysisResultViewModel.resolveDisplayName(result)
          : 'Not Corn Leaf';
      final double confidence = result?.confidence ?? 0.0;
      ObjectDetectionResult? objectDetectionResult;
      File? annotatedImageFile;
      String? objectDetectionError;
      String? annotationError;
      try {
        objectDetectionResult =
            await ObjectDetector.instance.detect(selectedImageFile);
        final renderedImage =
            await DetectionAnnotationService.instance.createAnnotatedImage(
          sourceImage: selectedImageFile,
          detections: objectDetectionResult.detections,
          classificationLabel: predicted,
          classificationConfidence: result?.topLabelConfidence,
        );
        if (renderedImage.path != selectedImageFile.path) {
          annotatedImageFile = renderedImage;
        }
      } catch (error, stackTrace) {
        debugPrint('[HomePageFE] Detection annotation failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        if (objectDetectionResult == null) {
          objectDetectionError = error.toString();
        } else {
          annotationError = error.toString();
        }
      }

      stopwatch.stop();
      final elapsed = stopwatch.elapsed;
      if (elapsed < minimumAnalysisDuration) {
        await Future<void>.delayed(minimumAnalysisDuration - elapsed);
      }
      final analysisDuration = stopwatch.elapsedMilliseconds;

      if (!mounted) return;

      setState(() {
        imageFile = selectedImageFile;
        analysisResult = result;
        _isAnalyzing = false;
        _analysisDurationMs = analysisDuration;
      });

      Future<void>? saveFuture;
      Future<void> saveOnce() => saveFuture ??= _saveAnalysisResultToJson(
            annotatedImageFile ?? selectedImageFile,
            predicted,
            confidence,
            secondaryDiseaseName: result?.secondaryResult == null
                ? null
                : YoloDetector.singleModelLabelToDisplayName(
                    result!.secondaryResult!.label,
                  ),
            secondaryConfidence: result?.secondaryResult?.confidence,
          );
      final isGuest = GuestSessionService.instance.isGuest;
      if (isAccepted && !isGuest) {
        if (objectDetectionResult?.detections.isNotEmpty == true &&
            annotatedImageFile == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Result was not saved because its detected boxes could not '
                'be embedded in the image: ${annotationError ?? 'unknown error'}',
              ),
            ),
          );
        } else {
          unawaited(saveOnce());
        }
      }

      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AnalysisResultPageFE(
              imageFile: selectedImageFile,
              analysisResult: result,
              diseaseName: predicted,
              objectDetectionResult: objectDetectionResult,
              objectDetectionError: objectDetectionError,
              annotationError: annotationError,
              annotatedImageFile: annotatedImageFile,
              onAnalyzedAnotherImage: _resetToHome,
              onBackToHome: _resetToHome,
              allowSaving: !isGuest,
            ),
          ),
        );
        if (result?.status == YoloDetector.blurRejectedStatus) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result?.message ?? YoloDetector.severeBlurMessage),
              duration: const Duration(seconds: 5),
            ),
          );
        }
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
    } finally {
      _isPickingImage = false;
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
      }
    }
  }

  Future<void> _saveAnalysisResultToJson(
    File imageFile,
    String diseaseName,
    double confidence,
    {
    String? secondaryDiseaseName,
    double? secondaryConfidence,
  }
  ) async {
    if (GuestSessionService.instance.isGuest) return;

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
      var localImagePath = imageFile.path;
      try {
        localImagePath = await OfflineImageStore.instance
            .saveImageFile(sourceImage: imageFile, uid: uid);
      } catch (error, stackTrace) {
        debugPrint('Could not cache detection image locally: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      final diseaseDetails = DiseaseData.forName(diseaseName).en;

      await OfflineAnalysisStorage.instance.insertPending(
        uid: uid,
        diseaseName: diseaseName,
        confidence: confidence,
        secondaryDiseaseName: secondaryDiseaseName,
        secondaryConfidence: secondaryConfidence,
        localImagePath: localImagePath,
        symptoms: diseaseDetails.symptoms,
        recommendations: diseaseDetails.management,
      );

      var isOnline = false;
      try {
        final connectivityResults = await Connectivity().checkConnectivity();
        final hasNetworkConnection = connectivityResults.any(
          (result) =>
              result == ConnectivityResult.wifi ||
              result == ConnectivityResult.mobile ||
              result == ConnectivityResult.ethernet,
        );
        isOnline = hasNetworkConnection &&
            await OfflineSyncService.instance.hasInternetAccess();
      } catch (error, stackTrace) {
        debugPrint('Could not check internet connectivity: $error');
        debugPrintStack(stackTrace: stackTrace);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isOnline
                  ? 'Saved to phone. Syncing online...'
                  : 'Saved offline. Will upload when online.',
            ),
          ),
        );
      }
      unawaited(_syncPendingInBackground());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save result: $e')),
        );
      }
    }
  }

  Future<void> _syncPendingInBackground() async {
    try {
      final syncService = OfflineSyncService.instance;
      if (!await syncService.hasInternetAccess()) return;
      await syncService.syncPendingRecords();
    } catch (error, stackTrace) {
      debugPrint('Cloud sync failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  void _resetToHome() {
    setState(() {
      imageFile = null;
      analysisResult = null;
      _isAnalyzing = false;
      _analysisDurationMs = null;
    });
  }

  String? _buildAnalysisExtraInfo() {
    if (analysisResult == null && _analysisDurationMs == null) {
      return null;
    }

    final lines = <String>[];
    if (_analysisDurationMs != null) {
      lines.add('Processed in ${_analysisDurationMs!} ms');
    }

    if (analysisResult != null) {
      lines.add(
        'Model label: ${analysisResult!.topLabel} (${(analysisResult!.topLabelConfidence * 100).toStringAsFixed(0)}%)',
      );
    }

    return lines.isEmpty ? null : lines.join('\n');
  }

  @override
  void initState() {
    super.initState();
    _syncLegacyPendingResults();
    unawaited(_warmAnalyzers());
  }

  Future<void> _syncLegacyPendingResults() async {
    try {
      await OfflineSyncService.instance.syncPendingRecords();
    } catch (e) {
      debugPrint('Legacy pending sync failed: $e');
    }
  }

  Future<void> _warmAnalyzers() async {
    try {
      await YoloDetector.instance
          .loadModel()
          .timeout(const Duration(seconds: 4));
      debugPrint('Analyzers warmed successfully');
    } catch (e) {
      debugPrint('Analyzer warmup failed: $e');
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _handleLogout() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || currentUser.isAnonymous) {
      await _signOutAndNavigateToLogin();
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
      await _signOutAndNavigateToLogin();
    }
  }

  Future<void> _signOutAndNavigateToLogin() async {
    await FirebaseAuth.instance.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isGuest', false);
    await prefs.remove('user_token');
    await prefs.remove('user_id');
    GuestSessionService.instance.exitGuestMode();

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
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
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;
    final uiScale = _uiScale(context);
    final contentMaxWidth = isTablet ? (isLandscape ? 760.0 : 640.0) : 560.0;
    final horizontalPadding = isTablet ? (isLandscape ? 20.0 : 24.0) : 30.0;
    final topSpacing = (60 * uiScale).clamp(34.0, 60.0).toDouble();
    final status = analysisResult?.status;
    final colorScheme = Theme.of(context).colorScheme;
    return AppLoadingOverlay(
      isLoading: _isAnalyzing,
      message: 'Analyzing image... Please wait a moment for a reliable result.',
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: _selectedTabIndex == 0
            ? AppBar(
                automaticallyImplyLeading: false,
                backgroundColor: const Color(0xFF2F7F39),
                elevation: 0,
                centerTitle: true,
                title: const Text(
                  "",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.logout, color: Colors.white),
                    tooltip: 'Logout',
                    onPressed: _handleLogout,
                  ),
                ],
              )
            : null,
        body: IndexedStack(
          index: _selectedTabIndex,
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
                          child: Image.asset(
                            'assets/logo/corn_leaf_logo.png',
                            width: 90 * uiScale,
                            height: 90 * uiScale,
                            fit: BoxFit.contain,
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
                          confidence: analysisResult?.confidence ?? 0.0,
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
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 20 * uiScale,
                          ),
                          child: Container(
                            width: double.infinity,
                            height: 1,
                            color: const Color(0xFFE0E0E0),
                          ),
                        ),
                        SizedBox(height: 18 * uiScale),
                        Card(
                          margin: EdgeInsets.symmetric(
                            horizontal: 20 * uiScale,
                          ),
                          child: ListTile(
                            leading: const Icon(Icons.history),
                            title: const Text('View Detection History'),
                            trailing: const Icon(Icons.arrow_forward_ios),
                            onTap: () => setState(() => _selectedTabIndex = 1),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const HistoryPageFE(),
            const ProfilePageFE(),
            const NotificationPreferencesPageFE(),
            const TrashPageFE(),
          ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _selectedTabIndex,
          type: BottomNavigationBarType.fixed,
          onTap: (index) => setState(() => _selectedTabIndex = index),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
            BottomNavigationBarItem(
              icon: Icon(Icons.history),
              label: 'History',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings),
              label: 'Settings',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.notifications),
              label: 'Notifications',
            ),
            BottomNavigationBarItem(icon: Icon(Icons.delete), label: 'Trash'),
          ],
        ),
      ),
    );
  }
}
