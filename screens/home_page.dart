import 'package:flutter/material.dart';
// Import the frontend UI
import 'front-end/home_pageFE.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    // Currently just returning the static UI.
    // Future back-end logic, states, and functions will be handled 
    // in this file and passed down to HomePageFE as arguments.
    return const HomePageFE();
  }
}