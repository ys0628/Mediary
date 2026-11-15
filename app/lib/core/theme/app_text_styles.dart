import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();
  // 검색, 상세정보, 약 추가하기, 약 정보 확인, 내 약 추가하기
  static const appBarTitle = TextStyle(
    fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.textTitle);
  // 복약캘린더, 내 약, , 약을 찾아볼까요?
  static const pageTitle = TextStyle(
    fontSize: 28, fontWeight: FontWeight.w600, color: AppColors.textPrimary);
  // 안녕하세요!, 상세정보와 약 정보 확인 화면의 '타이레놀정 500mg', 내 약 추가하기 화면 위쪽 카드의 '타이레놀정 500mg'
  static const drugTitle = TextStyle(
    fontSize: 24, fontWeight: FontWeight.w500, color: AppColors.textPrimary);
  // 검색 결과의 '타이레놀정 500mg', 홈과 내 약 목록의 '판피린 티정', '비타민D 1,000IU', 캘린더 아래 약 목록
  static const itemTitle = TextStyle(
    fontSize: 16, fontWeight: FontWeight.w500, color: AppColors.textPrimary);
  // '스캔/사진으로 찾기', '약 이름으로 찾기' 등 일반 설명 글자와 소제목 
  static const body = TextStyle(
    fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.textTitle);
  // (15)'두통 · 발열', '오전 8:00 · 1정', '하루 3번 · 10.10 ~ 10.16', '종합 감기약'
  static const caption = TextStyle(
    fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.textSecondary);
  // (18) 복용법과 주의사항 설명부분, 복용기간의 시작일,종료일
  static const captionLarge = TextStyle(
    fontSize: 18, fontWeight: FontWeight.w500, color: AppColors.textSecondary);
  // '내 약 추가하기', '등록하기',' 자세히 보기', '네, 이약이 맞아요','다시 선택하기','다른 약 다시 찾기'
  static const button = TextStyle(
    fontSize: 20, fontWeight: FontWeight.w500);
  // 내 약 화면 통계 카드의 '85%'
  static const stat = TextStyle(
    fontSize: 36, fontWeight: FontWeight.w700, color: AppColors.textTitle);
  // 홈, 내약,복약캘린더(하단바 탭 이름)
  static const navLabel = TextStyle(
    fontSize: 15, fontWeight: FontWeight.w500);
  // 약 정보 확인의 설명 부분
  static const infoValue = TextStyle(
    fontSize: 18, fontWeight: FontWeight.w500, color: AppColors.textPrimary);
}