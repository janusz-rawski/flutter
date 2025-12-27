import 'package:flutter/material.dart';
import 'screens/stations_list_screen.dart';

void main() {
  runApp(const RadioPanelApp());
}

class RadioPanelApp extends StatelessWidget {
  const RadioPanelApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Radio Panel',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        useMaterial3: true,
      ),
      home: const StationsListScreen(),
    );
  }
}
