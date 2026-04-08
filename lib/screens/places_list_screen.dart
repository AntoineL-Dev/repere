import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../models/place.dart';
import '../services/place_store.dart';
import 'place_detail_screen.dart';

enum PlaceSortMode {
  recent,
  city,
  proximity,
}

class PlacesListScreen extends StatefulWidget {
  const PlacesListScreen({super.key, required this.onShowOnMap});

  final void Function(Place place) onShowOnMap;

  @override
  State<PlacesListScreen> createState() => _PlacesListScreenState();
}

class _PlacesListScreenState extends State<PlacesListScreen> {
  final TextEditingController _searchController = TextEditingController();
  PlaceSortMode _sortMode = PlaceSortMode.recent;
  Position? _currentPosition;
  bool _locating = false;
  String? _locationError;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _ensureLocation() async {
    if (_locating) {
      return;
    }

    setState(() {
      _locating = true;
      _locationError = null;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _locationError = 'Active la localisation pour le tri proximite.';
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
          _locationError = 'Autorisation de localisation refusee.';
          _locating = false;
        });
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _locationError = 'Autorisation de localisation bloquee.';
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
        _currentPosition = position;
        _locating = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _locationError = 'Impossible de recuperer la localisation.';
        _locating = false;
      });
    }
  }

  Future<bool> _confirmDelete(BuildContext context, Place place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Supprimer ce lieu ?'),
          content: Text('"${place.name}" sera supprime de ton carnet.'),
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
      await context.read<PlaceStore>().removePlace(place.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lieu supprime.')),
        );
      }
    }

    return confirmed ?? false;
  }

  List<Place> _applyFilter(List<Place> places) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return places;
    }

    return places.where((place) {
      final name = place.name.toLowerCase();
      final city = (place.city ?? '').toLowerCase();
      return name.contains(query) || city.contains(query);
    }).toList();
  }

  List<Place> _applySort(List<Place> places) {
    if (_sortMode == PlaceSortMode.recent) {
      return places;
    }

    if (_sortMode == PlaceSortMode.proximity && _currentPosition != null) {
      final position = _currentPosition!;
      final sorted = List<Place>.from(places);
      sorted.sort((a, b) {
        final distanceA = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          a.latitude,
          a.longitude,
        );
        final distanceB = Geolocator.distanceBetween(
          position.latitude,
          position.longitude,
          b.latitude,
          b.longitude,
        );
        return distanceA.compareTo(distanceB);
      });
      return sorted;
    }

    final sorted = List<Place>.from(places);
    sorted.sort((a, b) {
      final cityA = (a.city ?? 'Ville inconnue').toLowerCase();
      final cityB = (b.city ?? 'Ville inconnue').toLowerCase();
      final compare = cityA.compareTo(cityB);
      if (compare != 0) {
        return compare;
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return sorted;
  }

  List<_PlaceListEntry> _buildEntries(List<Place> places) {
    if (_sortMode != PlaceSortMode.city) {
      return places.map(_PlaceListEntry.place).toList();
    }

    final entries = <_PlaceListEntry>[];
    String? currentCity;
    for (final place in places) {
      final city = (place.city ?? 'Ville inconnue').trim();
      if (currentCity != city) {
        currentCity = city;
        entries.add(_PlaceListEntry.header(currentCity));
      }
      entries.add(_PlaceListEntry.place(place));
    }
    return entries;
  }

  void _openDetails(Place place) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaceDetailScreen(
          placeId: place.id,
          onShowOnMap: widget.onShowOnMap,
        ),
      ),
    );
  }

  void _setSortMode(PlaceSortMode? mode) {
    if (mode == null) {
      return;
    }
    setState(() {
      _sortMode = mode;
    });
    if (mode == PlaceSortMode.proximity && _currentPosition == null) {
      _ensureLocation();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PlaceStore>(
      builder: (context, store, _) {
        final filtered = _applyFilter(store.places);
        final sorted = _applySort(filtered);
        final entries = _buildEntries(sorted);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Rechercher un lieu ou une ville',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  const Text('Trier:'),
                  const SizedBox(width: 8),
                  DropdownButton<PlaceSortMode>(
                    value: _sortMode,
                    onChanged: _setSortMode,
                    items: const [
                      DropdownMenuItem(
                        value: PlaceSortMode.recent,
                        child: Text('Recent'),
                      ),
                      DropdownMenuItem(
                        value: PlaceSortMode.city,
                        child: Text('Ville'),
                      ),
                      DropdownMenuItem(
                        value: PlaceSortMode.proximity,
                        child: Text('Proximité'),
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (_sortMode == PlaceSortMode.proximity)
                    _locating
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : IconButton(
                            onPressed: _ensureLocation,
                            icon: const Icon(Icons.my_location),
                            tooltip: 'Actualiser la localisation',
                          ),
                ],
              ),
            ),
            if (_sortMode == PlaceSortMode.proximity &&
                _locationError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  _locationError!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            Expanded(
              child: store.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : entries.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Aucun lieu enregistre. Ajoute ton premier spot avec le +.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: entries.length,
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            if (entry.isHeader) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  entry.header!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              );
                            }

                            final place = entry.place!;
                            final coverPhoto = place.coverPhoto;
                            final note = place.note?.trim() ?? '';

                            return Dismissible(
                              key: ValueKey(place.id),
                              direction: DismissDirection.endToStart,
                              confirmDismiss: (_) =>
                                  _confirmDelete(context, place),
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                color: Theme.of(context).colorScheme.error,
                                child: Icon(
                                  Icons.delete_outline,
                                  color:
                                      Theme.of(context).colorScheme.onError,
                                ),
                              ),
                              child: Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: ListTile(
                                  onTap: () => _openDetails(place),
                                  isThreeLine: note.isNotEmpty,
                                  leading: coverPhoto == null
                                      ? CircleAvatar(
                                          backgroundColor: Theme.of(context)
                                              .colorScheme
                                              .primaryContainer,
                                          child: const Icon(
                                              Icons.place_outlined),
                                        )
                                      : ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: Image.file(
                                            File(coverPhoto),
                                            width: 52,
                                            height: 52,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.broken_image_outlined,
                                            ),
                                          ),
                                        ),
                                  title: Text(place.name),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(place.city ?? 'Ville inconnue'),
                                      if (note.isNotEmpty)
                                        Text(
                                          note,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () =>
                                        _confirmDelete(context, place),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        );
      },
    );
  }
}

class _PlaceListEntry {
  const _PlaceListEntry.header(this.header) : place = null;
  const _PlaceListEntry.place(this.place) : header = null;

  final String? header;
  final Place? place;

  bool get isHeader => header != null;
}
