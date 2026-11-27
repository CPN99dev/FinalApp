import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/consumption.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'detail_screens.dart';

class _Entry {
  final String key; // roomKey or floorKey
  final String title;
  final String subtitle;
  final String chartLabel;
  final double total;
  final int flags;
  final int aboveDays;
  const _Entry(this.key, this.title, this.subtitle, this.chartLabel, this.total, this.flags, this.aboveDays);
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  List<_Entry> _entries(AppState s) {
    bool inBuilding(Meter m) => s.building == 'ALL' || m.building == s.building;
    final out = <_Entry>[];
    if (s.groupBy == GroupBy.room) {
      for (final r in s.rooms.where((r) => s.building == 'ALL' || r.building == s.building)) {
        bool test(Meter m) => m.roomKey == r.key;
        out.add(_Entry(
          r.key,
          'Room ${r.label}',
          'Building ${r.building} · Floor ${r.floor}',
          '${r.building}\n${r.room}',
          totalIn(s.intervalsWhere(test), s.period),
          s.flagsWhere(test, range: s.period).length,
          s.aboveDays(r.key, range: s.period).length,
        ));
      }
    } else {
      final floors = <String>{for (final m in s.meters.where(inBuilding)) m.floorKey}.toList();
      for (final f in floors) {
        final p = f.split('|');
        bool test(Meter m) => m.floorKey == f;
        final roomCount = {for (final m in s.meters.where(test)) m.roomKey}.length;
        var above = 0;
        for (final r in s.rooms.where((r) => r.floorKey == f)) {
          above += s.aboveDays(r.key, range: s.period).length;
        }
        out.add(_Entry(
          f,
          'Building ${p[0]} · Floor ${p[1]}',
          '$roomCount room${roomCount == 1 ? '' : 's'}',
          '${p[0]}\nF${p[1]}',
          totalIn(s.intervalsWhere(test), s.period),
          s.flagsWhere(test, range: s.period).length,
          above,
        ));
      }
    }
    return out;
  }

  void _open(BuildContext context, AppState s, _Entry e) {
    if (s.groupBy == GroupBy.room) {
      openRoom(context, e.key);
    } else {
      openFloor(context, e.key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final entries = _entries(s);
    final total = entries.fold<double>(0, (a, e) => a + e.total);
    final flagCount = entries.fold<int>(0, (a, e) => a + e.flags);
    final aboveCount = entries.fold<int>(0, (a, e) => a + e.aboveDays);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Campus Energy')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          const PeriodBar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(children: [
              Expanded(
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    const ButtonSegment(value: 'ALL', label: Text('All')),
                    for (final b in s.buildings) ButtonSegment(value: b, label: Text('Bldg $b')),
                  ],
                  selected: {s.building},
                  onSelectionChanged: (v) => s.setBuilding(v.first),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SegmentedButton<GroupBy>(
              segments: const [
                ButtonSegment(value: GroupBy.room, label: Text('By room'), icon: Icon(Icons.meeting_room)),
                ButtonSegment(value: GroupBy.floor, label: Text('By floor'), icon: Icon(Icons.layers)),
              ],
              selected: {s.groupBy},
              onSelectionChanged: (v) => s.setGroupBy(v.first),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              StatTile('Total use', fmtKwh(total)),
              StatTile('Readings to review', '$flagCount',
                  color: flagCount > 0 ? Colors.orange.shade800 : null, onTap: () => s.setTab(2)),
              StatTile('Days over threshold', '$aboveCount', color: aboveCount > 0 ? Colors.red.shade700 : null),
            ]),
          ),
          SectionTitle(s.groupBy == GroupBy.room ? 'Use by room (tap a bar for details)'
              : 'Use by floor (tap a bar for details)'),
          EnergyBarChart(
            items: [
              for (final e in entries)
                BarItem(e.chartLabel, e.total,
                    color: e.aboveDays > 0 ? Colors.red.shade400 : (e.flags > 0 ? Colors.orange.shade400 : null)),
            ],
            onTap: (i) => _open(context, s, entries[i]),
          ),
          const SectionTitle('List'),
          for (final e in entries)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                child: Icon(s.groupBy == GroupBy.room ? Icons.meeting_room : Icons.layers, size: 20),
              ),
              title: Text(e.title),
              subtitle: Text([
                e.subtitle,
                if (e.flags > 0) '${e.flags} abnormal reading${e.flags == 1 ? '' : 's'}',
                if (e.aboveDays > 0) '${e.aboveDays} day${e.aboveDays == 1 ? '' : 's'} over threshold',
              ].join(' · ')),
              trailing: Text(fmtKwh(e.total), style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () => _open(context, s, e),
            ),
        ],
      ),
    );
  }
}
