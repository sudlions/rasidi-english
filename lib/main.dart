import 'package:flutter/material.dart';

import 'data.dart';
import 'screens.dart';
import 'speaker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Store();
  await store.load();
  Speaker.rate = store.speechRate;
  runApp(WordlyApp(store: store));
}

class WordlyApp extends StatelessWidget {
  final Store store;
  const WordlyApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1E6F5C);
    return MaterialApp(
      title: 'رصيدي',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
        useMaterial3: true,
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: ListenableBuilder(
        listenable: store,
        builder: (context, _) => store.onboarded
            ? HomeShell(store: store)
            : SettingsScreen(store: store, firstRun: true),
      ),
    );
  }
}
