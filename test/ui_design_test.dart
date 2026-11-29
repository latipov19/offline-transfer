import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:offline_transfer/core/constants/app_constants.dart';
import 'package:offline_transfer/main.dart';
import 'package:offline_transfer/models/pairing_info.dart';
import 'package:offline_transfer/models/transfer_item.dart';
import 'package:offline_transfer/screens/history_screen.dart';
import 'package:offline_transfer/screens/home_screen.dart';
import 'package:offline_transfer/screens/send_screen.dart';
import 'package:offline_transfer/screens/settings_screen.dart';
import 'package:offline_transfer/services/storage_service.dart';
import 'package:offline_transfer/theme/app_theme.dart';
import 'package:offline_transfer/theme/theme_controller.dart';
import 'package:offline_transfer/widgets/glass.dart';
import 'package:offline_transfer/widgets/transfer_panels.dart';

Future<void> _loadFonts() async {
  final configFile = File('.dart_tool/package_config.json').absolute;
  final config = jsonDecode(await configFile.readAsString()) as Map<String, dynamic>;
  final packages = (config['packages'] as List).cast<Map<String, dynamic>>();
  Uri root(String name) {
    final entry = packages.firstWhere((p) => p['name'] == name);
    final uri = configFile.uri.resolve(entry['rootUri'] as String);
    return uri.path.endsWith('/') ? uri : Uri.parse('$uri/');
  }

  final materialFonts = root('flutter').resolve('../../bin/cache/artifacts/material_fonts/');
  final fonts = <String, List<Uri>>{
    'Roboto': [
      materialFonts.resolve('roboto-regular.ttf'),
      materialFonts.resolve('roboto-medium.ttf'),
      materialFonts.resolve('roboto-bold.ttf'),
    ],
    'MaterialIcons': [materialFonts.resolve('materialicons-regular.otf')],
    'packages/cupertino_icons/CupertinoIcons': [
      root('cupertino_icons').resolve('assets/CupertinoIcons.ttf'),
    ],
  };
  for (final entry in fonts.entries) {
    final loader = FontLoader(entry.key);
    for (final uri in entry.value) {
      final bytes = await File.fromUri(uri).readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

void main() {
  late Directory directory;
  late Box<TransferItem> transfers;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Platform plugins are absent in widget tests; screens still tear down
    // Nearby on dispose, so give those channels inert handlers.
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockStreamHandler(
      const EventChannel('nearby_connections/events'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
    for (final channel in ['nearby_connections', 'offline_transfer/engine']) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
    await _loadFonts();
    directory = await Directory.systemTemp.createTemp('offline-transfer-ui-');
    Hive.init(directory.path);
    Hive.registerAdapter(TransferStatusAdapter());
    Hive.registerAdapter(TransferItemAdapter());
    transfers = await Hive.openBox<TransferItem>(AppConstants.transferBox);
    await Hive.openBox<String>(AppConstants.settingsBox);
    await StorageService.instance.init();
    await StorageService.instance.setDeviceName('Pixel 9 Pro');
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(390, 844),
    double scale = 1,
    bool light = false,
    bool animations = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: light ? AppTheme.lightTheme : AppTheme.darkTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: !animations,
            padding: const EdgeInsets.only(top: 44, bottom: 24),
          ),
          child: child!,
        ),
        home: RepaintBoundary(key: const ValueKey('screenshot'), child: child),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> snapshot(WidgetTester tester, String name) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('screenshot')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final bytes = pixels!.buffer.asUint8List();
      final colors = <int>{};
      for (var i = 0; i < bytes.length; i += 4 * 23) {
        colors.add((bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2]);
      }
      expect(colors.length, greaterThan(12), reason: 'Screen must not be blank');
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final folder = Directory('build/ui-preview');
      await folder.create(recursive: true);
      await File('${folder.path}/$name.png').writeAsBytes(png!.buffer.asUint8List());
      image.dispose();
    });
  }

  final qr = PairingInfo.generate(
    sessionId: 'design-preview',
    deviceId: 'test-phone',
    deviceName: 'Pixel 9 Pro',
  ).toQrString();

  Widget transfer({VoidCallback? pause, VoidCallback? cancel, bool waiting = false}) =>
      TransferPanel(
        title: 'Sending',
        peerName: 'Pixel 9 Pro with an exceptionally long device name',
        outgoing: true,
        waiting: waiting,
        fileName: 'Summer memories and an exceptionally long video filename.mp4',
        fileLabel: '428.0 MB of 1.20 GB',
        fileFraction: 0.356,
        overallFraction: 0.42,
        overallLabel: 'of 3.40 GB',
        status: 'End-to-end encrypted',
        speed: '24.6 MB/s',
        eta: '1m 04s',
        queueLabel: '2 of 5',
        paused: false,
        wifiOff: true,
        onPause: pause ?? () {},
        onCancel: cancel ?? () {},
      );

  Widget completed() => TransferResultPanel(
    completed: true,
    headline: 'Received 3 files',
    message: 'Verified with SHA-256 and saved to Download/OfflineTransfer.',
    facts: const [
      (CupertinoIcons.square_stack_3d_up_fill, '3.40 GB'),
      (CupertinoIcons.timer, '2m 18s'),
      (CupertinoIcons.speedometer, '25.2 MB/s'),
    ],
    files: const [
      ResultFile(name: 'A very long received filename for a video.mp4', size: '2.1 GB', path: '/x'),
      ResultFile(name: 'Photos.zip', size: '1.2 GB', path: '/y'),
      ResultFile(name: 'notes.pdf', size: '4.2 MB', path: '/z'),
    ],
    onOpen: (_) {},
    onDone: () {},
  );

  Widget failed() => TransferResultPanel(
    completed: false,
    headline: 'Transfer interrupted',
    message: 'The connection was lost. Keep the phones close and send again.',
    savedLabel: '428.0 MB is saved. Send the file again to continue from there.',
    onDone: () {},
  );

  final sizes = [
    const Size(320, 568),
    const Size(390, 844),
    const Size(800, 600),
    const Size(568, 320),
  ];
  for (final size in sizes) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('Responsive screens $size scale $scale', (tester) async {
        final pages = <Widget>[
          const HomeScreen(),
          const SendScreen(),
          const SettingsScreen(),
          ReceivePanel(qrData: qr, status: 'Waiting for the sender to scan…', deviceName: 'Pixel 9 Pro'),
          transfer(),
          transfer(waiting: true),
          completed(),
          failed(),
          const HistoryScreen(),
        ];
        for (final page in pages) {
          await show(tester, page, size: size, scale: scale);
          final scrollable = find.byType(Scrollable);
          if (scrollable.evaluate().isNotEmpty) {
            await tester.drag(scrollable.first, const Offset(0, -1200));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: page.runtimeType.toString());
          }
        }
      });
    }
  }

  testWidgets('Idle home does not animate or blur, and history opens', (tester) async {
    await show(tester, const HomeScreen(), animations: true);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(find.byType(BackdropFilter), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.tap(find.text('Transfer history'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Top bar blurs only once content scrolls underneath', (tester) async {
    await show(tester, const SettingsScreen(), size: const Size(390, 600));
    expect(find.byType(BackdropFilter), findsNothing);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('Loading and disabled buttons cannot be pressed', (tester) async {
    var calls = 0;
    await show(
      tester,
      Scaffold(
        body: Column(
          children: [
            GlassButton(label: 'Busy', loading: true, onPressed: () => calls++),
            const GlassButton(label: 'Disabled'),
            GlassButton(label: 'Enabled', onPressed: () => calls++),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Busy'));
    await tester.tap(find.text('Disabled'));
    expect(calls, 0);
    await tester.tap(find.text('Enabled'));
    expect(calls, 1);
  });

  testWidgets('Transfer pause and cancel controls fire their callbacks', (tester) async {
    var pauses = 0;
    var cancels = 0;
    await show(tester, transfer(pause: () => pauses++, cancel: () => cancels++));
    await tester.tap(find.text('Pause'));
    await tester.tap(find.byTooltip('Cancel transfer'));
    await tester.tap(find.text('Cancel'));
    expect(pauses, 1);
    expect(cancels, 2);
  });

  testWidgets('Pause is disabled while waiting for the first file', (tester) async {
    var pauses = 0;
    await show(tester, transfer(pause: () => pauses++, waiting: true));
    await tester.tap(find.text('Pause'));
    expect(pauses, 0);
  });

  testWidgets('Settings saves the device name', (tester) async {
    await show(tester, const SettingsScreen());
    await tester.tap(find.byTooltip('Edit device name'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'My transfer phone');
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Save device name'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(await StorageService.instance.getDeviceName(), 'My transfer phone');
    expect(find.text('My transfer phone'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.runAsync(() => StorageService.instance.setDeviceName('Pixel 9 Pro'));
  });

  testWidgets('Appearance changes apply immediately', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() => ThemeController.instance.set(ThemeMode.dark));
    await tester.pumpWidget(const OfflineTransferApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(SettingsScreen))).brightness, Brightness.dark);
    await tester.runAsync(() async {
      await tester.tap(find.text('Light'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(ThemeController.instance.value, ThemeMode.light);
    expect(Theme.of(tester.element(find.byType(SettingsScreen))).brightness, Brightness.light);
    await tester.runAsync(() => ThemeController.instance.set(ThemeMode.system));
  });

  testWidgets('History fits every status on a small screen', (tester) async {
    await tester.runAsync(() async {
      for (final status in TransferStatus.values) {
        await transfers.put(
          status.name,
          TransferItem(
            transferId: status.name,
            fileName: 'A very long archive filename for sharing.zip',
            fileSize: 1280000000,
            bytesTransferred: 640000000,
            totalChunks: 1000,
            status: status,
            sourcePath: 'content://test/zip',
            peerDeviceName: 'Extremely long device name for a test phone',
            createdAt: DateTime.now().subtract(Duration(days: status.index)),
            updatedAt: DateTime.now(),
            isSender: status.index.isEven,
          ),
        );
      }
    });
    await show(tester, const HistoryScreen(), size: const Size(320, 568), scale: 2);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await show(tester, const HistoryScreen());
    await snapshot(tester, 'history-dark');
    await tester.runAsync(() => transfers.clear());
  });

  testWidgets('Screenshots render in both themes', (tester) async {
    // Tests draw shadows unblurred by default; render them as on a device.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    for (final light in [false, true]) {
      final suffix = light ? 'light' : 'dark';
      await show(tester, const HomeScreen(), light: light);
      await snapshot(tester, 'home-$suffix');
      await show(
        tester,
        ReceivePanel(qrData: qr, status: 'Waiting for the sender to scan…', deviceName: 'Pixel 9 Pro'),
        light: light,
      );
      await snapshot(tester, 'receive-$suffix');
      await show(tester, transfer(), light: light);
      await snapshot(tester, 'transfer-$suffix');
      await show(tester, completed(), light: light);
      await snapshot(tester, 'complete-$suffix');
      await show(tester, const SettingsScreen(), light: light);
      await snapshot(tester, 'settings-$suffix');
      await show(tester, const SendScreen(), light: light);
      await snapshot(tester, 'send-$suffix');
    }
    await show(tester, failed());
    await snapshot(tester, 'failed-dark');
    await show(tester, const HomeScreen(), size: const Size(320, 568));
    await snapshot(tester, 'home-small');
    await show(tester, const HomeScreen(), size: const Size(800, 600));
    await snapshot(tester, 'home-tablet');
    debugDisableShadows = true;
  });
}
