/// Farm Boundary Card Widget
/// Entry card and map-based GPS capture for farm boundary
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/themes/app_theme.dart';
import '../../../../core/utils/geojson_helper.dart';
import '../../../../shared/services/map_tile_cache_service.dart';
import '../../../../shared/widgets/modals/modal_sheet.dart';
import 'boundary_preview.dart';

/// Boundary point model for farm coordinates
class BoundaryPoint {
  final double latitude;
  final double longitude;
  final int? order;

  const BoundaryPoint({
    required this.latitude,
    required this.longitude,
    this.order,
  });

  int get index => (order ?? 0) + 1;

  LatLng toLatLng() => LatLng(latitude, longitude);

  Map<String, dynamic> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    if (order != null) 'order': order,
  };

  factory BoundaryPoint.fromLatLng(LatLng latLng, {int? order}) =>
      BoundaryPoint(
        latitude: latLng.latitude,
        longitude: latLng.longitude,
        order: order,
      );

  /// Convert list of BoundaryPoints to GeoJSON Polygon format
  static Map<String, dynamic> toGeoJson(List<BoundaryPoint> points) {
    final pointData = points
        .map(
          (p) =>
              BoundaryPointData(latitude: p.latitude, longitude: p.longitude),
        )
        .toList();
    return GeoJsonHelper.fromBoundaryPoints(pointData);
  }
}

// ---------------------------------------------------------------------------
// Entry card
// ---------------------------------------------------------------------------

/// Farm boundary capture card - entry point widget
class FarmBoundaryCard extends StatefulWidget {
  final List<BoundaryPoint> points;
  final ValueChanged<List<BoundaryPoint>> onBoundaryChanged;

  /// When non-null, shows a red border and error text below the card.
  final String? errorText;

  const FarmBoundaryCard({
    this.points = const [],
    required this.onBoundaryChanged,
    this.errorText,
    super.key,
  });

  @override
  State<FarmBoundaryCard> createState() => _FarmBoundaryCardState();
}

class _FarmBoundaryCardState extends State<FarmBoundaryCard> {
  List<BoundaryPoint> _points = [];

  @override
  void initState() {
    super.initState();
    _points = List.from(widget.points);
  }

  bool get _isValid => _points.length >= 3;

  @override
  void didUpdateWidget(covariant FarmBoundaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _points = List.from(widget.points);
  }

  Future<void> _openCaptureSheet() async {
    final sheetHeight = MediaQuery.of(context).size.height * 0.90;
    final result = await showCustomBottomSheet<List<BoundaryPoint>>(
      context: context,
      showDragHandle: false,
      fixedHeight: sheetHeight,
      child: BoundaryMapCaptureSheet(existingPoints: _points),
    );
    if (result != null && mounted) {
      setState(() => _points = result);
      widget.onBoundaryChanged(_points);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null && !_isValid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: _openCaptureSheet,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isValid ? Colors.green.shade50 : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _isValid
                    ? Colors.green
                    : hasError
                    ? Colors.red
                    : Colors.grey.shade300,
                width: 1,
              ),
            ),
            child: Row(
              children: [
                _buildIcon(),
                const SizedBox(width: 16),
                Expanded(child: _buildContent()),
                Icon(
                  Icons.chevron_right,
                  color: _isValid ? Colors.green : Colors.grey,
                ),
              ],
            ),
          ),
        ),
        if (_points.isNotEmpty)
          BoundaryPreviewButton(
            points: _points.map((point) => point.toLatLng()).toList(),
          ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 16),
            child: Text(
              widget.errorText!,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildIcon() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: _isValid
            ? Colors.green.withValues(alpha: 0.2)
            : AppTheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        _isValid ? Icons.check_circle : Icons.map_outlined,
        color: _isValid ? Colors.green : AppTheme.primary,
        size: 24,
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Farm Boundary',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          _isValid
              ? '${_points.length} points marked'
              : 'Tap to capture farm points',
          style: TextStyle(
            fontSize: 14,
            color: _isValid ? Colors.green.shade700 : Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Capture sheet
// ---------------------------------------------------------------------------

/// Map-based boundary capture sheet
class BoundaryMapCaptureSheet extends StatefulWidget {
  final List<BoundaryPoint> existingPoints;
  final ValueChanged<List<BoundaryPoint>>? onSaved;
  final bool closeOnSave;
  final bool showHeader;

  const BoundaryMapCaptureSheet({
    required this.existingPoints,
    this.onSaved,
    this.closeOnSave = true,
    this.showHeader = true,
    super.key,
  });

  @override
  State<BoundaryMapCaptureSheet> createState() =>
      _BoundaryMapCaptureSheetState();
}

class _BoundaryMapCaptureSheetState extends State<BoundaryMapCaptureSheet> {
  final MapController _mapController = MapController();
  List<BoundaryPoint> _points = [];
  LatLng? _currentLocation;
  double _currentAccuracy = 0;
  bool _isCapturing = false;
  bool _isLoadingLocation = true;
  bool _isWarmingUp = false;
  String? _error;
  bool _followUser = true;
  Completer<Position?>? _pendingCapture;
  DateTime? _captureRequestedAt;

  // Diagnostic metadata only. None of these fields influence capture decisions.
  static int _nextGpsSession = 0;
  late final int _gpsSession = ++_nextGpsSession;
  int _gpsStreamSequence = 0;
  int _gpsAttemptSequence = 0;
  int? _gpsActiveAttempt;
  DateTime? _gpsStreamReceivedAt;
  String? _gpsMapOrigin;
  String? _gpsSelectedSource;
  Position? _gpsSelectedPosition;
  DateTime? _gpsSelectedReceivedAt;
  int? _gpsSelectedStreamSequence;

  StreamSubscription<Position>? _positionStream;

  // Default to Tanzania centre if GPS fails
  static const _defaultCenter = LatLng(-6.369028, 34.888822);
  static const _defaultZoom = 18.0;
  static const _captureTimeout = Duration(seconds: 60);
  static const _maximumCaptureFixAge = Duration(seconds: 5);
  static const _captureAccuracyLimitMetres = 30.0;
  static const _waitingForGps = 'Waiting for GPS signal, move to an open area';

  void _logGps(
    String event, {
    int? attemptId,
    String? source,
    Position? position,
    DateTime? receivedAt,
    int? streamSequence,
    double? latitude,
    double? longitude,
    Map<String, Object?> details = const {},
  }) {
    if (!kDebugMode) return;
    final now = DateTime.now();
    Object number(double? value) => value == null
        ? 'unknown'
        : value.isFinite
        ? value
        : value.toString();
    final record = {
      'event': event,
      'sessionId': _gpsSession,
      'attemptId': attemptId,
      'loggedAt': now.toIso8601String(),
      'source': source ?? 'unknown',
      'provider': 'unknown_not_exposed_by_geolocator',
      'latitude': number(latitude ?? position?.latitude),
      'longitude': number(longitude ?? position?.longitude),
      'fixTimestamp': position?.timestamp.toIso8601String() ?? 'unknown',
      'accuracyMetres': number(position?.accuracy),
      'receivedAt': receivedAt?.toIso8601String() ?? 'unknown',
      'fixAgeMs': position == null
          ? 'unknown'
          : now.difference(position.timestamp).inMilliseconds,
      'timeSinceUpdateMs': receivedAt == null
          ? 'unknown'
          : now.difference(receivedAt).inMilliseconds,
      'streamSequence': streamSequence ?? 'unknown',
      'latestStreamSequence': _gpsStreamSequence,
      'pointCount': _points.length,
      ...details,
    };
    debugPrint('[FarmGPS] ${jsonEncode(record)}');
  }

  void _logGpsSelection(
    String source,
    double latitude,
    double longitude, {
    Position? position,
    DateTime? receivedAt,
    int? streamSequence,
  }) {
    if (!kDebugMode) return;
    _gpsSelectedSource = source;
    _gpsSelectedPosition = position;
    _gpsSelectedReceivedAt = receivedAt;
    _gpsSelectedStreamSequence = streamSequence;
    _logGps(
      'capture_source_selected',
      attemptId: _gpsActiveAttempt,
      source: source,
      position: position,
      receivedAt: receivedAt,
      streamSequence: streamSequence,
      latitude: latitude,
      longitude: longitude,
      details: {'mapOrigin': _gpsMapOrigin ?? 'unknown'},
    );
  }

  @override
  void initState() {
    super.initState();
    _points = List.from(widget.existingPoints);
    _initializeLocation();
  }

  @override
  void dispose() {
    _logGps('stream_dispose');
    _pendingCapture?.complete(null);
    _pendingCapture = null;
    _positionStream?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  // ── location init ─────────────────────────────────────────────────────────

  Future<void> _initializeLocation() async {
    _logGps('initialization_started');
    setState(() {
      _isLoadingLocation = true;
      _isWarmingUp = false;
    });

    final hasPermission = await _checkAndRequestPermission();
    _logGps(
      'initialization_permission_result',
      details: {'allowed': hasPermission},
    );
    if (!hasPermission) return;

    // Warm-up GPS with lower accuracy to prime the hardware quickly.
    // Using bestForNavigation here on Android 16 always times out on cold
    // start and may leave FusedLocationProviderClient in a transient state.
    setState(() => _isWarmingUp = true);
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 5),
        ),
      );
      _logGps(
        'warmup_result',
        source: 'warmup_request',
        position: position,
        receivedAt: DateTime.now(),
      );
    } catch (error, stackTrace) {
      _logGps(
        'warmup_error',
        details: {
          'error': error.toString(),
          'stackTrace': stackTrace.toString(),
        },
      );
    }
    if (!mounted) return;
    setState(() => _isWarmingUp = false);

    await _getCurrentLocation();
    _startPositionStream();
    _logGps('initialization_completed');
  }

  Future<bool> _checkAndRequestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    _logGps('location_service_status', details: {'enabled': serviceEnabled});
    if (!serviceEnabled) {
      setState(() {
        _error = 'Please enable location services';
        _isLoadingLocation = false;
      });
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    _logGps('permission_checked', details: {'permission': permission.name});
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      _logGps('permission_requested', details: {'permission': permission.name});
    }
    if (permission == LocationPermission.denied) {
      setState(() {
        _error = 'Location permission denied';
        _isLoadingLocation = false;
      });
      return false;
    }
    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _error =
            'Location permission permanently denied. Please enable in settings.';
        _isLoadingLocation = false;
      });
      return false;
    }
    return true;
  }

  Future<void> _getCurrentLocation() async {
    _logGps('initial_position_request_started');
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          timeLimit: Duration(seconds: 15),
        ),
      );
      final receivedAt = kDebugMode ? DateTime.now() : null;
      _logGps(
        'initial_position_received',
        source: 'initial_position_request',
        position: position,
        receivedAt: receivedAt,
      );
      if (!mounted) return;
      if (kDebugMode) {
        _gpsMapOrigin = 'initial_position_request';
      }
      setState(() {
        _currentLocation = LatLng(position.latitude, position.longitude);
        _isLoadingLocation = false;
      });
      _mapController.move(_currentLocation!, _defaultZoom);
    } catch (error, stackTrace) {
      _logGps(
        'initial_position_error',
        details: {
          'error': error.toString(),
          'stackTrace': stackTrace.toString(),
        },
      );
      if (!mounted) return;
      if (kDebugMode) {
        _gpsMapOrigin = 'default_center';
      }
      setState(() {
        _currentLocation = _defaultCenter;
        _isLoadingLocation = false;
      });
      _logGps('map_default_center_used');
    }
  }

  void _startPositionStream() {
    // Use distanceFilter: 0 so the first position fires immediately.
    // With distanceFilter: 2 the stream could stay silent while stationary.
    const settings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 0,
    );
    _logGps(
      'stream_start_requested',
      details: {
        'accuracy': settings.accuracy.name,
        'distanceFilterMetres': settings.distanceFilter,
      },
    );
    _positionStream = Geolocator.getPositionStream(locationSettings: settings)
        .listen(
          _onPositionUpdate,
          onError: (Object error, StackTrace stackTrace) {
            _logGps(
              'stream_error',
              details: {
                'error': error.toString(),
                'stackTrace': stackTrace.toString(),
              },
            );
            final pending = _pendingCapture;
            _pendingCapture = null;
            pending?.completeError(error, stackTrace);
          },
          onDone: () {
            final pending = _pendingCapture;
            _pendingCapture = null;
            pending?.completeError(StateError('Location stream stopped'));
          },
        );
    _logGps('stream_subscribed');
  }

  void _onPositionUpdate(Position position) {
    if (!mounted) return;
    if (kDebugMode) {
      _gpsStreamSequence++;
      _gpsStreamReceivedAt = DateTime.now();
      _gpsMapOrigin = 'stream_update';
      _logGps(
        'stream_update',
        attemptId: _gpsActiveAttempt,
        source: 'live_stream',
        position: position,
        receivedAt: _gpsStreamReceivedAt,
        streamSequence: _gpsStreamSequence,
      );
    }
    final newPos = LatLng(position.latitude, position.longitude);
    final accuracy = position.accuracy;

    final pending = _pendingCapture;
    final requestedAt = _captureRequestedAt;
    if (pending != null && requestedAt != null) {
      final now = DateTime.now();
      final fresh =
          !position.timestamp.isBefore(requestedAt) &&
          !position.timestamp.isAfter(now) &&
          now.difference(position.timestamp) <= _maximumCaptureFixAge;
      final accurate =
          position.accuracy.isFinite &&
          position.accuracy > 0 &&
          position.accuracy < _captureAccuracyLimitMetres;
      if (fresh && accurate) {
        _pendingCapture = null;
        pending.complete(position);
      } else {
        _logGps(
          'capture_fix_ignored',
          attemptId: _gpsActiveAttempt,
          source: 'live_stream',
          position: position,
          details: {
            'reason': fresh ? 'insufficient_accuracy' : 'stale_or_future_fix',
          },
        );
      }
    }

    setState(() {
      _currentAccuracy = accuracy;
      _currentLocation = newPos;
    });

    if (_followUser) {
      _mapController.move(newPos, _mapController.camera.zoom);
    }
  }

  // ── capture ───────────────────────────────────────────────────────────────

  Future<void> _capturePoint() async {
    final attemptId = kDebugMode ? ++_gpsAttemptSequence : null;
    if (!mounted || _isCapturing || _isLoadingLocation) {
      _logGps(
        'capture_ignored',
        attemptId: attemptId,
        details: {
          'mounted': mounted,
          'isCapturing': _isCapturing,
          'isLoadingLocation': _isLoadingLocation,
        },
      );
      return;
    }
    if (kDebugMode) _gpsActiveAttempt = attemptId;
    _logGps('capture_started', attemptId: attemptId);
    HapticFeedback.mediumImpact();
    setState(() {
      _isCapturing = true;
      _error = null;
    });

    // Match the millisecond precision of Android location timestamps.
    _captureRequestedAt = DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().millisecondsSinceEpoch,
    );
    final pending = Completer<Position?>();
    _pendingCapture = pending;
    try {
      _logGps(
        'capture_waiting_for_stream',
        attemptId: attemptId,
        source: 'next_stream_fix',
        details: {'timeoutSeconds': _captureTimeout.inSeconds},
      );
      final position = await pending.future.timeout(_captureTimeout);
      if (!mounted || position == null) return;
      _logGpsSelection(
        'next_stream_fix',
        position.latitude,
        position.longitude,
        position: position,
        receivedAt: _gpsStreamReceivedAt,
        streamSequence: _gpsStreamSequence,
      );
      _addCapturedPoint(position.latitude, position.longitude);
    } catch (error, stackTrace) {
      _logGps(
        error is TimeoutException ? 'capture_timeout' : 'capture_error',
        attemptId: attemptId,
        details: {
          'error': error.toString(),
          'stackTrace': stackTrace.toString(),
        },
      );
      if (mounted) setState(() => _error = _waitingForGps);
    } finally {
      if (identical(_pendingCapture, pending)) _pendingCapture = null;
      _captureRequestedAt = null;
      _logGps('capture_finished', attemptId: attemptId);
      if (kDebugMode) _gpsActiveAttempt = null;
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  void _addCapturedPoint(double latitude, double longitude) {
    if (!mounted) return;
    final duplicate = _points.any(
      (point) => point.latitude == latitude && point.longitude == longitude,
    );
    if (duplicate) {
      if (kDebugMode) {
        final matchedIndex = _points.indexWhere(
          (point) => point.latitude == latitude && point.longitude == longitude,
        );
        _logGps(
          'capture_duplicate_rejected',
          attemptId: _gpsActiveAttempt,
          source: _gpsSelectedSource,
          position: _gpsSelectedPosition,
          receivedAt: _gpsSelectedReceivedAt,
          streamSequence: _gpsSelectedStreamSequence,
          latitude: latitude,
          longitude: longitude,
          details: {
            'matchedCornerIndex': matchedIndex + 1,
            'matchedLatitude': _points[matchedIndex].latitude,
            'matchedLongitude': _points[matchedIndex].longitude,
          },
        );
      }
      setState(() {
        _error = 'These coordinates have already been captured.';
      });
      return;
    }
    final newPoint = BoundaryPoint(
      latitude: latitude,
      longitude: longitude,
      order: _points.length,
    );
    setState(() {
      _points.add(newPoint);
      _currentLocation = LatLng(latitude, longitude);
    });
    if (kDebugMode) {
      _gpsMapOrigin = 'captured_point_from_${_gpsSelectedSource ?? 'unknown'}';
    }
    _logGps(
      'capture_accepted',
      attemptId: _gpsActiveAttempt,
      source: _gpsSelectedSource,
      position: _gpsSelectedPosition,
      receivedAt: _gpsSelectedReceivedAt,
      streamSequence: _gpsSelectedStreamSequence,
      latitude: latitude,
      longitude: longitude,
    );
    _mapController.move(_currentLocation!, _mapController.camera.zoom);
  }

  void _undoLastPoint() {
    if (_points.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() {
      _points.removeLast();
      _error = null;
    });
  }

  bool get _isValid => _points.length >= 3;

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (widget.showHeader) _buildHeader(),
        Expanded(child: _buildMapSection()),
      ],
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
      child: Row(
        children: [
          const Icon(Icons.map, color: AppTheme.primary),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Mark Farm Boundary',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
            style: IconButton.styleFrom(backgroundColor: Colors.grey.shade100),
          ),
        ],
      ),
    );
  }

  Widget _buildMapSection() {
    if (_isLoadingLocation) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              _isWarmingUp
                  ? 'Warming up GPS for better accuracy...'
                  : 'Getting your location...',
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    if (_error != null && _currentLocation == null) {
      return _buildPermissionError();
    }

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      child: Stack(
        children: [_buildMap(), _buildFloatingHint(), _buildToolbar()],
      ),
    );
  }

  // ── map ───────────────────────────────────────────────────────────────────

  Widget _buildMap() {
    final tileCache = MapTileCacheService.instance;

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _currentLocation ?? _defaultCenter,
        initialZoom: _defaultZoom,
        minZoom: 5,
        maxZoom: 20,
        onPositionChanged: (camera, hasGesture) =>
            setState(() => _followUser = false),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.copramis.profiling_tool',
          tileProvider: tileCache.isInitialized
              ? tileCache.getTileProvider()
              : NetworkTileProvider(),
        ),
        // Boundary lines
        if (_points.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: _points.map((p) => p.toLatLng()).toList(),
                color: AppTheme.primary,
                strokeWidth: 3,
              ),
            ],
          ),
        // Boundary polygon
        if (_points.length >= 3)
          PolygonLayer(
            polygons: [
              Polygon(
                points: _points.map((p) => p.toLatLng()).toList(),
                color: AppTheme.primary.withValues(alpha: 0.15),
                borderColor: AppTheme.primary,
                borderStrokeWidth: 2,
              ),
            ],
          ),
        // Markers
        MarkerLayer(
          markers: [
            if (_currentLocation != null)
              Marker(
                point: _currentLocation!,
                width: 20,
                height: 20,
                child: _LocationDot(accuracy: _currentAccuracy),
              ),
            ..._points.map(
              (p) => Marker(
                point: p.toLatLng(),
                width: 140,
                height: 72,
                child: _NumberedMarker(
                  number: p.index,
                  latitude: p.latitude,
                  longitude: p.longitude,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── floating hint ─────────────────────────────────────────────────────────

  Widget _buildFloatingHint() {
    final String message;
    final String? sub;
    final IconData icon;
    final Color color;

    if (_error != null) {
      message = _error!;
      sub = null;
      icon = Icons.error_outline;
      color = Colors.red;
    } else if (_isCapturing) {
      message = _waitingForGps;
      sub = null;
      icon = Icons.gps_fixed;
      color = Colors.blue;
    } else if (_isValid) {
      message = 'Boundary captured!';
      sub = '${_points.length} points — tap Done to save';
      icon = Icons.check_circle;
      color = Colors.green;
    } else if (_points.isEmpty) {
      message = 'Walk to the first corner point';
      sub = 'Then tap "Add Point" to mark it';
      icon = Icons.directions_walk;
      color = Colors.orange;
    } else {
      message = 'Walk to point ${_points.length + 1}';
      sub =
          'Need ${3 - _points.length > 0 ? 3 - _points.length : 0} more point(s) for a valid boundary';
      icon = Icons.add_location;
      color = Colors.blue;
    }

    return Positioned(
      top: 12,
      left: 16,
      right: 16,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Container(
          key: ValueKey(message),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    if (sub != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── toolbar ───────────────────────────────────────────────────────────────

  Widget _buildToolbar() {
    return Positioned(
      bottom: 20,
      left: 16,
      right: 16,
      child: Column(
        children: [
          // Re-centre button
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FloatingActionButton.small(
                heroTag: 'recenter',
                onPressed: () {
                  if (_currentLocation != null) {
                    _mapController.move(_currentLocation!, _defaultZoom);
                    setState(() => _followUser = true);
                  }
                },
                backgroundColor: Colors.white,
                child: const Icon(Icons.my_location, color: AppTheme.primary),
              ),
            ),
          ),
          // Add Point button
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: (_isCapturing || _isLoadingLocation)
                  ? null
                  : _capturePoint,
              icon: _isCapturing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_location_alt, size: 24),
              label: Text(
                _isCapturing ? 'Capturing...' : 'Add Point',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppTheme.primary.withValues(
                  alpha: 0.6,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Counter / Undo / Done row
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                // Point counter
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _isValid
                        ? Colors.green.withValues(alpha: 0.1)
                        : AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isValid
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 16,
                        color: _isValid ? Colors.green : AppTheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${_points.length} point${_points.length != 1 ? 's' : ''}',
                        style: TextStyle(
                          color: _isValid ? Colors.green : AppTheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                // Undo
                TextButton.icon(
                  onPressed: _points.isEmpty || _isCapturing
                      ? null
                      : _undoLastPoint,
                  icon: const Icon(Icons.undo, size: 20),
                  label: const Text('Undo'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey.shade700,
                    disabledForegroundColor: Colors.grey.shade400,
                  ),
                ),
                const SizedBox(width: 12),
                // Done
                FilledButton(
                  onPressed: _isValid && !_isCapturing ? _saveBoundary : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green,
                    disabledBackgroundColor: Colors.grey.shade300,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _saveBoundary() {
    widget.onSaved?.call(_points);
    if (widget.closeOnSave) Navigator.of(context).pop(_points);
  }

  // ── permission error ──────────────────────────────────────────────────────

  Widget _buildPermissionError() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.location_off,
              size: 48,
              color: Colors.red.shade400,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Location Access Required',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: () => Geolocator.openAppSettings(),
                icon: const Icon(Icons.settings, size: 18),
                label: const Text('Open Settings'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Numbered marker with coordinate label
// ---------------------------------------------------------------------------

class _NumberedMarker extends StatefulWidget {
  final int number;
  final double latitude;
  final double longitude;

  const _NumberedMarker({
    required this.number,
    required this.latitude,
    required this.longitude,
  });

  @override
  State<_NumberedMarker> createState() => _NumberedMarkerState();
}

class _NumberedMarkerState extends State<_NumberedMarker>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Coordinate label
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 4,
                ),
              ],
            ),
            child: Text(
              '${widget.latitude.toStringAsFixed(6)}, ${widget.longitude.toStringAsFixed(6)}',
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
          // Numbered circle
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppTheme.primary,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                '${widget.number}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Current location dot
// ---------------------------------------------------------------------------

class _LocationDot extends StatelessWidget {
  final double accuracy;

  const _LocationDot({required this.accuracy});

  @override
  Widget build(BuildContext context) {
    final color = accuracy < 10
        ? Colors.green
        : accuracy < 20
        ? Colors.blue
        : Colors.orange;

    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            blurRadius: 4,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}
