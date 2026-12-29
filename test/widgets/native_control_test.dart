import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svga_previewer/services/native_glass_service.dart';
import 'package:svga_previewer/theme/app_theme.dart';
import 'package:svga_previewer/widgets/common/desktop_controls.dart';
import 'package:svga_previewer/widgets/common/native_control.dart';
import 'package:svga_previewer/widgets/common/native_glass_surface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const codec = StandardMethodCodec();
  late NativeGlassController capabilities;
  late Map<int, List<MethodCall>> updates;
  var failUpdates = false;

  setUp(() {
    capabilities = NativeGlassController(platform: TargetPlatform.macOS);
    updates = {};
    failUpdates = false;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,
        (call) async {
      if (call.method == 'create') {
        final arguments = call.arguments as Map;
        if (arguments['viewType'] == 'svga_viewer/native_control') {
          final id = arguments['id'] as int;
          updates[id] = [];
          messenger.setMockMethodCallHandler(
              MethodChannel('svga_viewer/native_control/$id'), (call) async {
            if (failUpdates) throw PlatformException(code: 'unavailable');
            updates[id]!.add(call);
            if (call.method == 'activate') {
              final state = updates[id]!
                  .lastWhere((entry) => entry.method == 'update')
                  .arguments as Map;
              final reply = Completer<void>();
              TestWidgetsFlutterBinding.instance.channelBuffers.push(
                  'svga_viewer/native_control/$id',
                  codec.encodeMethodCall(
                      MethodCall('changed', !(state['value'] as bool))),
                  (_) => reply.complete());
              await reply.future;
            }
            return null;
          });
        }
      }
      return null;
    });
  });

  tearDown(() {
    capabilities.dispose();
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    for (final id in updates.keys) {
      messenger.setMockMethodCallHandler(
          MethodChannel('svga_viewer/native_control/$id'), null);
    }
  });

  void nativeTest(String name, WidgetTesterCallback callback) {
    testWidgets(name, callback,
        variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }

  Future<void> mount(WidgetTester tester, Widget child,
      {bool supported = true}) async {
    capabilities.value = NativeGlassCapabilities(supported: supported);
    await tester.pumpWidget(NativeGlassScope(
      controller: capabilities,
      child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
              body: Center(child: SizedBox(width: 200, child: child)))),
    ));
    await tester.pumpAndSettle();
  }

  Widget control(
          {bool value = false,
          ValueChanged<bool>? onChanged,
          String label = '播放'}) =>
      NativeControl(
        kind: NativeControlKind.play,
        label: label,
        value: value,
        onChanged: onChanged,
        size: const Size(32, 32),
        fallback: TextButton(
            onPressed: onChanged == null ? null : () => onChanged(!value),
            child: const Text('旧控件')),
      );

  Future<void> nativeChanged(WidgetTester tester, int id, bool value) async {
    final reply = Completer<void>();
    tester.binding.channelBuffers.push(
        'svga_viewer/native_control/$id',
        codec.encodeMethodCall(MethodCall('changed', value)),
        (_) => reply.complete());
    await reply.future;
    await tester.pumpAndSettle();
  }

  nativeTest('旧系统保留 Flutter 控件和回调', (tester) async {
    var changes = 0;
    await mount(tester, control(onChanged: (_) => changes++), supported: false);
    expect(find.byType(AppKitView), findsNothing);
    await tester.tap(find.text('旧控件'));
    expect(changes, 1);
    expect(updates, isEmpty);
  });

  nativeTest('新系统创建交互原生控件，并同步初始和更新状态', (tester) async {
    final state = ValueNotifier(false);
    addTearDown(state.dispose);
    await mount(
        tester,
        ValueListenableBuilder<bool>(
            valueListenable: state,
            builder: (_, value, __) => control(
                value: value,
                label: value ? '暂停' : '播放',
                onChanged: (value) => state.value = value)));
    final view = tester.widget<AppKitView>(find.byType(AppKitView));
    expect(view.viewType, 'svga_viewer/native_control');
    expect((view.creationParams! as Map)['enabled'], isTrue);
    final id = updates.keys.single;
    expect(updates[id]!.single.method, 'update');
    await nativeChanged(tester, id, true);
    expect(state.value, isTrue);
    expect((updates[id]!.last.arguments as Map)['value'], isTrue);
    expect((updates[id]!.last.arguments as Map)['label'], '暂停');
    expect(tester.takeException(), isNull);
  });

  nativeTest('鼠标点击经 activate 到原生，再由 changed 回传一次业务动作', (tester) async {
    var changes = 0;
    final state = ValueNotifier(false);
    addTearDown(state.dispose);
    await mount(
        tester,
        ValueListenableBuilder<bool>(
            valueListenable: state,
            builder: (_, value, __) => control(
                value: value,
                onChanged: (next) {
                  changes++;
                  state.value = next;
                })));
    final id = updates.keys.single;
    await tester.tap(find.byKey(const ValueKey('native-control-pointer')));
    await tester.pumpAndSettle();
    expect(state.value, isTrue);
    expect(changes, 1);
    expect(
        updates[id]!.where((call) => call.method == 'activate'), hasLength(1));
    await tester.tap(find.byKey(const ValueKey('native-control-pointer')));
    await tester.pumpAndSettle();
    expect(state.value, isFalse);
    expect(changes, 2);
    expect(tester.takeException(), isNull);
  });

  nativeTest('禁用控件不响应原生回调，重新启用后只调用最新回调', (tester) async {
    await mount(tester, control());
    final id = updates.keys.single;
    expect((updates[id]!.last.arguments as Map)['enabled'], isFalse);
    await tester.tap(find.byKey(const ValueKey('native-control-pointer')));
    await tester.pumpAndSettle();
    expect(updates[id]!.where((call) => call.method == 'activate'), isEmpty);
    await nativeChanged(tester, id, true);
    var changes = 0;
    await mount(tester, control(onChanged: (_) => changes++));
    expect((updates[id]!.last.arguments as Map)['enabled'], isTrue);
    await nativeChanged(tester, id, true);
    expect(changes, 1);
  });

  nativeTest('辅助显示设置变化时销毁原生控件并恢复旧控件', (tester) async {
    await mount(tester, control(onChanged: (_) {}));
    capabilities.value = const NativeGlassCapabilities(
        supported: true, reduceTransparency: true);
    await tester.pumpAndSettle();
    expect(find.byType(AppKitView), findsNothing);
    expect(find.text('旧控件'), findsOneWidget);
  });

  nativeTest('原生通道失败时恢复可点击的 Flutter 控件', (tester) async {
    failUpdates = true;
    var changes = 0;
    await mount(tester, control(onChanged: (_) => changes++));
    expect(find.byType(AppKitView), findsNothing);
    await tester.tap(find.text('旧控件'));
    expect(changes, 1);
    expect(tester.takeException(), isNull);
  });

  nativeTest('Tab 进入原生控件，空格和回车只激活该控件', (tester) async {
    final before = FocusNode();
    final after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    var changes = 0;
    var pagePlayback = 0;
    await mount(
        tester,
        CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.space): () =>
                  pagePlayback++,
            },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextButton(
                  focusNode: before, onPressed: () {}, child: const Text('之前')),
              control(onChanged: (_) => changes++),
              TextButton(
                  focusNode: after, onPressed: () {}, child: const Text('之后')),
            ])));
    before.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(changes, 2);
    expect(pagePlayback, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(after.hasPrimaryFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  nativeTest('原生开关保留整行文字点击和原来的设置回调', (tester) async {
    var value = false;
    var changes = 0;
    await mount(
        tester,
        StatefulBuilder(
            builder: (_, setState) => DesktopToggle(
                label: '显示边框',
                value: value,
                onChanged: (next) {
                  changes++;
                  setState(() => value = next);
                })));
    expect(find.byType(AppKitView), findsOneWidget);
    expect(
        tester.getSize(find.byType(AppKitView)),
        const Size(
            AppMetrics.nativeToggleWidth, AppMetrics.nativeToggleHeight));
    await tester.tap(find.text('显示边框'));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(changes, 1);
    final id = updates.keys.single;
    expect((updates[id]!.last.arguments as Map)['kind'], 'toggle');
    await tester.tap(find.byKey(const ValueKey('native-control-pointer')));
    await tester.pumpAndSettle();
    expect(
        updates[id]!.where((call) => call.method == 'activate'), hasLength(1));
    expect(value, isFalse);
    expect(changes, 2);
    expect(tester.takeException(), isNull);
  });

  nativeTest('原生开关通道失败时仍能操作且无布局溢出', (tester) async {
    failUpdates = true;
    var changes = 0;
    await mount(
        tester,
        DesktopToggle(
            label: '显示边框', value: false, onChanged: (_) => changes++));
    expect(find.byType(AppKitView), findsNothing);
    await tester.tap(find.byType(TextButton));
    expect(changes, 1);
    expect(tester.takeException(), isNull);
  });
}
