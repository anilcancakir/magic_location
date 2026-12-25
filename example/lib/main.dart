import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:magic_location/magic_location.dart';

const Color _paper = Color(0xFFFFFFFF);
const Color _ink = Color(0xFF111827);
const Color _accent = Color(0xFF4F46E5);
const TextStyle _text = TextStyle(color: _ink, fontSize: 16);

void main() => runApp(const ExampleApp());

/// Shows where the permission stands, and two buttons that read where the person
/// stands, approximately and precisely.
class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'magic_location example',
      color: _accent,
      textStyle: _text,
      pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) {
        return PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        );
      },
      home: const NearMePage(),
    );
  }
}

/// `Whereabouts.status` at start, `Whereabouts.read` on a tap, and the settings
/// when only they can change the answer.
class NearMePage extends StatefulWidget {
  const NearMePage({super.key});

  @override
  State<NearMePage> createState() => _NearMePageState();
}

class _NearMePageState extends State<NearMePage> {
  LocationReading? _reading;
  LocationStatus? _status;
  bool _isReading = false;

  @override
  void initState() {
    super.initState();
    // Asks the person nothing, so it may run before a tap.
    unawaited(_checkStatus());
  }

  Future<void> _checkStatus() async {
    final LocationStatus status = await Whereabouts.status();
    if (!mounted) return;

    setState(() => _status = status);
  }

  /// A precise read needs `ACCESS_FINE_LOCATION` in the app's manifest on
  /// Android and the `exactSpot` purpose key in `Info.plist` on iOS, see the
  /// example's README.
  Future<void> _read({bool precise = false}) async {
    if (_isReading) return;
    setState(() => _isReading = true);

    final LocationReading reading = await Whereabouts.read(
      precise: precise,
      purposeKey: precise ? 'exactSpot' : null,
    );
    if (!mounted) return;

    setState(() {
      _reading = reading;
      _isReading = false;
    });
    await _checkStatus();
  }

  String _say(LocationReading reading) => switch (reading) {
    LocationFound(
      :final latitude,
      :final longitude,
      :final accuracyMeters,
      :final isMocked,
    ) =>
      '${latitude.toStringAsFixed(3)}, ${longitude.toStringAsFixed(3)} '
          '(within ${accuracyMeters.round()} m)'
          '${isMocked == true ? ', mocked' : ''}',
    LocationMissing.refused => 'You said no. Tap again to be asked again.',
    LocationMissing.refusedForGood => 'Turn it on in the settings.',
    LocationMissing.switchedOff =>
      'Location services are off. Turn them on in the phone\'s settings.',
    LocationMissing.unavailable => 'No position this time. Try again.',
    LocationMissing.unsupported => 'There is no location here.',
  };

  @override
  Widget build(BuildContext context) {
    final LocationReading? reading = _reading;
    final LocationStatus? status = _status;

    return ColoredBox(
      color: _paper,
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (status != null) Text('Status: ${status.name}', style: _text),
              if (reading != null) Text(_say(reading), style: _text),
              const SizedBox(height: 16),
              _Button(
                label: _isReading ? 'Reading' : 'Where am I?',
                onTap: _read,
              ),
              const SizedBox(height: 16),
              _Button(
                label: _isReading ? 'Reading' : 'Where am I, precisely?',
                onTap: () => unawaited(_read(precise: true)),
              ),
              if (reading == LocationMissing.refusedForGood) ...<Widget>[
                const SizedBox(height: 16),
                _Button(
                  label: 'Open settings',
                  onTap: () => unawaited(Whereabouts.openSettings()),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: _accent,
        child: Text(label, style: const TextStyle(color: _paper)),
      ),
    );
  }
}
