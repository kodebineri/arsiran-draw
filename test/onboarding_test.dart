import 'package:arsiran_draw/core/project_store.dart';
import 'package:arsiran_draw/core/push_notification_service.dart';
import 'package:arsiran_draw/core/sample_document.dart';
import 'package:arsiran_draw/core/settings_store.dart';
import 'package:arsiran_draw/main.dart';
import 'package:arsiran_draw/models/vector.dart';
import 'package:arsiran_draw/state/studio_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryProjectStore extends ProjectStore {
  List<SavedProject> projects = [];

  @override
  Future<List<SavedProject>> loadSavedProjects() async =>
      List<SavedProject>.from(projects);

  @override
  Future<void> persistSavedProjects(List<SavedProject> next) async {
    projects = List<SavedProject>.from(next);
  }
}

class _MemorySettingsStore extends SettingsStore {
  AppSettings settings = const AppSettings();

  @override
  Future<AppSettings> loadSettings() async => settings;

  @override
  Future<void> persistSettings(AppSettings next) async {
    settings = next;
  }
}

class _FakePushNotificationService implements PushNotificationService {
  bool available = true;
  bool permissionResult = true;
  final List<String> subscribedTopics = [];
  final List<String> unsubscribedTopics = [];

  @override
  bool get isAvailable => available;

  @override
  Future<bool> detectAvailability() async => available;

  @override
  Future<bool> initialize() async => true;

  @override
  Future<bool> requestPermission() async => permissionResult;

  @override
  Future<void> subscribeToTopic(String topic) async {
    subscribedTopics.add(topic);
  }

  @override
  Future<void> unsubscribeFromTopic(String topic) async {
    unsubscribedTopics.add(topic);
  }

  @override
  void dispose() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first launch walks through 5 onboarding slides with mascot',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settingsStore = _MemorySettingsStore();
    final push = _FakePushNotificationService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
      pushNotificationService: push,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(
      ArsiranApp(
        controller: controller,
        enableSplash: true,
        splashDuration: const Duration(milliseconds: 200),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('splash-screen')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pump(const Duration(milliseconds: 340));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('onboarding-screen')), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-mascot')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('onboarding-mascot-bubble')),
      findsOneWidget,
    );
    expect(find.text("Hi! I'm your drawing sidekick."), findsOneWidget);
    expect(find.text('What is Arsiran Draw?'), findsOneWidget);
    expect(find.text('Welcome to Arsiran Draw'), findsNothing);
    expect(find.byKey(const ValueKey('onboarding-back')), findsNothing);
    expect(find.byKey(const ValueKey('onboarding-skip')), findsOneWidget);
    final mascot = tester.widget<Image>(
      find.byKey(const ValueKey('onboarding-mascot')),
    );
    expect(
      (mascot.image as AssetImage).assetName,
      'assets/branding/onboarding_fox_hero.png',
    );

    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('FEATURE 1 OF 3'), findsOneWidget);
    expect(find.text("Let's draw something great."), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-back')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('FEATURE 2 OF 3'), findsOneWidget);
    expect(find.text('Every curve stays editable'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('FEATURE 3 OF 3'), findsOneWidget);
    expect(find.text('From import to finished export'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('ARSIRAN DRAW PRO'), findsOneWidget);
    expect(find.text('Go further with Arsiran Draw Pro'), findsOneWidget);
    expect(find.text('One unlock. Every Pro tool included.'), findsOneWidget);
    expect(
      find.text('Optional one-time upgrade. No subscription or sign-up.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('onboarding-finish')), findsOneWidget);
    expect(find.text('Start Free'), findsOneWidget);
    expect(find.text('Get Started'), findsNothing);

    // Final slide suggests enabling optional push notifications.
    expect(
      find.byKey(const ValueKey('onboarding-push-suggestion')),
      findsOneWidget,
    );
    expect(find.text('Stay in the loop'), findsOneWidget);
    expect(find.text('Enable notifications'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboarding-push-enable')));
    await tester.pumpAndSettle();
    expect(push.subscribedTopics, [arsiranPushUpdatesTopic]);
    expect(controller.settings.pushNotificationsEnabled, isTrue);
    expect(settingsStore.settings.pushNotificationsEnabled, isTrue);
    expect(find.text('Notifications enabled'), findsOneWidget);
    expect(find.text('Notifications are on'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-finish')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-screen')), findsNothing);
    expect(find.text('Welcome to Arsiran Draw'), findsOneWidget);
    expect(controller.settings.onboardingSeen, isTrue);
    expect(settingsStore.settings.onboardingSeen, isTrue);
    expect(settingsStore.settings.pushNotificationsEnabled, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('onboarding skip completes once and does not show again',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settingsStore = _MemorySettingsStore();
    final first = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
    );
    addTearDown(first.dispose);
    await first.init();
    await tester.pumpWidget(ArsiranApp(controller: first));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-screen')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-screen')), findsNothing);
    expect(find.text('Welcome to Arsiran Draw'), findsOneWidget);
    expect(settingsStore.settings.onboardingSeen, isTrue);

    final second = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
    );
    addTearDown(second.dispose);
    await second.init();
    await tester.pumpWidget(ArsiranApp(controller: second));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-screen')), findsNothing);
    expect(find.text('Welcome to Arsiran Draw'), findsOneWidget);
  });

  testWidgets('onboarding fits narrow phones on every slide', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final push = _FakePushNotificationService();
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
      pushNotificationService: push,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-screen')), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.byKey(const ValueKey('onboarding-finish')), findsOneWidget);
    final pushSuggestion = find.byKey(
      const ValueKey('onboarding-push-suggestion'),
    );
    expect(pushSuggestion, findsOneWidget);
    await tester.ensureVisible(pushSuggestion);
    await tester.pumpAndSettle();
    expect(find.text('Enable notifications'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('onboarding-finish')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-finish')));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Arsiran Draw'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('onboarding uses compact mascot row and wrapped export tabs on phones',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: _MemorySettingsStore(),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-screen')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Compact phone mascot row: small mascot, bubble beside it.
    final mascotSize = tester.getSize(
      find.byKey(const ValueKey('onboarding-mascot')),
    );
    expect(mascotSize.width, lessThan(100));
    expect(mascotSize.height, lessThan(100));
    final mascotRect = tester.getRect(
      find.byKey(const ValueKey('onboarding-mascot')),
    );
    final bubbleRect = tester.getRect(
      find.byKey(const ValueKey('onboarding-mascot-bubble')),
    );
    expect(bubbleRect.left, greaterThan(mascotRect.right));
    // The bubble tail points left toward the mascot, vertically centered.
    final tailFinder = find.byKey(const ValueKey('onboarding-mascot-tail'));
    expect(tailFinder, findsOneWidget);
    final tailCenter = tester.getCenter(tailFinder);
    expect(tailCenter.dx, lessThan(bubbleRect.left + 4));
    expect(tailCenter.dy, closeTo(bubbleRect.center.dy, 2));
    // Phone layout declutters the slide: no bullet list, larger CTA.
    expect(
      find.text('Draw, trace, and edit real vector artwork'),
      findsNothing,
    );
    expect(find.text('What is Arsiran Draw?'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('onboarding-next'))).width,
      greaterThan(120),
    );

    // Move to the export slide and verify format buttons wrap 3-per-row.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    expect(find.text('FEATURE 3 OF 3'), findsOneWidget);
    expect(
      find.text('Image trace & SVG/PDF/AI/PSD import'),
      findsNothing,
    );
    final svg = find.byKey(const ValueKey('onboarding-export-SVG'));
    final png = find.byKey(const ValueKey('onboarding-export-PNG'));
    final jpg = find.byKey(const ValueKey('onboarding-export-JPG'));
    expect(svg, findsOneWidget);
    expect(png, findsOneWidget);
    expect(jpg, findsOneWidget);
    final svgRect = tester.getRect(svg);
    final pngRect = tester.getRect(png);
    final jpgRect = tester.getRect(jpg);
    expect(svgRect.width, closeTo(98.7, 1.5));
    expect(svgRect.top, closeTo(pngRect.top, 1));
    expect(pngRect.left, greaterThan(svgRect.left));
    expect(jpgRect.top, greaterThan(svgRect.bottom));

    // 320dp phone still fits compact onboarding and wrapped tabs.
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(const ValueKey('onboarding-mascot'))).width,
      lessThan(120),
    );
    expect(tester.getSize(svg).width, closeTo(85.3, 1.5));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('opening a document directly marks onboarding seen',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final projectStore = _MemoryProjectStore();
    final settingsStore = _MemorySettingsStore();
    final first = StudioController(
      store: projectStore,
      settingsStore: settingsStore,
    );
    addTearDown(first.dispose);
    await first.init();
    expect(first.showOnboarding, isTrue);
    await first.openDocument(createBlankDocument(800, 600));
    expect(first.showWelcome, isFalse);
    expect(settingsStore.settings.onboardingSeen, isTrue);

    final second = StudioController(
      store: projectStore,
      settingsStore: settingsStore,
    );
    addTearDown(second.dispose);
    await second.init();
    await tester.pumpWidget(ArsiranApp(controller: second));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-screen')), findsNothing);
    expect(find.text('Welcome to Arsiran Draw'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('existing saved projects skip onboarding after migration',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final projectStore = _MemoryProjectStore();
    final doc = createBlankDocument(800, 600).copyWith(name: 'Old Project');
    projectStore.projects = [
      SavedProject(
        id: doc.id,
        doc: doc,
        createdAt: 1,
        updatedAt: 1,
      ),
    ];
    final settingsStore = _MemorySettingsStore();
    final controller = StudioController(
      store: projectStore,
      settingsStore: settingsStore,
    );
    addTearDown(controller.dispose);
    await controller.init();
    expect(controller.showOnboarding, isFalse);
    expect(settingsStore.settings.onboardingSeen, isTrue);
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-screen')), findsNothing);
    expect(find.text('Welcome to Arsiran Draw'), findsOneWidget);
    expect(find.text('Old Project'), findsWidgets);
    await tester.pump(const Duration(seconds: 2));
  });

  test('onboardingSeen persists through settings JSON', () {
    const settings = AppSettings(onboardingSeen: true);
    final restored = AppSettings.fromJson(settings.toJson());
    expect(restored.onboardingSeen, isTrue);
    expect(const AppSettings().onboardingSeen, isFalse);
    expect(
      AppSettings.fromJson(const AppSettings().toJson()).onboardingSeen,
      isFalse,
    );
  });

  test('firstExportSeen persists through settings JSON', () {
    const settings = AppSettings(firstExportSeen: true);
    final restored = AppSettings.fromJson(settings.toJson());
    expect(restored.firstExportSeen, isTrue);
    expect(const AppSettings().firstExportSeen, isFalse);
    expect(
      AppSettings.fromJson(const AppSettings().toJson()).firstExportSeen,
      isFalse,
    );
  });

  testWidgets('settings can replay onboarding and returns to settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settingsStore = _MemorySettingsStore()
      ..settings = const AppSettings(onboardingSeen: true);
    final controller = StudioController(
      store: _MemoryProjectStore(),
      settingsStore: settingsStore,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await tester.pumpWidget(ArsiranApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('onboarding-screen')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('welcome-settings-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);

    final replayTile = find.byKey(
      const ValueKey('settings-onboarding-tile'),
    );
    await tester.ensureVisible(replayTile);
    await tester.pumpAndSettle();
    expect(find.text('Show Onboarding Again'), findsOneWidget);
    await tester.tap(replayTile);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('onboarding-screen')), findsOneWidget);
    expect(find.text("Hi! I'm your drawing sidekick."), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-mascot')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-screen')), findsNothing);
    expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);
    expect(controller.settings.onboardingSeen, isTrue);
    expect(settingsStore.settings.onboardingSeen, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
  });
}
