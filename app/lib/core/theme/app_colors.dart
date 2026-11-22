import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // 브랜드
  static const primary = Color(0xFF38A88D);
  static const primaryLight = Color(0xFFE0F4ED);
  static const onPrimary = Color(0xFFFFFFFF);

  // 배경 / 표면
  static const background = Color(0xFFF4FAF7);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0x8038A88D);  //primary 50% 투명도
  static const imageBackground = Color(0xFFE9E9E9);

  // 텍스트
  static const textPrimary = Color(0xFF01153B);
  static const textSecondary = Color(0xFF9A9BA0);
  static const textTitle = Color(0xFF0E4054); 

  // 상태
  static const statusDone = Color(0xFF38A88D);
  static const statusPending = Color(0xFFFFBC5D);
  static const today = Color(0xFF000000);
  static const warning = Color(0xFFFFBC5D);
  static const warningLight = Color(0xFFFFF4D6); 
  static const warningText = Color(0xFF745F41);
  static const error = Color(0xFFE05D5D);
}