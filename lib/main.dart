import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'audio.dart';
import 'render/art.dart';
import 'store.dart';
import 'ui/look.dart';
import 'ui/title.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Oswald'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final store = await Store.open(), art = await Art.load();
  final audio = Audio()
    ..music = store.music
    ..sfx = store.sfx;
  audio.init(); // finishes in the background
  runApp(EmberhookApp(App(store, audio, art)));
}

class EmberhookApp extends StatelessWidget {
  const EmberhookApp(this.app, {super.key});
  final App app;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Emberhook',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Oswald', colorScheme: ColorScheme.fromSeed(seedColor: gold, brightness: Brightness.dark)),
        home: ScaffoldMessenger(child: Scaffold(backgroundColor: ink, body: TitlePage(app))),
      );
}
