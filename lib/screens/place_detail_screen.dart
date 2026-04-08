import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geocoding/geocoding.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:map_launcher/map_launcher.dart';
import 'package:provider/provider.dart';

import '../models/place.dart';
import '../services/place_store.dart';
import 'location_picker_screen.dart';
import 'photo_viewer_screen.dart';

class PlaceDetailScreen extends StatefulWidget {
  const PlaceDetailScreen({
    super.key,
    required this.placeId,
    required this.onShowOnMap,
  });

  final String placeId;
  final void Function(Place place) onShowOnMap;

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  Place? _currentPlace;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _syncControllers(Place place) {
    if (_currentPlace == null || _currentPlace!.id != place.id) {
      _nameController.text = place.name;
      _noteController.text = place.note ?? '';
    }
    _currentPlace = place;
  }

  Future<void> _saveChanges(Place place) async {
    if (_saving) {
      return;
    }

    setState(() {
      _saving = true;
    });

    final name = _nameController.text.trim();
    final note = _noteController.text.trim();
    final updated = place.copyWith(
      name: name.isEmpty ? 'Sans nom' : name,
      note: note.isEmpty ? null : note,
    );

    await context.read<PlaceStore>().updatePlace(updated);

    if (!mounted) {
      return;
    }

    setState(() {
      _saving = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lieu mis a jour.')),
    );
  }

  Future<void> _addPhoto(Place place) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Camera'),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Galerie'),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
            ],
          ),
        );
      },
    );

    if (source == null) {
      return;
    }

    final file = await _picker.pickImage(
      source: source,
      maxWidth: 2000,
      imageQuality: 88,
    );

    if (file == null || !mounted) {
      return;
    }

    final store = context.read<PlaceStore>();
    final savedPath = await store.saveImageForPlace(place.id, file);
    if (savedPath == null) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de sauvegarder la photo.')),
      );
      return;
    }

    await store.addPhoto(place.id, savedPath);
  }

  Future<void> _openNavigation(Place place) async {
    final coords = Coords(place.latitude, place.longitude);
    try {
      final availableMaps = await MapLauncher.installedMaps;
      if (!mounted) {
        return;
      }

      if (availableMaps.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aucune app de navigation detectee.')),
        );
        return;
      }

      if (availableMaps.length == 1) {
        await availableMaps.first.showDirections(
          destination: coords,
          destinationTitle: place.name,
        );
        return;
      }

      if (!mounted) {
        return;
      }

      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) {
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final map in availableMaps)
                  ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SvgPicture.asset(
                        map.icon,
                        width: 28,
                        height: 28,
                        placeholderBuilder: (_) =>
                            const Icon(Icons.map_outlined),
                      ),
                    ),
                    title: Text(map.mapName),
                    onTap: () {
                      Navigator.of(context).pop();
                      map.showDirections(
                        destination: coords,
                        destinationTitle: place.name,
                      );
                    },
                  ),
              ],
            ),
          );
        },
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Navigation indisponible.')),
      );
    }
  }

  void _openPhotoViewer(String path) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerScreen(path: path),
      ),
    );
  }

  Future<void> _confirmRemovePhoto(Place place, String path) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Supprimer cette photo ?'),
          content: const Text('Cette photo sera retiree du lieu.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      await context.read<PlaceStore>().removePhoto(place.id, path);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo supprimee.')),
      );
    }
  }

  Future<void> _changeLocation(Place place) async {
    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute<LatLng>(
        builder: (_) => LocationPickerScreen(
          initialCenter: LatLng(place.latitude, place.longitude),
        ),
      ),
    );

    if (picked == null || !mounted) {
      return;
    }

    String? city;
    try {
      final placemarks = await placemarkFromCoordinates(
        picked.latitude,
        picked.longitude,
      );
      if (placemarks.isNotEmpty) {
        final placemark = placemarks.first;
        city = placemark.locality ??
            placemark.subAdministrativeArea ??
            placemark.administrativeArea ??
            placemark.country;
      }
    } catch (_) {
      city = null;
    }

    final updated = place.copyWith(
      latitude: picked.latitude,
      longitude: picked.longitude,
      city: city ?? place.city,
    );

    await context.read<PlaceStore>().updatePlace(updated);

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Localisation mise a jour.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PlaceStore>(
      builder: (context, store, _) {
        final place = store.findById(widget.placeId);
        if (place == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Lieu')),
            body: const Center(child: Text('Lieu introuvable.')),
          );
        }

        _syncControllers(place);

        final extraPhotos = place.photoPaths.length > 1
            ? place.photoPaths.sublist(1)
            : <String>[];

        return Scaffold(
          appBar: AppBar(
            title: Text(place.name),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (place.coverPhoto != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: GestureDetector(
                      onTap: () => _openPhotoViewer(place.coverPhoto!),
                      onLongPress: () =>
                          _confirmRemovePhoto(place, place.coverPhoto!),
                      child: Image.file(
                        File(place.coverPhoto!),
                        height: 220,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  )
                else
                  Container(
                    height: 220,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(Icons.photo_outlined, size: 48),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nom du lieu',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.place_outlined),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        place.city ?? 'Ville inconnue',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _changeLocation(place),
                    icon: const Icon(Icons.edit_location_alt_outlined),
                    label: const Text('Modifier la localisation'),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _noteController,
                  decoration: const InputDecoration(
                    labelText: 'Note / description',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  minLines: 3,
                  maxLines: 6,
                  textInputAction: TextInputAction.done,
                  keyboardType: TextInputType.text,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                ),
                const SizedBox(height: 16),
                Text(
                  'Photos',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (extraPhotos.isEmpty)
                  Text(
                    'Ajoute des photos supplementaires pour ce lieu.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: extraPhotos.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemBuilder: (context, index) {
                      final path = extraPhotos[index];
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: GestureDetector(
                          onTap: () => _openPhotoViewer(path),
                          onLongPress: () => _confirmRemovePhoto(place, path),
                          child: Image.file(
                            File(path),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _addPhoto(place),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Ajouter une photo'),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _saving ? null : () => _saveChanges(place),
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Enregistrer les modifications'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          widget.onShowOnMap(place);
                          Navigator.of(context).pop();
                        },
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Afficher sur la carte'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _openNavigation(place),
                        icon: const Icon(Icons.directions),
                        label: const Text('Aller à ce lieu'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
