import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'channel_tab.dart';

/// Screen bao bọc ChannelTab với Thanh tiêu đề AppBar và Hỗ trợ Thao tác Vuốt ngang từ trái sang phải để quay lại.
class ChannelTabScreen extends StatelessWidget {
  const ChannelTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        // Thao tác vuốt ngang từ trái sang phải (primaryVelocity > 200) để quay về Cài đặt
        if (details.primaryVelocity != null && details.primaryVelocity! > 200) {
          HapticFeedback.lightImpact();
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F5FA),
        appBar: AppBar(
          backgroundColor: const Color(0xFFFACC15),
          elevation: 0,
          leading: Semantics(
            button: true,
            label: 'Nút Quay lại Cài đặt',
            hint: 'Chạm hai lần để trở về trang Cài đặt',
            child: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF111827)),
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).pop();
              },
            ),
          ),
          title: Text(
            'Kênh nội dung',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF111827),
            ),
          ),
          centerTitle: false,
        ),
        body: const ChannelTab(),
      ),
    );
  }
}
