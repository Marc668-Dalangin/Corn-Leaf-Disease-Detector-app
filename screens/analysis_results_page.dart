import 'dart:io';

import 'package:flutter/material.dart';

import 'front-end/analysis_result_pageFE.dart';
import 'home_page.dart';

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
      onSaveResult: () async {},
    );
  }
}
