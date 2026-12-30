
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass_plus/flutter_compass_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'nav_panel.dart';

class CompassTest extends StatefulWidget {
  const CompassTest({super.key});
  @override
  State<CompassTest> createState() => _CompassTestState();
}

class _CompassTestState extends State<CompassTest> {
  StreamSubscription? compass;
  StreamSubscription<Position>? gps;
  Timer? timer;
  Position? pos;
  double? raw, smooth, accuracy;
  bool recording = false;
  final log = <String>[];

  @override
  void initState() {
    super.initState();
    compass = FlutterCompass.events?.listen((e) {
      final h = e.heading;
      if (h == null || !mounted) return;
      setState(() {
        raw = (h + 360) % 360;
        accuracy = e.accuracy;
        // Suavizado que respeta el salto 359° -> 0°
        final s = smooth ?? raw!;
        smooth = (s + 0.15 * ((raw! - s + 540) % 360 - 180) + 360) % 360;
      });
    });
    gps = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.bestForNavigation),
    ).listen((p) {
      if (mounted) setState(() => pos = p);
    }, onError: (_) {});
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!recording || !mounted) return;
      setState(() => log.add([
        DateTime.now().toIso8601String(),
        smooth?.toStringAsFixed(0) ?? '',
        corrected?.toStringAsFixed(0) ?? '',
        pos?.heading.toStringAsFixed(0) ?? '',
        pos == null ? '' : (pos!.speed * 3.6).toStringAsFixed(1),
      ].join(',')));
    });
  }

  double? get corrected => smooth == null ? null : (smooth! + declination + 360) % 360;

  Future<void> adjust(double step) async {
    setState(() => declination += step);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('declination', declination);
  }

  @override
  void dispose() {
    compass?.cancel();
    gps?.cancel();
    timer?.cancel();
    super.dispose();
  }

  Widget value(String label, String text) => ListTile(
    title: Text(label),
    trailing: Text(text, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
  );

  @override
  Widget build(BuildContext context) {
    final moving = pos != null && pos!.speed > 2.8;
    final double? diff = moving && corrected != null
        ? (corrected! - pos!.heading + 540) % 360 - 180
        : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Prueba de brújula')),
      body: ListView(children: [
        Center(
          child: Transform.rotate(
            angle: -(corrected ?? 0) * math.pi / 180, // la flecha señala el norte
            child: const Icon(Icons.navigation, size: 120, color: Colors.redAccent),
          ),
        ),
        value('Brújula sin corregir', '${smooth?.round() ?? '--'}°'),
        value('Brújula corregida', '${corrected?.round() ?? '--'}°'),
        value('Rumbo GPS (en marcha)', moving ? '${pos!.heading.round()}°' : '--'),
        value('Diferencia', diff == null ? '--' : '${diff.round()}°'),
        value('Precisión del sensor', accuracy == null ? '--' : '±${accuracy!.round()}°'),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          FilledButton(onPressed: () => adjust(-1), child: const Text('−1°')),
          Text('Corrección ${declination.round()}°'),
          FilledButton(onPressed: () => adjust(1), child: const Text('+1°')),
        ]),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => setState(() => recording = !recording),
          child: Text(recording ? 'Detener (${log.length})' : 'Grabar (${log.length})'),
        ),
        TextButton(
          onPressed: () => Clipboard.setData(ClipboardData(
              text: ['hora,brujula,corregida,gps,kmh', ...log].join('\n'))),
          child: const Text('Copiar registro'),
        ),
      ]),
    );
  }
}