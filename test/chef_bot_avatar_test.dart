import 'package:booki/features/ai_chat/presentation/widgets/chef_bot_avatar.dart';
import 'package:booki/features/ai_chat/presentation/widgets/typing_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('light theme selects the light chef assets', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            ChefBotAvatar(state: ChefBotState.welcome),
            ChefBotAvatar(state: ChefBotState.thinking),
            ChefBotAvatar(state: ChefBotState.completed),
          ],
        ),
      ),
    );

    final assetNames = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => (image.image as AssetImage).assetName)
        .toList();

    expect(assetNames, [
      'assets/chatbot/chef_welcome_light.png',
      'assets/chatbot/chef_thinking_light.png',
      'assets/chatbot/chef_completed_light.png',
    ]);
  });

  testWidgets('dark theme selects the dark chef assets', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const Row(
          children: [
            ChefBotAvatar(state: ChefBotState.welcome),
            ChefBotAvatar(state: ChefBotState.thinking),
            ChefBotAvatar(state: ChefBotState.completed),
          ],
        ),
      ),
    );

    final assetNames = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => (image.image as AssetImage).assetName)
        .toList();

    expect(assetNames, [
      'assets/chatbot/chef_welcome.png',
      'assets/chatbot/chef_thinking.png',
      'assets/chatbot/chef_completed.png',
    ]);
  });

  testWidgets('thinking indicator fits on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ChefThinkingIndicator())),
    );

    expect(find.byType(ChefBotAvatar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
