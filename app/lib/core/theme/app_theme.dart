import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

/// 앱 전체 테마. main.dart 의 MaterialApp(theme: AppTheme.light) 로 연결한다.
class AppTheme {
  AppTheme._();

  // 카드, 버튼 공통 모서리 반경
  static const double _radius = 20.0;

  // 큰 버튼 높이
  static const double _buttonHeight = 67.0;

  static ThemeData get light => ThemeData(
        useMaterial3: true,

        // 폰트를 pubspec.yaml 에 등록한 뒤 주석 해제 (예: Pretendard)
        // fontFamily: 'Pretendard',

        // ── 색상 ─────────────────────────────────────────────
        // fromSeed 로 기본 색 체계를 만든 뒤, 피그마 값은 직접 덮어쓴다.
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          onPrimary: AppColors.onPrimary,
          surface: AppColors.surface,
          onSurface: AppColors.textPrimary,
          error: AppColors.error,
        ),

        // 모든 화면의 바탕색 (연한 민트)
        scaffoldBackgroundColor: AppColors.background,

        // ── 글자 ─────────────────────────────────────────────
        // Text 위젯에 스타일을 따로 안 주면 bodyMedium 이 기본으로 쓰인다.
        // 그래서 기본 글자를 무난한 itemTitle(네이비)로 연결해 둔다.
        textTheme: const TextTheme(
          headlineMedium: AppTextStyles.pageTitle, // 큰 화면 제목
          titleLarge: AppTextStyles.appBarTitle, //   상단바 제목
          titleMedium: AppTextStyles.itemTitle, //    목록의 약 이름
          bodyLarge: AppTextStyles.itemTitle, //      기본 글자
          bodyMedium: AppTextStyles.itemTitle, //     기본 글자 (Text 기본값)
          bodySmall: AppTextStyles.caption, //        회색 보조 글자
          labelLarge: AppTextStyles.button, //        버튼 글자
        ),

        // ── 상단바 (뒤로가기 + 제목) ─────────────────────────────
        // 배경과 같은 색으로 두고 그림자를 없앤다.
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textTitle, // 뒤로가기 아이콘 색
          titleTextStyle: AppTextStyles.appBarTitle,
          elevation: 0,
          scrolledUnderElevation: 0, // 스크롤해도 색이 바뀌지 않게
          centerTitle: false,
        ),

        // ── 카드 ─────────────────────────────────────────────
        // 흰 배경 + 연한 민트 테두리 (약 카드, 검색창, 캘린더 판 등)
        cardTheme: CardThemeData(
          color: AppColors.surface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_radius),
            side: const BorderSide(color: AppColors.border),
          ),
        ),

        // ── 버튼 ─────────────────────────────────────────────
        // 초록으로 채운 버튼: 내 약에 추가하기, 등록하기, 자세히 보기 등
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.onPrimary, // 글자색 (흰색)
            textStyle: AppTextStyles.button,
            elevation: 0,
            // Row 안에서 쓰면 에러가 나니, 그때는 Expanded 로 감싸기
            minimumSize: const Size(double.infinity, _buttonHeight),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_radius),
            ),
          ),
        ),

        // 테두리만 있는 버튼: 다시 선택하기, 다른 약 다시 찾기
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.textTitle, // 글자색
            textStyle: AppTextStyles.button,
            side: const BorderSide(color: AppColors.primary),
            minimumSize: const Size(double.infinity, _buttonHeight),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_radius),
            ),
          ),
        ),

        // ── 하단바 ───────────────────────────────────────────
        // 선택된 탭만 초록, 나머지는 회색. 선택 배경(알약 모양)은 투명으로 끈다.
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: AppColors.surface,
          indicatorColor: Colors.transparent,
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? AppColors.primary : AppColors.textSecondary,
            );
          }),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return AppTextStyles.navLabel.copyWith(
              color: selected ? AppColors.primary : AppColors.textSecondary,
            );
          }),
        ),

        // ── 구분선 ───────────────────────────────────────────
        dividerTheme: const DividerThemeData(color: AppColors.border),
      );
}