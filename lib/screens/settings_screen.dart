// lib/screens/settings_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/settings_service.dart';
import '../services/sound_service.dart';
import '../services/ad_service.dart';
import 'about_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late SettingsService _settingsService;
  bool _isResetting = false;
  bool _privacyOptions = false;

  @override
  void initState() {
    super.initState();
    _settingsService = context.read<SettingsService>();
    context.read<AdService>().isPrivacyOptionsRequired().then((required) {
      if (mounted && required) setState(() => _privacyOptions = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settingsService = context.read<SettingsService>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paramètres'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Consumer3<SettingsService, SoundService, AdService>(
        builder: (context, settings, sound, adService, child) {
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildSectionHeader('Apparence'),
                    SwitchListTile(
                      title: const Text('Mode sombre'),
                      subtitle: const Text('Activer le thème sombre'),
                      value: settings.isDarkMode,
                      secondary: const Icon(Icons.dark_mode),
                      onChanged: _handleDarkModeChange,
                    ),
                    const Divider(height: 32),

                    _buildSectionHeader('Audio'),
                    SwitchListTile(
                      title: const Text('Musique'),
                      subtitle: const Text('Activer la musique de fond'),
                      value: sound.musicEnabled,
                      secondary: const Icon(Icons.music_note),
                      onChanged: sound.setMusicEnabled,
                    ),
                    SwitchListTile(
                      title: const Text('Effets sonores'),
                      subtitle: const Text('Activer les sons du jeu'),
                      value: sound.soundEffectsEnabled,
                      secondary: const Icon(Icons.volume_up),
                      onChanged: sound.setSoundEffectsEnabled,
                    ),
                    ListTile(
                      title: const Text('Volume musique'),
                      leading: const Icon(Icons.volume_down),
                      subtitle: Slider(
                        value: sound.musicVolume,
                        onChanged: sound.setMusicVolume,
                        min: 0,
                        max: 1,
                        divisions: 10,
                        label: (sound.musicVolume * 100).round().toString(),
                      ),
                    ),
                    ListTile(
                      title: const Text('Volume effets'),
                      leading: const Icon(Icons.volume_up),
                      subtitle: Slider(
                        value: sound.soundEffectsVolume,
                        onChanged: sound.setSoundEffectsVolume,
                        min: 0,
                        max: 1,
                        divisions: 10,
                        label:
                            (sound.soundEffectsVolume * 100).round().toString(),
                      ),
                    ),
                    const Divider(height: 32),

                    _buildSectionHeader('Informations'),
                    ListTile(
                      leading: const Icon(
                        Icons.info_outline,
                        color: Colors.blue,
                      ),
                      title: const Text('À propos'),
                      subtitle: const Text(
                        'Informations sur le jeu et l\'équipe',
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AboutScreen(),
                          ),
                        );
                      },
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    ),
                    if (_privacyOptions)
                      ListTile(
                        leading: const Icon(
                          Icons.privacy_tip_outlined,
                          color: Colors.blue,
                        ),
                        title: const Text('Choix de confidentialité'),
                        subtitle: const Text('Publicités et consentement'),
                        onTap: adService.showPrivacyOptions,
                      ),
                    ListTile(
                      leading: const Icon(Icons.restart_alt, color: Colors.red),
                      title: const Text(
                        'Effacer mes scores',
                        style: TextStyle(color: Colors.red),
                      ),
                      onTap:
                          _isResetting
                              ? null
                              : () => _showResetConfirmation(context),
                      trailing:
                          _isResetting
                              ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : null,
                    ),
                  ],
                ),
              ),

            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Future<void> _handleDarkModeChange(bool value) async {
    try {
      await _settingsService.setDarkMode(value);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Erreur lors de la modification du thème'),
          ),
        );
      }
    }
  }

  Future<void> _showResetConfirmation(BuildContext context) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Effacer les scores ?'),
                content: const Text(
                  'Tes records et tes badges seront effacés définitivement. '
                  'Tes pièces et tes achats sont conservés.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Annuler'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text(
                      'Effacer',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
        ) ??
        false;

    if (confirmed && context.mounted) {
      setState(() => _isResetting = true);
      try {
        await _settingsService.resetScores();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Scores effacés')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Les scores n\'ont pas pu être effacés')),
          );
        }
      } finally {
        if (context.mounted) {
          setState(() => _isResetting = false);
        }
      }
    }
  }
}
