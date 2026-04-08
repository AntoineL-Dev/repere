import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'services/ad_manager.dart';
import 'screens/home_screen.dart';
import 'services/place_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
    [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown],
  );
  final store = PlaceStore();
  await store.load();
  final adManager = AdManager(
    adUnitId: 'YOUR_AD_UNIT_ID', // Replace with your AdMob Ad Unit ID
    placeAddedCooldown: const Duration(minutes: 2),
    inactivityCooldown: const Duration(minutes: 7),
    inactivity: const Duration(minutes: 2),
  );
  await adManager.initialize();
  runApp(RepereApp(store: store, adManager: adManager));
}

class RepereApp extends StatelessWidget {
  const RepereApp({super.key, required this.store, required this.adManager});

  final PlaceStore store;
  final AdManager adManager;

  @override
  Widget build(BuildContext context) {
    const brandPrimary = Color(0xFF6B4F3F); // warm brown
    const brandSecondary = Color(0xFFC97A5B); // clay
    const brandTertiary = Color(0xFFDDB892); // beige highlight
    const surface = Color(0xFFF7EFE6); // warm off-white
    const background = Color(0xFFF2E6D9); // parchment
    const surfaceVariant = Color(0xFFE8D7C5); // light sand
    const onSurface = Color(0xFF2E211A);
    const onSurfaceVariant = Color(0xFF5E4C40);
    const outline = Color(0xFFC8B4A4);
    const outlineVariant = Color(0xFFE0D1C2);

    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: brandPrimary,
      onPrimary: Color(0xFFFDF8F2),
      secondary: brandSecondary,
      onSecondary: Color(0xFF3B1D12),
      tertiary: brandTertiary,
      onTertiary: Color(0xFF3B2B00),
      surface: surface,
      onSurface: onSurface,
      background: background,
      onBackground: onSurface,
      error: Color(0xFFB04A3C),
      onError: Color(0xFFFDF8F2),
      surfaceVariant: surfaceVariant,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      outlineVariant: outlineVariant,
      shadow: Color(0xFF000000),
      surfaceTint: brandPrimary,
    );

    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: store),
        Provider.value(value: adManager),
      ],
      child: MaterialApp(
        title: 'Repère',
        theme: ThemeData(
          colorScheme: colorScheme,
          useMaterial3: true,
          scaffoldBackgroundColor: colorScheme.background,
          textTheme: const TextTheme(
            headlineSmall: TextStyle(fontWeight: FontWeight.w700),
            titleLarge: TextStyle(fontWeight: FontWeight.w700),
            titleMedium: TextStyle(fontWeight: FontWeight.w600),
            bodyLarge: TextStyle(fontSize: 16),
          ),
          appBarTheme: AppBarTheme(
            backgroundColor: colorScheme.surface,
            foregroundColor: colorScheme.onSurface,
            scrolledUnderElevation: 0,
            elevation: 0,
            surfaceTintColor: colorScheme.surface,
            centerTitle: false,
            titleTextStyle: TextStyle(
              color: colorScheme.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          bottomNavigationBarTheme: BottomNavigationBarThemeData(
            backgroundColor: colorScheme.surface,
            selectedItemColor: colorScheme.primary,
            unselectedItemColor: colorScheme.onSurfaceVariant,
            showUnselectedLabels: true,
            type: BottomNavigationBarType.fixed,
          ),
          cardTheme: CardThemeData(
            color: colorScheme.surface,
            elevation: 1.5,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          listTileTheme: ListTileThemeData(
            iconColor: colorScheme.primary,
            textColor: colorScheme.onSurface,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: colorScheme.surfaceVariant,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colorScheme.primary, width: 1.4),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              shadowColor: colorScheme.primary.withOpacity(0.3),
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: colorScheme.secondary,
              foregroundColor: colorScheme.onSecondary,
              shadowColor: colorScheme.secondary.withOpacity(0.35),
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: colorScheme.primary,
              side: BorderSide(color: colorScheme.outline, width: 1.2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.primary,
            ),
          ),
          floatingActionButtonTheme: FloatingActionButtonThemeData(
            backgroundColor: colorScheme.secondary,
            foregroundColor: colorScheme.onSecondary,
            elevation: 2,
          ),
          bottomSheetTheme: BottomSheetThemeData(
            backgroundColor: colorScheme.surface,
            surfaceTintColor: colorScheme.surface,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
          ),
          snackBarTheme: SnackBarThemeData(
            backgroundColor: colorScheme.onSurface,
            contentTextStyle: TextStyle(color: colorScheme.surface),
            behavior: SnackBarBehavior.floating,
          ),
          dividerTheme: DividerThemeData(
            color: colorScheme.outlineVariant,
            thickness: 1,
          ),
          progressIndicatorTheme: ProgressIndicatorThemeData(
            color: colorScheme.primary,
          ),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
