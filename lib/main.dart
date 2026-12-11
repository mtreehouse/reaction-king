import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/menu_screen.dart';
import 'settings.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final settings = await GameSettings.load();
  runApp(ReactionKingApp(settings: settings));
}

class ReactionKingApp extends StatelessWidget {
  const ReactionKingApp({super.key, required this.settings});
  final GameSettings settings;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '반응왕',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.white,
        scaffoldBackgroundColor: AppColors.bg,
        useMaterial3: true,
      ),
      home: MenuScreen(settings: settings),
    );
  }
}
