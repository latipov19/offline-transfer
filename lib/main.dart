import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'core/constants/app_constants.dart';
import 'l10n/l10n.dart';
import 'l10n/locale_controller.dart';
import 'models/transfer_item.dart';
import 'repositories/transfer_repository.dart';
import 'screens/intro_screen.dart';
import 'services/nearby_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  if (kIsWeb) {
    await Hive.initFlutter();
  } else {
    final appDir = await getApplicationDocumentsDirectory();
    await Hive.initFlutter(appDir.path);
  }
  if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(TransferStatusAdapter());
  if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(TransferItemAdapter());

  await Hive.openBox<TransferItem>(AppConstants.transferBox);
  await Hive.openBox<String>(AppConstants.settingsBox);

  await StorageService.instance.init();
  await TransferRepository.instance.init();
  ThemeController.instance.load();
  LocaleController.instance.load();

  runApp(const OfflineTransferApp());
}

class OfflineTransferApp extends StatefulWidget {
  const OfflineTransferApp({super.key});

  @override
  State<OfflineTransferApp> createState() => _OfflineTransferAppState();
}

class _OfflineTransferAppState extends State<OfflineTransferApp> {
  @override
  void dispose() {
    NearbyService.instance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([ThemeController.instance, LocaleController.instance]),
    builder: (context, _) => MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeController.instance.value,
      locale: LocaleController.instance.value,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      localeListResolutionCallback: (preferred, _) => LocaleController.resolve(preferred),
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            systemNavigationBarContrastEnforced: false,
          ),
          child: child!,
        );
      },
      home: const IntroScreen(),
    ),
  );
}
