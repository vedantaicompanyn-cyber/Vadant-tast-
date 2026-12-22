import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_shell.dart';
import 'services/api_key.dart';
import 'state/assistant_state.dart';
import 'state/chat_state.dart';
import 'state/theme_state.dart';
import 'theme.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    await ApiKey.load();

    ErrorWidget.builder = (FlutterErrorDetails d) => Directionality(
          textDirection: TextDirection.ltr,
          child: Material(
            color: Colors.black,
            child: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'App Error:\n${d.exceptionAsString()}',
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                ),
              ),
            ),
          ),
        );

    final chat = ChatState();
    final assistant = AssistantState(chat);
    runApp(MultiProvider(
      providers: [
        ChangeNotifierProvider<ChatState>.value(value: chat),
        ChangeNotifierProvider<AssistantState>.value(value: assistant),
        ChangeNotifierProvider<ThemeState>(create: (_) => ThemeState()),
      ],
      child: const JarvisApp(),
    ));
  }, (error, stack) {
    debugPrint('Unhandled error: $error');
  });
}

class JarvisApp extends StatelessWidget {
  const JarvisApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Jarvis',
        debugShowCheckedModeBanner: false,
        theme: darkTheme(),
        home: const AppShell(),
      );
}
