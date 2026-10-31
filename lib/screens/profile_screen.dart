import 'package:flutter/material.dart';

class ProfileScreen extends StatelessWidget {
  final VoidCallback onToggleTheme;
  final ThemeMode currentTheme;

  const ProfileScreen({
    super.key,
    required this.onToggleTheme,
    required this.currentTheme,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Saya'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const Icon(Icons.brightness_6),
            title: const Text('Ganti Tema'),
            subtitle: Text(
              currentTheme == ThemeMode.dark ? 'Mode Gelap' : 'Mode Terang',
            ),
            trailing: Switch(
              value: currentTheme == ThemeMode.dark,
              onChanged: (_) => onToggleTheme(),
            ),
          ),
        ],
      ),
    );
  }
}
