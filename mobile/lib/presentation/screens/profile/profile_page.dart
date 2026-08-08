import 'package:flutter/material.dart';
import '../home/home_page.dart';

/// Legacy ProfilePageWidget redirecting to HomePageWidget (Settings Tab)
class ProfilePageWidget extends StatelessWidget {
  const ProfilePageWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return const HomePageWidget();
  }
}
