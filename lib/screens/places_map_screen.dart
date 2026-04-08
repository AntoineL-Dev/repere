import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:map_launcher/map_launcher.dart';
import 'package:provider/provider.dart';

import '../models/place.dart';
import '../services/place_store.dart';
import 'photo_viewer_screen.dart';

class PlacesMapScreen extends StatefulWidget {
  const PlacesMapScreen({super.key});

  @override
  State<PlacesMapScreen> createState() => _PlacesMapScreenState();
}

class _PlacesMapScreenState extends State<PlacesMapScreen>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  int _lastFocusToken = 0;
  late final AnimationController _mapAnimationController;
  LatLng _currentCenter = const LatLng(48.8566, 2.3522);
  double _currentZoom = 13;
  LatLng? _animationStart;
  LatLng? _animationTarget;
  double? _zoomStart;
  double? _zoomTarget;
  Completer<void>? _animationCompleter;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _mapAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )
      ..addListener(_handleMapAnimation)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _animationCompleter?.complete();
          _animationCompleter = null;
        }
      });
  }

  @override
  void dispose() {
    _mapAnimationController.dispose();
    super.dispose();
  }

  void _handleMapAnimation() {
    if (_animationStart == null ||
        _animationTarget == null ||
        _zoomStart == null ||
        _zoomTarget == null) {
      return;
    }

    final t = Curves.easeOutCubic.transform(_mapAnimationController.value);
    final lat = _animationStart!.latitude +
        (_animationTarget!.latitude - _animationStart!.latitude) * t;
    final lng = _animationStart!.longitude +
        (_animationTarget!.longitude - _animationStart!.longitude) * t;
    final zoom = _zoomStart! + (_zoomTarget! - _zoomStart!) * t;

    _mapController.move(LatLng(lat, lng), zoom);
  }

  Future<void> _animateMapTo(LatLng target, double zoom) {
    _animationCompleter?.complete();
    _animationCompleter = Completer<void>();
    _animationStart = _currentCenter;
    _zoomStart = _currentZoom;
    _animationTarget = target;
    _zoomTarget = zoom;
    _mapAnimationController.stop();
    _mapAnimationController.forward(from: 0);
    return _animationCompleter!.future;
  }

  LatLng _initialCenter(List<Place> places) {
    if (places.isNotEmpty) {
      final place = places.first;
      return LatLng(place.latitude, place.longitude);
    }

    return const LatLng(48.8566, 2.3522);
  }

  Future<void> _zoomToUserLocation() async {
    if (_locating) {
      return;
    }

    setState(() {
      _locating = true;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Active la localisation pour centrer la carte.'),
            ),
          );
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Autorisation de localisation refusee.'),
            ),
          );
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) {
        return;
      }

      await _animateMapTo(
        LatLng(position.latitude, position.longitude),
        15,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Impossible de recuperer ta localisation.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _locating = false;
        });
      }
    }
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

  void _showPlaceDetails(Place place) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final note = place.note?.trim() ?? '';
        final photos = place.photoPaths;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                place.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(place.city ?? 'Ville inconnue'),
              if (note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(note),
              ],
              const SizedBox(height: 12),
              AutoPhotoCarousel(photos: photos),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _openNavigation(place),
                icon: const Icon(Icons.directions),
                label: const Text('Aller à ce lieu'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleFocus(PlaceStore store, Place place) async {
    final targetZoom = _currentZoom < 15 ? 15.0 : _currentZoom;
    await _animateMapTo(
      LatLng(place.latitude, place.longitude),
      targetZoom,
    );
    if (!mounted) {
      return;
    }
    _showPlaceDetails(place);
    store.clearFocus();
  }

  Future<void> _handleMarkerTap(Place place) async {
    final targetZoom = _currentZoom < 15 ? 15.0 : _currentZoom;
    await _animateMapTo(
      LatLng(place.latitude, place.longitude),
      targetZoom,
    );
    if (!mounted) {
      return;
    }
    _showPlaceDetails(place);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PlaceStore>(
      builder: (context, store, _) {
        final places = store.places;
        if (_currentCenter == const LatLng(48.8566, 2.3522) && places.isNotEmpty) {
          _currentCenter = _initialCenter(places);
        }
        final focusedId = store.focusedPlaceId;
        if (focusedId != null && store.focusToken != _lastFocusToken) {
          final focused = store.findById(focusedId);
          if (focused != null) {
            _lastFocusToken = store.focusToken;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _handleFocus(store, focused);
              }
            });
          }
        }

        final markerPlaceMap = <Marker, Place>{};
        final markers = places.map((place) {
          final marker = Marker(
            key: ValueKey(place.id),
            point: LatLng(place.latitude, place.longitude),
            width: 48,
            height: 48,
            child: Icon(
              Icons.location_on,
              size: 40,
              color: Theme.of(context).colorScheme.primary,
            ),
          );
          markerPlaceMap[marker] = place;
          return marker;
        }).toList();

        return Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _initialCenter(places),
                initialZoom: places.isEmpty ? 5 : 13,
                onPositionChanged: (camera, _) {
                  _currentCenter = camera.center;
                  _currentZoom = camera.zoom;
                },
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.repere',
                ),
                MarkerClusterLayerWidget(
                  options: MarkerClusterLayerOptions(
                    markers: markers,
                    maxClusterRadius: 60,
                    size: const Size(44, 44),
                    alignment: Alignment.center,
                    disableClusteringAtZoom: 16,
                    zoomToBoundsOnClick: true,
                    centerMarkerOnClick: false,
                    spiderfyCluster: true,
                    showPolygon: false,
                    onMarkerTap: (marker) {
                      final place = markerPlaceMap[marker];
                      if (place != null) {
                        _handleMarkerTap(place);
                      }
                    },
                    builder: (context, clusterMarkers) {
                      return Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          clusterMarkers.length.toString(),
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimary,
                              ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            if (places.isEmpty)
              Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surface
                          .withOpacity(0.9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Ajoute un lieu pour le voir sur la carte.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 16,
              bottom: 24,
              child: FloatingActionButton.small(
                heroTag: 'locate_me',
                onPressed: _locating ? null : _zoomToUserLocation,
                child: _locating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
            ),
          ],
        );
      },
    );
  }
}

class AutoPhotoCarousel extends StatefulWidget {
  const AutoPhotoCarousel({super.key, required this.photos});

  final List<String> photos;

  @override
  State<AutoPhotoCarousel> createState() => _AutoPhotoCarouselState();
}

class _AutoPhotoCarouselState extends State<AutoPhotoCarousel> {
  static const Duration _idleDelay = Duration(seconds: 5);
  static const Duration _autoInterval = Duration(seconds: 8);
  static const Duration _tickInterval = Duration(seconds: 1);

  late final PageController _controller;
  Timer? _timer;
  int _pageIndex = 0;
  DateTime _lastInteraction = DateTime.now();
  DateTime _lastAutoScroll = DateTime.now();
  bool _autoScrolling = false;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant AutoPhotoCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.photos.length < 2) {
      _timer?.cancel();
      _timer = null;
      _pageIndex = 0;
    } else if (_timer == null) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startTimer() {
    if (widget.photos.length < 2) {
      return;
    }
    _timer?.cancel();
    _timer = Timer.periodic(_tickInterval, (_) {
      if (!mounted) {
        return;
      }
      final now = DateTime.now();
      if (now.difference(_lastInteraction) < _idleDelay) {
        return;
      }
      if (now.difference(_lastAutoScroll) < _autoInterval) {
        return;
      }
      final next = (_pageIndex + 1) % widget.photos.length;
      _lastAutoScroll = now;
      _autoScrolling = true;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _recordInteraction() {
    _autoScrolling = false;
    _lastInteraction = DateTime.now();
    _lastAutoScroll = _lastInteraction;
  }

  void _openPhoto(String path) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerScreen(path: path),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.photos.isEmpty) {
      return Container(
        height: 96,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'Aucune photo',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    if (widget.photos.length == 1) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: GestureDetector(
          onTap: () => _openPhoto(widget.photos.first),
          child: Image.file(
            File(widget.photos.first),
            width: double.infinity,
            height: 180,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
      );
    }

    return SizedBox(
      height: 180,
      child: Listener(
        onPointerDown: (_) => _recordInteraction(),
        onPointerMove: (_) => _recordInteraction(),
        child: PageView.builder(
          controller: _controller,
          itemCount: widget.photos.length,
          onPageChanged: (index) {
            _pageIndex = index;
            if (_autoScrolling) {
              _autoScrolling = false;
            } else {
              _recordInteraction();
            }
          },
          itemBuilder: (context, index) {
            final path = widget.photos[index];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: GestureDetector(
                  onTap: () => _openPhoto(path),
                  child: Image.file(
                    File(path),
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
