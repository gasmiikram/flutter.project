import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://plrmqefoyobgclxqjlqk.supabase.co';
const supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBscm1xZWZveW9iZ2NseHFqbHFrIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDc1MDYyOTcsImV4cCI6MjA2MzA4MjI5N30.w2GpkVOYcr9hV_-WUJBVz0y3QCEwUwWjzFygDrbttGg'; // ⚠️ Replace with your actual anon key

Future<void> initSupabase() async {
  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
  );
}
