import 'package:flutter/material.dart';

/// 全局配色：明亮、温暖、适合儿童阅读的橙蓝绿主色系。
/// 所有页面统一从这里取色，避免各页面颜色不一致。
class AppColors {
  AppColors._();

  static const Color bg = Color(0xFFFFFBF5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF2B2A3D);
  static const Color muted = Color(0xFF8A879C);
  static const Color line = Color(0xFFF1ECE4);

  static const Color orange = Color(0xFFFF8A3D);
  static const Color orangeDeep = Color(0xFFF97316);
  static const Color orangeSoft = Color(0xFFFFE9D9);

  static const Color blue = Color(0xFF4A9EFF);
  static const Color blueSoft = Color(0xFFE3F0FF);

  static const Color green = Color(0xFF2FBF71);
  static const Color greenSoft = Color(0xFFDFF6E9);

  static const Color yellow = Color(0xFFFFC53D);
  static const Color yellowSoft = Color(0xFFFFF3D1);

  static const Color purple = Color(0xFF9B7BFF);
  static const Color purpleSoft = Color(0xFFEEE7FF);

  static const Color pink = Color(0xFFFF7AA2);
  static const Color pinkSoft = Color(0xFFFFE4EC);

  static const Color navy = Color(0xFF2B2A3D);

  /// 学习进度条 / 图表使用的渐变。
  static const LinearGradient warmGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFA45C), Color(0xFFFF7A59)],
  );

  static const LinearGradient sunshineGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFC85A), Color(0xFFFF9A4D)],
  );

  static const LinearGradient skyGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6FB6FF), Color(0xFF4A7DFF)],
  );

  static const LinearGradient mintGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF57D68D), Color(0xFF22B573)],
  );

  static const LinearGradient grapeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFB79CFF), Color(0xFF8A6BFF)],
  );

  static const LinearGradient peachGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFA0BE), Color(0xFFFF6F9C)],
  );
}

/// 卡片统一的柔和投影，营造「贴纸」般的轻量感。
class AppShadows {
  AppShadows._();

  static List<BoxShadow> get card => [
    BoxShadow(
      color: AppColors.ink.withValues(alpha: 0.06),
      blurRadius: 24,
      offset: const Offset(0, 10),
    ),
  ];

  static List<BoxShadow> get soft => [
    BoxShadow(
      color: AppColors.ink.withValues(alpha: 0.04),
      blurRadius: 14,
      offset: const Offset(0, 6),
    ),
  ];
}

/// 五大频道的视觉语言：颜色、图标、一句给孩子看的说明。
class CategoryStyle {
  const CategoryStyle({
    required this.color,
    required this.softColor,
    required this.gradient,
    required this.icon,
    required this.emoji,
    required this.englishName,
    required this.slogan,
  });

  final Color color;
  final Color softColor;
  final LinearGradient gradient;
  final IconData icon;
  final String emoji;
  final String englishName;
  final String slogan;

  /// 用频道 key 取视觉样式，未知 key 时退回橙色，保证清单可扩展不崩溃。
  static CategoryStyle of(String key) {
    switch (key) {
      case 'song':
        return const CategoryStyle(
          color: AppColors.orange,
          softColor: AppColors.orangeSoft,
          gradient: AppColors.warmGradient,
          icon: Icons.music_note_rounded,
          emoji: '🎵',
          englishName: 'English Songs',
          slogan: '磨耳朵 · 开口唱',
        );
      case 'animation':
        return const CategoryStyle(
          color: AppColors.blue,
          softColor: AppColors.blueSoft,
          gradient: AppColors.skyGradient,
          icon: Icons.movie_rounded,
          emoji: '🎬',
          englishName: 'Cartoons',
          slogan: '看动画 · 学表达',
        );
      case 'picturebook':
        return const CategoryStyle(
          color: AppColors.green,
          softColor: AppColors.greenSoft,
          gradient: AppColors.mintGradient,
          icon: Icons.menu_book_rounded,
          emoji: '📚',
          englishName: 'Story Books',
          slogan: '读故事 · 认单词',
        );
      case 'textbook':
        return const CategoryStyle(
          color: AppColors.purple,
          softColor: AppColors.purpleSoft,
          gradient: AppColors.grapeGradient,
          icon: Icons.school_rounded,
          emoji: '🏫',
          englishName: 'Textbooks',
          slogan: '跟课本 · 稳提升',
        );
      case 'parentchild':
        return const CategoryStyle(
          color: AppColors.pink,
          softColor: AppColors.pinkSoft,
          gradient: AppColors.peachGradient,
          icon: Icons.family_restroom_rounded,
          emoji: '👨‍👩‍👧',
          englishName: 'Family Time',
          slogan: '一起说 · 一起玩',
        );
      default:
        return const CategoryStyle(
          color: AppColors.orange,
          softColor: AppColors.orangeSoft,
          gradient: AppColors.warmGradient,
          icon: Icons.auto_awesome_rounded,
          emoji: '✨',
          englishName: 'Explore',
          slogan: '快乐学英语',
        );
    }
  }

  /// 清单里的 icon 字段是字符串，这里映射成 Flutter 图标。
  static IconData iconOf(String name) {
    switch (name) {
      case 'music_note':
        return Icons.music_note_rounded;
      case 'movie':
        return Icons.movie_rounded;
      case 'menu_book':
        return Icons.menu_book_rounded;
      case 'school':
        return Icons.school_rounded;
      case 'family_restroom':
        return Icons.family_restroom_rounded;
      default:
        return Icons.auto_awesome_rounded;
    }
  }
}

ThemeData buildAppTheme() {
  final ColorScheme scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.orange,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.orange,
        secondary: AppColors.blue,
        surface: AppColors.surface,
        onSurface: AppColors.ink,
      );

  final TextTheme baseText = ThemeData.light().textTheme;
  final TextTheme textTheme = baseText.copyWith(
    displaySmall: baseText.displaySmall?.copyWith(
      fontWeight: FontWeight.w800,
      color: AppColors.ink,
      letterSpacing: -0.5,
    ),
    headlineMedium: baseText.headlineMedium?.copyWith(
      fontWeight: FontWeight.w800,
      color: AppColors.ink,
      letterSpacing: -0.4,
    ),
    headlineSmall: baseText.headlineSmall?.copyWith(
      fontWeight: FontWeight.w800,
      color: AppColors.ink,
    ),
    titleLarge: baseText.titleLarge?.copyWith(
      fontWeight: FontWeight.w800,
      color: AppColors.ink,
    ),
    titleMedium: baseText.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
    ),
    bodyLarge: baseText.bodyLarge?.copyWith(color: AppColors.ink, height: 1.45),
    bodyMedium: baseText.bodyMedium?.copyWith(
      color: AppColors.ink,
      height: 1.45,
    ),
    bodySmall: baseText.bodySmall?.copyWith(
      color: AppColors.muted,
      height: 1.4,
    ),
    labelLarge: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: AppColors.ink,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
      iconTheme: IconThemeData(color: AppColors.ink),
    ),
    iconTheme: const IconThemeData(color: AppColors.ink),
    dividerColor: AppColors.line,
    cardTheme: CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.orange,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: const Size(0, 50),
        side: const BorderSide(color: AppColors.line),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: const TextStyle(color: AppColors.muted, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.orange, width: 1.6),
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.orange,
      selectionColor: AppColors.orangeSoft,
    ),
  );
}

/// 学习阶段的配色与图标：启蒙绿、幼儿园橙，小学年级各有主色。
class LevelStyle {
  LevelStyle._();

  static Color colorOf(String key) {
    switch (key) {
      case 'enlightenment':
        return AppColors.green;
      case 'kindergarten':
        return AppColors.orange;
      case 'grade1':
        return AppColors.blue;
      case 'grade2':
        return const Color(0xFF17BFAE);
      case 'grade3':
        return AppColors.purple;
      case 'grade4':
        return AppColors.pink;
      case 'grade5':
        return const Color(0xFF5B6CFF);
      default:
        return AppColors.blue;
    }
  }

  static Color softOf(String key) => colorOf(key).withValues(alpha: 0.12);

  static IconData iconOf(String key) {
    switch (key) {
      case 'enlightenment':
        return Icons.spa_rounded;
      case 'kindergarten':
        return Icons.child_care_rounded;
      default:
        return Icons.school_rounded;
    }
  }
}
