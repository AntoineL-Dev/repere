import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/place.dart';

class PlaceStore extends ChangeNotifier {
  final List<Place> _places = [];
  bool _loaded = false;
  bool _isLoading = false;
  String? _focusedPlaceId;
  int _focusToken = 0;

  List<Place> get places => List.unmodifiable(_places);
  bool get isLoading => _isLoading;
  String? get focusedPlaceId => _focusedPlaceId;
  int get focusToken => _focusToken;

  Place? findById(String id) {
    try {
      return _places.firstWhere((place) => place.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> load() async {
    if (_loaded) {
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final file = await _getFile();
      if (await file.exists()) {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final data = jsonDecode(raw) as List<dynamic>;
          _places
            ..clear()
            ..addAll(
              data.map((item) => Place.fromJson(item as Map<String, dynamic>)),
            );
        }
      }
    } catch (_) {
      _places.clear();
    }

    _isLoading = false;
    _loaded = true;
    notifyListeners();
  }

  Future<void> addPlace(Place place) async {
    _places.insert(0, place);
    await _save();
    notifyListeners();
  }

  Future<void> updatePlace(Place place) async {
    final index = _places.indexWhere((item) => item.id == place.id);
    if (index == -1) {
      return;
    }
    _places[index] = place;
    await _save();
    notifyListeners();
  }

  Future<void> addPhoto(String placeId, String photoPath) async {
    final place = findById(placeId);
    if (place == null) {
      return;
    }
    final updated = place.copyWith(
      photoPaths: [...place.photoPaths, photoPath],
    );
    await updatePlace(updated);
  }

  Future<void> removePhoto(String placeId, String photoPath) async {
    final place = findById(placeId);
    if (place == null) {
      return;
    }
    final updatedPaths = List<String>.from(place.photoPaths);
    updatedPaths.remove(photoPath);
    await updatePlace(place.copyWith(photoPaths: updatedPaths));
    await _deleteFile(photoPath);
  }

  Future<void> removePlace(String placeId) async {
    final index = _places.indexWhere((place) => place.id == placeId);
    if (index == -1) {
      return;
    }
    final removed = _places.removeAt(index);
    await _save();
    await _deletePlaceFiles(removed.id);
    notifyListeners();
  }

  void focusOnPlace(String placeId) {
    _focusedPlaceId = placeId;
    _focusToken += 1;
    notifyListeners();
  }

  void clearFocus() {
    if (_focusedPlaceId == null) {
      return;
    }
    _focusedPlaceId = null;
    notifyListeners();
  }

  Future<String?> saveImageForPlace(String placeId, XFile image) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final placeDir = Directory(p.join(directory.path, 'places', placeId));
      if (!await placeDir.exists()) {
        await placeDir.create(recursive: true);
      }
      final extension = p.extension(image.path);
      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}${extension.isEmpty ? '.jpg' : extension}';
      final targetPath = p.join(placeDir.path, fileName);
      final saved = await File(image.path).copy(targetPath);
      return saved.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() async {
    final file = await _getFile();
    final data = _places.map((place) => place.toJson()).toList();
    await file.writeAsString(jsonEncode(data));
  }

  Future<File> _getFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File(p.join(directory.path, 'places.json'));
  }

  Future<void> _deletePlaceFiles(String placeId) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final placeDir = Directory(p.join(directory.path, 'places', placeId));
      if (await placeDir.exists()) {
        await placeDir.delete(recursive: true);
      }
    } catch (_) {
    }
  }

  Future<void> _deleteFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
    }
  }
}
