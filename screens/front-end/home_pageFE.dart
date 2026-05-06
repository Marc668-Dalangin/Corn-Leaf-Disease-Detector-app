import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/yolo_service.dart';
import '../../widgets/upload_button.dart';
import '../../widgets/camera_button.dart';
import '../../widgets/image_display.dart';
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

  late YoloService yoloService;
  File? imageFile;
  Map<String, dynamic>? inferenceResult;
  bool isInferenceLoading = false;

  Future<void> _pickAndAnalyzeImage(bool useCamera) async {
    final picker = ImagePicker();
    final XFile? pickedFile = await (useCamera
        ? picker.pickImage(source: ImageSource.camera)
        : picker.pickImage(source: ImageSource.gallery));

    if (pickedFile == null) return;

    setState(() {
      isInferenceLoading = true;
      inferenceResult = null;
      imageFile = File(pickedFile.path);
    });

    try {
      final result = await yoloService.runInference(imageFile!);
      setState(() {
        inferenceResult = result;
        isInferenceLoading = false;
      });
    } catch (e) {
      setState(() {
        isInferenceLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Inference error: $e')));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _drawerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(-1.0, 0.0), end: Offset.zero).animate(
          CurvedAnimation(parent: _drawerController, curve: Curves.easeInOut),
        );

    yoloService = YoloService();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await yoloService.loadModel();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Failed to load model: $e')));
        }
      }
    });
  }

  @override
  void dispose() {
    yoloService.dispose();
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
        content: const Text("Are you sure you want to logout?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text("Logout", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await FirebaseAuth.instance.signOut();

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF3BA745),
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: _openDrawer,
          tooltip: 'Open menu',
        ),
        title: const Text(
          "Corn Leaf Disease Detection",
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Stack(
        children: [
          // ── Main content ──────────────────────────────────────────────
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
                    "Upload or Capture a\nCorn Leaf Image",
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
                  Text(
                    "Choose an option below to analyze the leaf for diseases.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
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
                  ImageDisplay(
                    imageFile: imageFile,
                    classLabel: inferenceResult?['className'],
                    confidence: inferenceResult?['confidence'],
                    isLoading: isInferenceLoading,
                  ),
                ],
              ),
            ),
          ),

          // ── Scrim ─────────────────────────────────────────────────────
          if (_isDrawerOpen)
            GestureDetector(
              onTap: _closeDrawer,
              child: AnimatedOpacity(
                opacity: _isDrawerOpen ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: Container(color: Colors.black.withOpacity(0.4)),
              ),
            ),

          // ── Sliding drawer panel ──────────────────────────────────────
          SlideTransition(
            position: _slideAnimation,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 260 + 28, // drawer width + arrow tab width
                height: double.infinity,
                child: Stack(
                  children: [
                    // Drawer body
                    Material(
                      elevation: 8,
                      child: Container(
                        width: 260,
                        height: double.infinity,
                        color: Colors.white,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Drawer header (no arrow here anymore)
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

                            // Add more menu items here as needed
                            const Spacer(),

                            // Logout button
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(
                                Icons.logout,
                                color: Colors.red,
                              ),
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

                    // ← Close arrow tab — vertically centered at the right edge
                    Positioned(
                      left: 260, // flush against the right edge of the drawer
                      top: screenHeight / 2 - 30, // vertically centered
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
