import 'package:booki/core/widgets/app_bottom_nav.dart';
import 'package:booki/core/widgets/chat_launcher_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const themedGreen = Color(0xFF067A52);
  const prompt = 'Need help? Ask Booki AI whenever you are stuck.';

  testWidgets('uses the chef head asset on a green circular button', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: const ColorScheme.light(primary: themedGreen),
        ),
        home: Scaffold(
          floatingActionButton: ChatLauncherButton(
            onPressed: () {},
            promptText: prompt,
          ),
        ),
      ),
    );

    final button = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    final shape = button.shape! as CircleBorder;
    final image = tester.widget<Image>(find.byType(Image));

    expect(button.backgroundColor, themedGreen);
    expect(shape.side.color, Colors.black);
    expect(
      (image.image as AssetImage).assetName,
      'assets/chatbot/chef_launcher.png',
    );
  });

  testWidgets('opens chat when tapped', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: ChatLauncherButton(
            onPressed: () => tapped = true,
            promptText: prompt,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(FloatingActionButton));

    expect(tapped, isTrue);
  });

  testWidgets('stays fixed while page content scrolls', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          extendBody: true,
          body: ListView(
            children: List.generate(30, (index) => Text('Item $index')),
          ),
          floatingActionButton: ChatLauncherButton(
            onPressed: () {},
            promptText: prompt,
          ),
          bottomNavigationBar: AppBottomNav(currentIndex: 0, onTap: (_) {}),
        ),
      ),
    );

    final before = tester.getCenter(find.byType(ChatLauncherButton));
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    final after = tester.getCenter(find.byType(ChatLauncherButton));

    expect(after, before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('prompt auto-dismisses with a slow fade', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: ChatLauncherButton(
            onPressed: () {},
            promptText: prompt,
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text(prompt), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 3600));
    await tester.pump(const Duration(milliseconds: 600));
    final fade = tester.widget<FadeTransition>(
      find.byKey(const Key('chat-launcher-prompt-fade')),
    );
    expect(fade.opacity.value, greaterThan(0));
    expect(fade.opacity.value, lessThan(1));

    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text(prompt), findsNothing);
  });

  testWidgets('tapping the prompt dismisses it gradually', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: ChatLauncherButton(
            onPressed: () {},
            promptText: prompt,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 450));

    await tester.tap(find.byKey(const Key('chat-launcher-prompt')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    final fade = tester.widget<FadeTransition>(
      find.byKey(const Key('chat-launcher-prompt-fade')),
    );
    expect(fade.opacity.value, greaterThan(0));
    expect(fade.opacity.value, lessThan(1));

    await tester.pumpAndSettle();
    expect(find.text(prompt), findsNothing);
  });
}
