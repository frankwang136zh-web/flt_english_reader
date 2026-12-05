import 'package:flutter/material.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'ui/container.dart';
import 'utils/common_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CommonStorage.preInit();
  await LiquidGlassShaders.ensureLoaded();
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => const AppContainer();
}
