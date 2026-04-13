import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'presentation/screens/dictionary_screen.dart';
import 'presentation/screens/library_screen.dart';
import 'presentation/screens/reader_screen.dart';
import 'presentation/screens/review_screen.dart';
import 'presentation/screens/stats_screen.dart';
import 'presentation/widgets/shell_callback.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  
  // Initialize Notifications (non-blocking)
  NotificationService().init().catchError((e) => print("Notification Init Error: $e"));

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const ProviderScope(child: ImmersionApp()));
}

class ImmersionApp extends StatelessWidget {
  const ImmersionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Immersion Engine',
      debugShowCheckedModeBanner: false,
      theme: _buildDarkTheme(),
      home: const MainShell(),
    );
  }

  ThemeData _buildDarkTheme() {
    const bgColor = Color(0xFF121212);
    const surfaceColor = Color(0xFF1E1E2E);
    const primaryColor = Color(0xFFBB86FC);
    const secondaryColor = Color(0xFF03DAC6);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgColor,
      colorScheme: const ColorScheme.dark(
        surface: surfaceColor,
        primary: primaryColor,
        secondary: secondaryColor,
        onSurface: Colors.white,
        onPrimary: Colors.black,
      ),
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgColor,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Color(0xFF1A1A2E),
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.white38,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.black,
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      dialogTheme: const DialogThemeData(backgroundColor: surfaceColor),
    );
  }
}

// ── Main Shell with BottomNavigationBar ───────────────────────────────────────

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  void switchToTab(int index) => setState(() => _currentIndex = index);

  // Expose to children via InheritedWidget pattern
  // ignore: unused_element
  static _MainShellState of(BuildContext context) {
    return context.findAncestorStateOfType<_MainShellState>()!;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _LibraryWrapper(onOpenReader: () => switchToTab(1)),
          const ReaderScreen(),
          const ReviewScreen(),
          const DictionaryScreen(),
          const StatsScreen(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: 0.07), width: 0.5),
          ),
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _currentIndex,
          onTap: (i) => setState(() => _currentIndex = i),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.library_books_outlined),
              activeIcon: Icon(Icons.library_books),
              label: 'Library',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.subtitles_outlined),
              activeIcon: Icon(Icons.subtitles),
              label: 'Reader',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.flash_on_outlined),
              activeIcon: Icon(Icons.flash_on),
              label: 'Review',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.book_outlined),
              activeIcon: Icon(Icons.book),
              label: 'Dictionary',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart_outlined),
              activeIcon: Icon(Icons.bar_chart),
              label: 'Stats',
            ),
          ],
        ),
      ),
    );
  }
}

// A thin wrapper so library cards can trigger tab switch
class _LibraryWrapper extends ConsumerWidget {
  final VoidCallback onOpenReader;
  const _LibraryWrapper({required this.onOpenReader});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ShellCallback(
      onOpenReader: onOpenReader,
      child: const LibraryScreen(),
    );
  }
}
