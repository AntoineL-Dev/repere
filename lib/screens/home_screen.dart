import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'add_place_screen.dart';
import '../models/place.dart';
import 'places_list_screen.dart';
import 'places_map_screen.dart';
import '../services/ad_manager.dart';
import '../services/place_store.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<AddPlaceScreenState> _addPlaceKey =
      GlobalKey<AddPlaceScreenState>();
  int _currentIndex = 0;
  Timer? _unlockTimer;

  void _onTabSelected(int index) {
    setState(() {
      _currentIndex = index;
    });

    if (index == 1) {
      _addPlaceKey.currentState?.refreshLocation();
    }

    context.read<AdManager>().maybeShowAfterInactivity();
  }

  void _showPlaceOnMap(Place place) {
    context.read<PlaceStore>().focusOnPlace(place.id);
    _onTabSelected(2);
  }

  String _titleForIndex(int index) {
    switch (index) {
      case 0:
        return 'Mes lieux';
      case 1:
        return 'Ajouter';
      case 2:
        return 'Carte';
      default:
        return 'Repère';
    }
  }

  void _startUnlockTimer() {
    _unlockTimer?.cancel();
    _unlockTimer = Timer(const Duration(seconds: 10), () {
      _unlockTimer = null;
      _showAdUnlockDialog();
    });
  }

  void _cancelUnlockTimer() {
    _unlockTimer?.cancel();
    _unlockTimer = null;
  }

  Future<void> _showAdUnlockDialog() async {
    final adManager = context.read<AdManager>();
    if (adManager.adsDisabled) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Les pubs sont deja desactivees.')),
      );
      return;
    }

    final controller = TextEditingController();
    String? error;
    final unlocked = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Code de desactivation'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: controller,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Mot de passe',
                      errorText: error,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () async {
                    final success =
                        await adManager.tryDisableAds(controller.text);
                    if (success) {
                      if (context.mounted) {
                        Navigator.of(context).pop(true);
                      }
                    } else {
                      setState(() {
                        error = 'Code incorrect.';
                      });
                    }
                  },
                  child: const Text('Valider'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();

    if (!mounted) {
      return;
    }
    if (unlocked == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pubs desactivees.')),
      );
    }
  }

  @override
  void dispose() {
    _unlockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_titleForIndex(_currentIndex)),
        actions: [
          GestureDetector(
            onTapDown: (_) => _startUnlockTimer(),
            onTapUp: (_) => _cancelUnlockTimer(),
            onTapCancel: _cancelUnlockTimer,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: Text(
                  'Repère',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          PlacesListScreen(onShowOnMap: _showPlaceOnMap),
          AddPlaceScreen(
            key: _addPlaceKey,
            onPlaceAdded: () => _onTabSelected(0),
          ),
          const PlacesMapScreen(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTabSelected,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.list_alt),
            label: 'Lieux',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_circle_outline),
            label: 'Ajouter',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.map_outlined),
            label: 'Carte',
          ),
        ],
      ),
    );
  }
}
