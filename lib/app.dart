import 'package:flutter/material.dart';
import 'screens.dart';

class ClearViewApp extends StatelessWidget {
  const ClearViewApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ClearView',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF3478E5),
            brightness: Brightness.light,
          ),
          scaffoldBackgroundColor: const Color(0xFFF5F7FA),
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE9EDF3)),
            ),
          ),
        ),
        home: const ClearViewShell(),
      );
}
