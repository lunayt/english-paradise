import 'package:english_paradise/models/content_item.dart';
import 'package:english_paradise/widgets/content_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 回归测试：内容卡片必须能在 ListView 的无界高度约束下正常布局。
/// 之前使用 CrossAxisAlignment.stretch 会导致整列卡片无法渲染，频道页只剩头部。
void main() {
  testWidgets('ContentCard renders inside a ListView', (WidgetTester tester) async {
    const ContentItem item = ContentItem(
      id: 'anim_test',
      title: 'Peppa Pig 测试卡片',
      category: 'animation',
      grades: [1, 2],
      stages: ['kindergarten'],
      url: 'https://b23.tv/test',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: <Widget>[
              ContentCard(item: item, onTap: () {}),
              ContentCard(item: item, onTap: () {}),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Peppa Pig 测试卡片'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
