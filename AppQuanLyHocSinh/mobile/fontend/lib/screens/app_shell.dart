import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'dashboard_screen.dart';
import 'timetable_screen.dart';
import 'news_screen.dart';
import 'support_screen.dart';
import 'chat_screen.dart';
import '../l10n/app_localizations.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  static const List<Widget> _pages = <Widget>[
    HomeScreen(),
    TimetableScreen(),
    NewsScreen(),
    ChatScreen(),
    SupportScreen(),
    SettingsScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        backgroundColor: const Color(0xFF2575FC), // blue background
        selectedItemColor: Colors.white,
        unselectedItemColor: Colors.white70,
        selectedIconTheme: const IconThemeData(color: Colors.white),
        unselectedIconTheme: const IconThemeData(color: Colors.white70),
        items: [
          BottomNavigationBarItem(icon: const Icon(Icons.home), label: AppLocalizations.of(context).t('home')),
          BottomNavigationBarItem(icon: const Icon(Icons.schedule), label: AppLocalizations.of(context).t('timetable')),
          BottomNavigationBarItem(icon: const Icon(Icons.article), label: AppLocalizations.of(context).t('news')),
          BottomNavigationBarItem(icon: const Icon(Icons.chat_bubble_outline), label: AppLocalizations.of(context).t('chat')),
          BottomNavigationBarItem(icon: const Icon(Icons.help_outline), label: AppLocalizations.of(context).t('support')),
          BottomNavigationBarItem(icon: const Icon(Icons.settings), label: AppLocalizations.of(context).t('settings')),
        ],
      ),
    );
  }
}
