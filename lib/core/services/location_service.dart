import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  Future<bool> ensurePermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('خدمة الموقع غير مفعلة. يرجى تفعيل GPS من الإعدادات.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception('تم رفض إذن الموقع. يرجى السماح بالوصول للموقع.');
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'إذن الموقع مرفوض نهائياً. يرجى تفعيله من إعدادات التطبيق.',
      );
    }

    return true;
  }

  static const unavailableMessage =
      'تعذر تحديد موقعك. تأكد من تفعيل GPS وحاول قرب نافذة أو في مكان مفتوح.';

  /// Gets the current position, waiting at most [timeLimit].
  ///
  /// Indoors a precise fix can take a long time or never arrive, so after the
  /// limit a recent last-known position is used if there is one. The extra
  /// [Future.timeout] guards against platforms that ignore the plugin's own
  /// time limit, so the caller never waits forever.
  Future<Position> getCurrentLocation({
    Duration timeLimit = const Duration(seconds: 20),
  }) async {
    await ensurePermission();
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeLimit,
        ),
      ).timeout(timeLimit + const Duration(seconds: 5));
    } on TimeoutException {
      final lastKnown = await _recentLastKnownPosition();
      if (lastKnown != null) return lastKnown;
      throw Exception(unavailableMessage);
    }
  }

  Future<Position?> _recentLastKnownPosition() async {
    try {
      final position = await Geolocator.getLastKnownPosition().timeout(
        const Duration(seconds: 3),
      );
      if (position == null) return null;
      final age = DateTime.now().difference(position.timestamp).abs();
      return age <= const Duration(minutes: 2) ? position : null;
    } catch (_) {
      return null;
    }
  }

  double distanceBetween({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) {
    return Geolocator.distanceBetween(
      startLatitude,
      startLongitude,
      endLatitude,
      endLongitude,
    );
  }
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => LocationService(),
);
