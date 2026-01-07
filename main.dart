import 'package:classfy/screens/add_task_page.dart';
import 'package:flutter/material.dart';
import 'package:classfy/screens/welcome_screen.dart';
import 'package:classfy/theme/theme.dart';
// Your updated UserProvider
import 'package:classfy/screens/signin_screen.dart';
import 'package:classfy/supabase_config.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initSupabase();

  runApp(const MyApp());
}



class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Flutter Demo',
      theme: lightMode,
      home: const WelcomeScreen(),
      routes: {
        '/addTask': (context) => const AddTaskPage(),
        '/login': (context) => const SignInScreen(),
      },
    );
  }
}
