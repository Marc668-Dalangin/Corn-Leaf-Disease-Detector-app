import 'package:flutter/material.dart';

import '../../widgets/results_section.dart';

class HistoryPageFE extends StatelessWidget {
  const HistoryPageFE({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Detection History'),
      ),
      body: SafeArea(
        child: ResultsSection(),
      ),
    );
  }
}
