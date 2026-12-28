import 'dart:convert';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const RoadbookScreen(),
    ));

class RoadbookScreen extends StatefulWidget {
  const RoadbookScreen({super.key});
  @override
  State<RoadbookScreen> createState() => _RoadbookScreenState();
}

class _RoadbookScreenState extends State<RoadbookScreen> {
  static const rowHeight = 150.0;
  final scroll = ScrollController();
  List points = [];
  Map tulips = {};
  String title = 'RallyBook';
  int current = 0;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable(); // pantalla siempre encendida
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> openRoadbook() async {
    try {
      final file = await openFile();
      debugPrint('RALLY archivo: ${file?.name}');
      if (file == null) return;
      final text = utf8.decode(await file.readAsBytes());
      debugPrint('RALLY caracteres: ${text.length}');
      final data = jsonDecode(text);
      if (data['format'] != 'rallybook') {
        throw const FormatException('No es el archivo exportado para la app');
      }
      setState(() {
        points = data['waypoints'];
        tulips = data['tulips'];
        title = '${data['meta']['stage'] ?? 'RallyBook'}';
        current = 0;
      });
      debugPrint('RALLY viñetas: ${points.length}');
      if (scroll.hasClients) scroll.jumpTo(0);
    } catch (e, s) {
      debugPrint('RALLY error: $e\n$s');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  void move(int step) {
    if (points.isEmpty) return;
    setState(() => current = (current + step).clamp(0, points.length - 1));
    scroll.animateTo(current * rowHeight,
        duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  Widget row(int i) {
    final p = points[i];
    final danger = (p['danger'] ?? 0) as int;
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">'
        '${tulips[p['tulip']] ?? ''}</svg>';
    final symbols = (p['symbols'] as List)
        .map((s) => '${s['emoji'] ?? ''} ${s['short']}'.trim())
        .join(' · ');

    return GestureDetector(
      onTap: () => move(i - current),
      child: Container(
        height: rowHeight,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: i == current ? const Color(0xFF3B2A00) : Colors.black,
          border: const Border(bottom: BorderSide(color: Colors.white38)),
        ),
        child: Row(children: [
          SizedBox(
            width: 96,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text((p['totalKm'] as num).toStringAsFixed(2),
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold)),
              Text('+${(p['partialKm'] as num).toStringAsFixed(2)}'),
              Text('CAP ${((p['cap'] ?? 0) as num).round()}°'),
            ]),
          ),
          Transform.rotate(
            angle: ((p['rotation'] ?? 0) as num) * math.pi / 180,
            child: SvgPicture.string(svg.replaceAll('currentColor', '#FFFFFF'),
                width: 100, height: 100),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (danger > 0)
                  Text('!' * danger,
                      style: const TextStyle(
                          fontSize: 30, color: Colors.redAccent, fontWeight: FontWeight.w900)),
                Text(symbols, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text('${p['notes'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget bigButton(IconData icon, int step) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(80)),
            onPressed: () => move(step),
            child: Icon(icon, size: 48),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(title: Text(title), actions: [
          IconButton(onPressed: openRoadbook, icon: const Icon(Icons.folder_open)),
        ]),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: points.isEmpty
                  ? Center(
                      child: FilledButton(
                          onPressed: openRoadbook, child: const Text('Abrir roadbook')))
                  : ListView.builder(
                      controller: scroll,
                      itemExtent: rowHeight,
                      itemCount: points.length,
                      itemBuilder: (_, i) => row(i)),
            ),
            Row(children: [
              bigButton(Icons.keyboard_arrow_up, -1),
              bigButton(Icons.keyboard_arrow_down, 1),
            ]),
          ]),
        ),
      );
}
