import 'package:flutter/material.dart';

class UploadButton extends StatelessWidget {
  final VoidCallback? onPressed;
  const UploadButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      icon: const Icon(Icons.upload),
      label: const Text("Upload Photo"),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(double.infinity, 50),
      ),
      onPressed: onPressed,
    );
  }
}
