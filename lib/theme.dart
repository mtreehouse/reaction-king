import 'package:flutter/material.dart';

/// 원본처럼 깔끔한 색: 검은 바탕, 어두운 회색 게임판, 원색 버튼.
class AppColors {
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF1B1B1B);
  static const text = Color(0xFFF2F2F2);
  static const muted = Color(0xFF9A9A9A);

  /// 가운데 게임판. 원본처럼 어두운 회색(40,40,40)이고, 미니게임은 이 위에 그린다.
  static const board = Color(0xFF282828);

  /// 판보다 어두운 칸·바탕
  static const bg1 = Color(0xFF161616);

  /// 판보다 밝은 칸·바탕
  static const bg2 = Color(0xFF3A3A3A);
  static const players = [
    Color(0xFFE53950), // P1 빨강
    Color(0xFF2F86EB), // P2 파랑
    Color(0xFF34B65A), // P3 초록
    Color(0xFFF5C518), // P4 노랑
  ];
}
