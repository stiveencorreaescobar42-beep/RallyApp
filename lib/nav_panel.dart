
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_compass_plus/flutter_compass_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'compass_test.dart';

// Norte magnético -> real en el Valle del Cauca (aproximado: verificar)
double declination = -7.0; // se ajusta en la pantalla de prueba

class NavPanel extends StatefulWidget {
  const NavPanel({super.key, required this.point, required this.onReached});
  final Map? point; // viñeta seleccionada = objetivo
  final VoidCallback onReached;
  @override
  State<NavPanel> createState() => _NavPanelState();
}

class _NavPanelState extends State<NavPanel> {
  StreamSubscription<Position>? gps;
  StreamSubscription? compass;
  Position? pos;
  double? magnetic;
  String status = 'Buscando GPS';

  @override
  void initState() {
    super.initState();
    startGps();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => declination = p.getDouble('declination') ?? declination);
    });
    compass = FlutterCompass.events?.listen((e) {
      if (mounted) setState(() => magnetic = e.heading);
    });
  }

  Future<void> startGps() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted) setState(() => status = 'Activa la ubicación y reabre la app');
      return;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (!mounted) return;
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      setState(() => status = 'Sin permiso de ubicación');
      return;
    }
    gps = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation),
    ).listen((value) {
      if (!mounted) return;
      setState(() => pos = value);
      final t = widget.point;
      if (t?['lat'] == null || value.accuracy > 30) return;
      if (distanceTo(t!) <= ((t['radius'] ?? 50) as num)) widget.onReached();
    }, onError: (e) {
      if (mounted) setState(() => status = 'Error GPS: $e');
    });
  }

  double distanceTo(Map t) => Geolocator.distanceBetween(
      pos!.latitude, pos!.longitude,
      (t['lat'] as num).toDouble(), (t['lng'] as num).toDouble());

  @override
  void dispose() {
    gps?.cancel();
    compass?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // En movimiento manda el GPS; detenido, la brújula
    final moving = pos != null && pos!.speed > 2.8;
    final double? heading = moving
        ? pos!.heading
        : (magnetic == null ? null : (magnetic! + declination + 360) % 360);

    double? distance, bearing, error;
    final t = widget.point;
    if (pos != null && t?['lat'] != null) {
      distance = distanceTo(t!);
      bearing = (Geolocator.bearingBetween(
          pos!.latitude, pos!.longitude,
          (t['lat'] as num).toDouble(), (t['lng'] as num).toDouble()) +
          360) % 360;
      if (heading != null) error = (bearing - heading + 540) % 360 - 180;
    }
    final ok = error != null && error.abs() <= 25;
    final color = error == null ? Colors.grey : (ok ? Colors.green : Colors.orange);
    const big = TextStyle(fontSize: 26, fontWeight: FontWeight.bold);

    return Container(
      padding: const EdgeInsets.all(8),
      color: Colors.grey.shade900,
      child: Row(children: [
        Transform.rotate(
          angle: (error ?? 0) * math.pi / 180,
          child: Icon(Icons.navigation, size: 72, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: pos == null
              ? Text(status, style: big)
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Rumbo ${heading?.round() ?? '--'}°  →  ${bearing?.round() ?? '--'}°',
                style: big),
            Text(distance == null
                ? 'Viñeta sin coordenadas'
                : distance < 1000
                ? 'A ${distance.round()} m'
                : 'A ${(distance / 1000).toStringAsFixed(2)} km', style: big),
            Text('${pos!.latitude.toStringAsFixed(5)}, ${pos!.longitude.toStringAsFixed(5)}'
                '  ±${pos!.accuracy.round()} m  ${moving ? 'rumbo GPS' : 'brújula'}'),
            if (DateTime.now().difference(pos!.timestamp).inSeconds > 10)
              const Text('SIN SEÑAL GPS', style: TextStyle(color: Colors.redAccent)),
          ]),
        ),
        IconButton(
          icon: const Icon(Icons.explore),
          tooltip: 'Prueba de brújula',
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const CompassTest())),
        ),
      ]),
    );
  }
}