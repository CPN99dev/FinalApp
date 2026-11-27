import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/consumption.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'detail_screens.dart';
import 'meters_screen.dart';

/// Collects everything the facilities staff should check: abnormal readings and days over threshold.
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final flags = s.allFlags;
    final above = <(String, DateTime, double)>[];
    for (final r in s.rooms) {
      final daily = s.dailyForRoom(r.key);
      for (final d in s.aboveDays(r.key)) {
        above.add((r.key, d, daily[d] ?? 0));
      }
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Review'),
          bottom: TabBar(tabs: [
            Tab(text: 'Abnormal readings (${flags.length})'),
            Tab(text: 'Over threshold (${above.length})'),
          ]),
        ),
        body: TabBarView(children: [
          flags.isEmpty
              ? const Center(child: Text('No abnormal readings'))
              : ListView(children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('The readings below are not used to compute consumption. '
                        'Tap to add a note, long-press to open the meter\'s readings.'),
                  ),
                  for (final f in flags) _FlagTile(flag: f),
                ]),
          above.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text('No day is over its threshold yet.\n'
                        'Set a daily threshold on the room detail screen.', textAlign: TextAlign.center),
                  ),
                )
              : ListView(children: [
                  for (final (key, day, kwh) in above)
                    Builder(builder: (context) {
                      final t = s.thresholds[key]!;
                      final note = s.dayNote(key, day);
                      return ListTile(
                        leading: Icon(Icons.error, color: Colors.red.shade600),
                        title: Text('Room ${RoomRef.parse(key).label} · ${fmtDay(day)}'),
                        subtitle: Text('${fmtKwh(kwh)} (threshold ${fmtKwh(t)})'
                            '${note == null ? ' · no note yet' : '\nNote: $note'}'),
                        trailing: Icon(note == null ? Icons.edit_note : Icons.check_circle,
                            color: note == null ? null : Colors.green),
                        onTap: () => openDay(context, key, day),
                      );
                    }),
                ]),
        ]),
      ),
    );
  }
}

class _FlagTile extends StatelessWidget {
  final FlaggedReading flag;
  const _FlagTile({required this.flag});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final r = flag.reading;
    final m = s.meterById(r.meterId);
    final note = r.id == null ? null : s.readingNote(r.id!);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: Icon(flag.type == FlagType.decrease ? Icons.trending_down : Icons.copy_all,
            color: Colors.orange.shade800),
        title: Text('${flag.type.label} · ${r.meterId}${m == null ? '' : ' (room ${m.roomLabel})'}'),
        subtitle: Text('${fmtTs(r.ts)}: ${r.kwh.toStringAsFixed(1)} kWh\n'
            'Previous valid reading: ${flag.reference.kwh.toStringAsFixed(1)} kWh at ${fmtTs(flag.reference.ts)}'
            '${note == null ? '' : '\nNote: $note'}'),
        isThreeLine: true,
        trailing: Icon(note == null ? Icons.edit_note : Icons.check_circle,
            color: note == null ? null : Colors.green),
        onTap: r.id == null
            ? null
            : () async {
                final res = await showNoteDialog(context, title: 'Review note', initial: note);
                if (res != null) await s.setReadingNote(r.id!, res.isEmpty ? null : res);
              },
        onLongPress: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => MeterReadingsScreen(meterId: r.meterId))),
      ),
    );
  }
}
