import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdManager {
  AdManager({
    required this.adUnitId,
    this.placeAddedCooldown = const Duration(minutes: 5),
    this.inactivityCooldown = const Duration(minutes: 10),
    this.inactivity = const Duration(minutes: 10),
  });

  final String adUnitId;
  final Duration placeAddedCooldown;
  final Duration inactivityCooldown;
  final Duration inactivity;

  static const String testInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  static const String _prefsAdsDisabled = 'ads_disabled';
  static const String _prefsLastAdShown = 'ads_last_shown_ms';
  static const String _prefsLastPlaceAdded = 'ads_last_place_added_ms';

  // Replace with your secret code before release.
  static const String _unlockCode = '42VieSpuB';

  SharedPreferences? _prefs;
  InterstitialAd? _interstitial;
  bool _isLoading = false;
  bool _isShowing = false;
  bool _adsDisabled = false;
  DateTime? _lastAdShown;
  DateTime? _lastPlaceAdded;

  bool get adsDisabled => _adsDisabled;

  Future<void> initialize() async {
    if (!Platform.isAndroid) {
      return;
    }
    _prefs = await SharedPreferences.getInstance();
    _adsDisabled = _prefs?.getBool(_prefsAdsDisabled) ?? false;
    _lastAdShown = _readTime(_prefsLastAdShown);
    _lastPlaceAdded = _readTime(_prefsLastPlaceAdded);
    await MobileAds.instance.initialize();
    if (!_adsDisabled) {
      _loadInterstitial();
    }
  }

  Future<void> recordPlaceAdded() async {
    _lastPlaceAdded = DateTime.now();
    await _writeTime(_prefsLastPlaceAdded, _lastPlaceAdded);
  }

  Future<void> maybeShowAfterPlaceAdded() async {
    await recordPlaceAdded();
    await _maybeShow(placeAddedCooldown);
  }

  Future<void> maybeShowAfterInactivity() async {
    if (_lastPlaceAdded == null) {
      return;
    }
    if (DateTime.now().difference(_lastPlaceAdded!) < inactivity) {
      return;
    }
    await _maybeShow(inactivityCooldown);
  }

  Future<bool> tryDisableAds(String code) async {
    if (code.trim() != _unlockCode) {
      return false;
    }
    _adsDisabled = true;
    await _prefs?.setBool(_prefsAdsDisabled, true);
    _interstitial?.dispose();
    _interstitial = null;
    return true;
  }

  Future<void> _maybeShow(Duration cooldown) async {
    if (!Platform.isAndroid || _adsDisabled) {
      return;
    }
    if (_isShowing || !_cooldownElapsed(cooldown)) {
      _loadIfNeeded();
      return;
    }
    if (_interstitial == null) {
      _loadIfNeeded();
      return;
    }
    _showInterstitial();
  }

  bool _cooldownElapsed(Duration cooldown) {
    if (_lastAdShown == null) {
      return true;
    }
    return DateTime.now().difference(_lastAdShown!) >= cooldown;
  }

  void _loadIfNeeded() {
    if (_interstitial == null && !_isLoading && !_adsDisabled) {
      _loadInterstitial();
    }
  }

  void _loadInterstitial() {
    if (_isLoading || _adsDisabled || !Platform.isAndroid) {
      return;
    }
    _isLoading = true;
    InterstitialAd.load(
      adUnitId: kReleaseMode ? adUnitId : testInterstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _interstitial = ad;
        },
        onAdFailedToLoad: (_) {
          _isLoading = false;
          _interstitial = null;
        },
      ),
    );
  }

  void _showInterstitial() {
    final ad = _interstitial;
    if (ad == null) {
      return;
    }
    _interstitial = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) async {
        _isShowing = true;
        _lastAdShown = DateTime.now();
        await _writeTime(_prefsLastAdShown, _lastAdShown);
      },
      onAdDismissedFullScreenContent: (ad) {
        _isShowing = false;
        ad.dispose();
        _loadIfNeeded();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        _isShowing = false;
        ad.dispose();
        _loadIfNeeded();
      },
    );
    ad.show();
  }

  DateTime? _readTime(String key) {
    final ms = _prefs?.getInt(key);
    if (ms == null) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> _writeTime(String key, DateTime? value) async {
    if (_prefs == null) {
      return;
    }
    if (value == null) {
      await _prefs!.remove(key);
      return;
    }
    await _prefs!.setInt(key, value.millisecondsSinceEpoch);
  }
}
