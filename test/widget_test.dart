import 'package:english_paradise/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 冒烟测试：应用能启动、能读到内置清单并渲染首页。
///
/// 单元测试环境里没有 sqflite / 插件通道，学习记录相关调用会失败，
/// 但代码里都做了兜底（见 ContentRepository.loadCustomItems 与 AppState），
/// 因此首页必须照常渲染——这正是本用例要守住的底线。
void main() {
  testWidgets('启动后能进入首页并展示频道入口', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(const BootstrapApp());

    // 启动是异步的（读清单 → 读偏好 → 刷新统计），多推几帧等它完成。
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.text('我的学习'), findsWidgets);
    expect(find.text('儿歌'), findsWidgets);
  });
}
