import 'package:flutter/material.dart';
import '../../widgets/upload_button.dart';
import '../../widgets/camera_button.dart';

class HomePageFE extends StatelessWidget {
  const HomePageFE({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF3BA745), // Matches Login/Register
        elevation: 0,
        centerTitle: true,
        title: const Text(
          "Corn Leaf Disease Detection",
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(), // Prevents scroll stretching
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 35.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 60),

              // Consistent Leaf Logo from Login/Register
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

              // Headings
              const Text(
                "Upload or Capture a\nCorn Leaf Image",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                  letterSpacing: -0.5,
                  height: 1.2, // Tighter line height for multiline heading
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

              // Widget Buttons (Wrapped in SizedBox to stretch them nicely if needed)
              const SizedBox(
                width: double.infinity,
                child: UploadButton(),
              ),
              
              const SizedBox(height: 20),
              
              const SizedBox(
                width: double.infinity,
                child: CameraButton(),
              ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}