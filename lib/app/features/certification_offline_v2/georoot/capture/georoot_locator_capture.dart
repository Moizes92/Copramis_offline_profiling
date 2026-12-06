library;

import 'dart:convert';

import 'package:copramis_tool/app/features/certification_offline_v2/georoot/domain/georoot_boundary_models.dart';
import 'package:copramis_tool/app/features/grower_registration/views/widgets/farm_boundary_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Embedded, offline GeoRoots Locator capture surface for one producer farm.
///
/// GeoRoots is shipped as a Flutter asset; it never opens an external browser.
/// Only a single Polygon is accepted and handed back to the existing draft
/// model, which remains the source of truth for local persistence and upload.
class GeoRootLocatorCapture extends StatefulWidget {
  const GeoRootLocatorCapture({
    super.key,
    required this.existingPoints,
    required this.onSaved,
    required this.onReview,
  });

  final List<BoundaryPoint> existingPoints;
  final ValueChanged<GeoRootBoundaryCaptureResult> onSaved;
  final Future<GeoRootBoundaryCaptureResult?> Function(List<BoundaryPoint>)
  onReview;

  @override
  State<GeoRootLocatorCapture> createState() => _GeoRootLocatorCaptureState();
}

class _GeoRootLocatorCaptureState extends State<GeoRootLocatorCapture> {
  late final WebViewController _controller;
  String? _error;
  bool _pageReady = false;
  GeoRootBoundaryCaptureResult? _captured;

  @override
  void initState() {
    super.initState();
    if (widget.existingPoints.isNotEmpty) {
      _captured = GeoRootBoundaryCaptureResult(
        points: widget.existingPoints,
        validation: const GeoRootBoundaryValidation.unchecked(),
      );
    }
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'CopraFarmBoundaryChannel',
        onMessageReceived: _receiveBoundary,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) async {
            _pageReady = true;
            await _loadExistingBoundary();
          },
        ),
      )
      ..loadFlutterAsset('assets/georoot/locator/index.html');
  }

  Future<void> _loadExistingBoundary() async {
    if (!_pageReady) return;
    await _controller.runJavaScript('window.CopraFarmBoundary.reset();');
    if (widget.existingPoints.isEmpty) return;
    final coordinates = widget.existingPoints
        .map((point) => <double>[point.longitude, point.latitude])
        .toList();
    await _controller.runJavaScript(
      'window.CopraFarmBoundary.loadExisting(${jsonEncode(coordinates)});',
    );
  }

  void _receiveBoundary(JavaScriptMessage message) {
    try {
      final decoded = jsonDecode(message.message) as Map<String, dynamic>;
      final result = GeoRootBoundaryCaptureResult(
        points: _pointsFromRing(decoded['coordinates']),
        validation: GeoRootBoundaryValidation.fromJson(decoded['validation']),
      );
      setState(() {
        _captured = result;
        _error = null;
      });
    } catch (_) {
      setState(
        () =>
            _error = 'GeoRoots returned an invalid boundary. Please redraw it.',
      );
    }
  }

  List<BoundaryPoint> _pointsFromRing(Object? value) {
    if (value is! List || value.length < 4) {
      throw const FormatException('A farm boundary needs at least 3 corners.');
    }
    final points = value
        .cast<List>()
        .sublist(0, value.length - 1)
        .map((point) {
          if (point.length < 2 || point[0] is! num || point[1] is! num) {
            throw const FormatException(
              'The captured boundary has invalid coordinates.',
            );
          }
          return BoundaryPoint(
            longitude: (point[0] as num).toDouble(),
            latitude: (point[1] as num).toDouble(),
          );
        })
        .toList(growable: false);
    if (points.length < 3) {
      throw const FormatException('A farm boundary needs at least 3 corners.');
    }
    return points;
  }

  Future<void> _reviewBoundary() async {
    final captured = _captured;
    if (captured == null) return;
    final reviewed = await widget.onReview(captured.points);
    if (!mounted || reviewed == null) return;
    setState(() {
      _captured = reviewed;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(
          'Trace the farm with GPS or draw its corners. Tap “Use this boundary” when it is ready.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
      ),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: WebViewWidget(controller: _controller),
        ),
      ),
      if (_captured != null) ...[
        const SizedBox(height: 8),
        _BoundaryStatus(
          validation: _captured!.validation,
          onReview: _reviewBoundary,
          onSave: _captured!.validation.isValid
              ? () => widget.onSaved(_captured!)
              : null,
        ),
      ],
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),
        ),
    ],
  );
}

class _BoundaryStatus extends StatelessWidget {
  const _BoundaryStatus({
    required this.validation,
    required this.onReview,
    required this.onSave,
  });

  final GeoRootBoundaryValidation validation;
  final VoidCallback onReview;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final valid = validation.isValid;
    final reviewed = validation.checkedByEditor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: valid ? const Color(0xffedf8f0) : const Color(0xfffff4e5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            valid
                ? reviewed
                      ? 'Boundary checked in GeoRoots Editor.'
                      : 'Basic geometry check passed.'
                : 'Boundary needs review before it can be saved.',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          if (validation.issues.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              validation.issues.join(', '),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onReview,
                  child: Text(valid ? 'Review & check' : 'Review & fix'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: onSave,
                  child: const Text('Save boundary'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
