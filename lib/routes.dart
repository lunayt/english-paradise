import 'package:flutter/material.dart';

import 'models/content_item.dart';
import 'pages/category_page.dart';
import 'pages/level_selector_page.dart';
import 'pages/home_page.dart';
import 'pages/parent_center_page.dart';
import 'pages/parent_kids_page.dart';
import 'pages/player_page.dart';
import 'pages/records_page.dart';

/// 集中管理命名路由，页面跳转不直接 new MaterialPageRoute。
class AppRoutes {
  AppRoutes._();

  static const String home = '/';
  static const String category = '/category';
  static const String player = '/player';
  static const String records = '/records';
  static const String parentKids = '/parent-kids';
  static const String parentCenter = '/parent-center';
  static const String levelSelector = '/level-selector';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case home:
        return _build(const HomePage(), settings);
      case category:
        final CategoryInfo? category = settings.arguments as CategoryInfo?;
        if (category == null) return _build(const HomePage(), settings);
        return _build(CategoryPage(category: category), settings);
      case player:
        final ContentItem? item = settings.arguments as ContentItem?;
        if (item == null) return _build(const HomePage(), settings);
        return _build(PlayerPage(item: item), settings);
      case records:
        return _build(const RecordsPage(), settings);
      case parentKids:
        return _build(const ParentKidsPage(), settings);
      case parentCenter:
        return _build(const ParentCenterPage(), settings);
      case levelSelector:
        return _build(const LevelSelectorPage(), settings);
      default:
        return _build(const HomePage(), settings);
    }
  }

  static MaterialPageRoute<dynamic> _build(
    Widget page,
    RouteSettings settings,
  ) {
    return MaterialPageRoute<dynamic>(
      builder: (BuildContext context) => page,
      settings: settings,
    );
  }
}
