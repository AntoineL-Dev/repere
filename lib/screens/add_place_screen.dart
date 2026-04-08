import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/place.dart';
import '../services/ad_manager.dart';
import 'photo_viewer_screen.dart';
import '../services/place_store.dart';

class AddPlaceScreen extends StatefulWidget {
  const AddPlaceScreen({super.key, required this.onPlaceAdded});

  final VoidCallback onPlaceAdded;

  @override
  State<AddPlaceScreen> createState() => AddPlaceScreenState();
}

class AddPlaceScreenState extends State<AddPlaceScreen> {
  final TextEditingController _nameController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  Position? _position;
  String? _city;
  XFile? _image;
  bool _locating = false;
  bool _resolvingCity = false;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    refreshLocation();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> refreshLocation() async {
    if (_locating) {
      return;
    }

    setState(() {
      _locating = true;
      _resolvingCity = false;
      _locationError = null;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _position = null;
          _city = null;
          _locationError = 'Active la localisation pour enregistrer un lieu.';
          _locating = false;
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        setState(() {
          _position = null;
          _city = null;
          _locationError = 'Autorisation de localisation refusee.';
          _locating = false;
        });
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _position = null;
          _city = null;
          _locationError =
              'Autorisation de localisation bloquee dans les reglages.';
          _locating = false;
        });
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _resolvingCity = true;
      });

      String? city;
      try {
        final placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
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

      setState(() {
        _position = position;
        _city = city;
        _locating = false;
        _resolvingCity = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _position = null;
        _city = null;
        _locationError = 'Impossible de recuperer la localisation.';
        _locating = false;
        _resolvingCity = false;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _image = file;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo indisponible sur cet appareil.'),
        ),
      );
    }
  }

  Future<void> _savePlace() async {
    final position = _position;
    if (position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Localisation manquante.'),
        ),
      );
      return;
    }

    final name = _nameController.text.trim();
    final placeId = DateTime.now().millisecondsSinceEpoch.toString();
    final store = context.read<PlaceStore>();
    String? savedImage;
    if (_image != null) {
      savedImage = await store.saveImageForPlace(placeId, _image!);
    }

    final place = Place(
      id: placeId,
      name: name.isEmpty ? 'Sans nom' : name,
      city: _city,
      note: null,
      photoPaths: [
        if (savedImage != null) savedImage,
      ],
      latitude: position.latitude,
      longitude: position.longitude,
      createdAt: DateTime.now(),
    );

    await store.addPlace(place);

    if (!mounted) {
      return;
    }

    if (_image != null && savedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo non sauvegardee, le lieu est enregistre sans.'),
        ),
      );
    }

    setState(() {
      _nameController.clear();
      _image = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Lieu ajoute a ton carnet.'),
      ),
    );

    widget.onPlaceAdded();
    context.read<AdManager>().maybeShowAfterPlaceAdded();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locationLabel = _locating
        ? 'Localisation en cours...'
        : _position == null
            ? (_locationError ?? 'Localisation non definie.')
            : _resolvingCity
                ? 'Ville en cours...'
                : (_city == null || _city!.trim().isEmpty)
                    ? 'Ville non trouvee.'
                    : _city!;

    final canSave = _position != null && !_locating;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Nouveau lieu',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.my_location,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            locationLabel,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    if (_locating) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ],
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: refreshLocation,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Actualiser la localisation'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Nom du lieu',
                hintText: 'Ex: Cafe prefere, spot photo...',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 16),
            Text(
              'Photo',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Container(
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: theme.dividerColor),
                borderRadius: BorderRadius.circular(12),
                color: theme.colorScheme.surfaceContainerHighest,
              ),
              alignment: Alignment.center,
              child: _image == null
                  ? Text(
                      'Aucune photo',
                      style: theme.textTheme.bodyMedium,
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  PhotoViewerScreen(path: _image!.path),
                            ),
                          );
                        },
                        child: Image.file(
                          File(_image!.path),
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Camera'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Galerie'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: canSave ? _savePlace : null,
              icon: const Icon(Icons.save),
              label: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}
