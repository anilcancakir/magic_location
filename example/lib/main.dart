import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:magic_location/magic_location.dart';

const Color _paper = Color(0xFFFFFFFF);
const Color _ink = Color(0xFF111827);
const Color _accent = Color(0xFF4F46E5);
const TextStyle _text = TextStyle(color: _ink, fontSize: 16);

void main() => runApp(const ExampleApp());

/// Two buttons that read where the person stands, approximately and precisely.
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

/// `Whereabouts.read` on a tap, and the settings when only they can change the
/// answer.
class NearMePage extends StatefulWidget {
  const NearMePage({super.key});

  @override
  State<NearMePage> createState() => _NearMePageState();
}

class _NearMePageState extends State<NearMePage> {
  LocationReading? _reading;
  bool _isReading = false;

  /// A precise read on Android needs `ACCESS_FINE_LOCATION` in the app's
  /// manifest, see the example's README.
  Future<void> _read({bool precise = false}) async {
    if (_isReading) return;
    setState(() => _isReading = true);

    final LocationReading reading = await Whereabouts.read(precise: precise);
    if (!mounted) return;

    setState(() {
      _reading = reading;
      _isReading = false;
    });
  }

  String _say(LocationReading reading) => switch (reading) {
    LocationFound(:final latitude, :final longitude, :final accuracyMeters) =>
      '${latitude.toStringAsFixed(3)}, ${longitude.toStringAsFixed(3)} '
          '(within ${accuracyMeters.round()} m)',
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

    return ColoredBox(
      color: _paper,
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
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
