import 'dart:io';

import 'package:flutter/material.dart';

import 'front-end/analysis_result_pageFE.dart';
import 'home_page.dart';

/// Back-end/controller wrapper for the analysis result screen.
///
/// This keeps navigation consistent: both the left arrow ("<"/back)
/// and "Analyzed Another Image" take the user back to HomePage.
class AnalysisResultsPage extends StatelessWidget {
  final File imageFile;
  final String diseaseName;

  const AnalysisResultsPage({
    super.key,
    required this.imageFile,
    required this.diseaseName,
  });

  @override
  Widget build(BuildContext context) {
    return AnalysisResultPageFE(
      imageFile: imageFile,
      diseaseName: diseaseName,
      onAnalyzedAnotherImage: () {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomePage()),
        );
      },
      onBackToHome: () {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomePage()),
        );
      },
    );
  }
}
