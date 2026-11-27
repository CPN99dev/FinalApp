import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/consumption.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'meters_screen.dart';

/// Open a room's detail and remember it so it can be restored on the next launch.
Future<void> openRoom(BuildContext context, String roomKey) async {
  final s = context.read<AppState>();
  s.setOpenRoom(roomKey);
  await Navigator.push(context, MaterialPageRoute(builder: (_) => RoomDetailScreen(roomKey: roomKey)));
  s.setOpenRoom(null);
}

Future<void> openFloor(BuildContext context, String floorKey) async {
  final s = context.read<AppState>();
  s.setOpenFloor(floorKey);
  await Navigator.push(context, MaterialPageRoute(builder: (_) => FloorDetailScreen(floorKey: floorKey)));
  s.setOpenFloor(null);
}

// ======================= Floor detail =======================
class FloorDetailScreen extends StatelessWidget {
  final String floorKey;
  const FloorDetailScreen({super.key, required this.floorKey});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = floorKey.split('|');
    final rooms = s.rooms.where((r) => r.floorKey == floorKey).toList();
    final daily = dailyTotals(s.intervalsWhere((m) => m.floorKey == floorKey));
    final days = s.period.eachDay.toList();
    final total = days.fold<double>(0, (a, d) => a + (daily[d] ?? 0));
    return Scaffold(
      appBar: AppBar(title: Text('Building ${p[0]} · Floor ${p[1]}')),
      body: ListView(children: [
        const PeriodBar(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            StatTile('Floor total', fmtKwh(total)),
            StatTile('Average/day', fmtKwh(days.isEmpty ? 0 : total / days.length)),
          ]),
        ),
        const SectionTitle('Daily use for the whole floor'),
        EnergyBarChart(items: [for (final d in days) BarItem(fmtDayShort(d), daily[d] ?? 0)]),
        const SectionTitle('Rooms (tap to see readings)'),
        for (final r in rooms)
          ListTile(
            leading: const Icon(Icons.meeting_room),
            title: Text('Room ${r.label}'),
            subtitle: Text(s.thresholds[r.key] == null
                ? 'No threshold set'
                : 'Threshold ${fmtKwh(s.thresholds[r.key]!)}/day'),
            trailing: Text(fmtKwh(totalIn(s.intervalsForRoom(r.key), s.period))),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => RoomDetailScreen(roomKey: r.key))),
          ),
      ]),
    );
  }
}

// ======================= Room detail =======================
class RoomDetailScreen extends StatelessWidget {
  final String roomKey;
  const RoomDetailScreen({super.key, required this.roomKey});

  Future<void> _editThreshold(BuildContext context, AppState s) async {
    final current = s.thresholds[roomKey];
    final ctrl = TextEditingController(text: current?.toStringAsFixed(1) ?? '');
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<Object>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Daily threshold'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Threshold (kWh/day)',
              border: OutlineInputBorder(),
              suffixText: 'kWh',
            ),
            validator: (v) {
              final x = parseNumber(v);
              if (v == null || v.trim().isEmpty) return 'Enter a threshold';
              if (x == null) return 'Threshold must be a number';
              if (x <= 0) return 'Threshold must be greater than 0';
              if (x > 100000) return 'Threshold is too large';
              return null;
            },
          ),
        ),
        actions: [
          if (current != null)
            TextButton(onPressed: () => Navigator.pop(ctx, 'clear'), child: const Text('Remove')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, parseNumber(ctrl.text));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == 'clear') await s.setThreshold(roomKey, null);
    if (result is double) await s.setThreshold(roomKey, result);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final room = RoomRef.parse(roomKey);
    final meters = s.metersWhere((m) => m.roomKey == roomKey);
    final daily = s.dailyForRoom(roomKey);
    final days = s.period.eachDay.toList();
    final threshold = s.thresholds[roomKey];
    final total = days.fold<double>(0, (a, d) => a + (daily[d] ?? 0));
    final above = threshold == null ? <DateTime>[] : daysAbove(daily, threshold, s.period);
    final flags = s.flagsWhere((m) => m.roomKey == roomKey, range: s.period);

    return Scaffold(
      appBar: AppBar(title: Text('Room ${room.label}')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        const PeriodBar(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            StatTile('Period total', fmtKwh(total)),
            StatTile('Days over threshold', '${above.length}',
                color: above.isNotEmpty ? Colors.red.shade700 : null),
            StatTile('Abnormal readings', '${flags.length}',
                color: flags.isNotEmpty ? Colors.orange.shade800 : null),
          ]),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: ListTile(
            leading: Icon(Icons.warning_amber, color: threshold == null ? null : Colors.red.shade400),
            title: Text(threshold == null ? 'No daily threshold' : 'Daily threshold: ${fmtKwh(threshold)}'),
            subtitle: const Text('Days whose total exceeds the threshold are shown in red'),
            trailing: FilledButton.tonal(
              onPressed: () => _editThreshold(context, s),
              child: Text(threshold == null ? 'Set' : 'Edit'),
            ),
          ),
        ),
        const SectionTitle('Daily use (tap a bar to see the raw readings)'),
        EnergyBarChart(
          threshold: threshold,
          items: [
            for (final d in days)
              BarItem(fmtDayShort(d), daily[d] ?? 0,
                  color: threshold != null && (daily[d] ?? 0) > threshold ? Colors.red.shade400 : null),
          ],
          onTap: (i) => openDay(context, roomKey, days[i]),
        ),
        const SectionTitle('Each day'),
        for (final d in days)
          _DayTile(roomKey: roomKey, day: d, kwh: daily[d] ?? 0, threshold: threshold),
        SectionTitle('Meters in this room (${meters.length})'),
        for (final m in meters)
          ListTile(
            leading: const Icon(Icons.electric_meter_outlined),
            title: Text(m.meterId),
            subtitle: Text('${s.analyses[m.meterId]?.sorted.length ?? 0} readings'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => MeterReadingsScreen(meterId: m.meterId))),
          ),
      ]),
    );
  }
}

void openDay(BuildContext context, String roomKey, DateTime day) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => DayDetailScreen(roomKey: roomKey, day: day)));

class _DayTile extends StatelessWidget {
  final String roomKey;
  final DateTime day;
  final double kwh;
  final double? threshold;
  const _DayTile({required this.roomKey, required this.day, required this.kwh, this.threshold});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final isAbove = threshold != null && kwh > threshold!;
    final note = s.dayNote(roomKey, day);
    return ListTile(
      dense: true,
      tileColor: isAbove ? Colors.red.withValues(alpha: 0.08) : null,
      leading: Icon(isAbove ? Icons.error : Icons.calendar_today,
          color: isAbove ? Colors.red.shade600 : null, size: 20),
      title: Text('${_weekday(day)} ${fmtDay(day)}'),
      subtitle: note != null
          ? Text('Note: $note', maxLines: 1, overflow: TextOverflow.ellipsis)
          : (isAbove ? Text('Over threshold by ${(kwh - threshold!).toStringAsFixed(1)} kWh') : null),
      trailing: Text(fmtKwh(kwh),
          style: TextStyle(fontWeight: FontWeight.w600, color: isAbove ? Colors.red.shade700 : null)),
      onTap: () => openDay(context, roomKey, day),
    );
  }
}

String _weekday(DateTime d) => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1];

// ======================= One day of a room =======================
class DayDetailScreen extends StatelessWidget {
  final String roomKey;
  final DateTime day;
  const DayDetailScreen({super.key, required this.roomKey, required this.day});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final room = RoomRef.parse(roomKey);
    final threshold = s.thresholds[roomKey];
    final meters = s.metersWhere((m) => m.roomKey == roomKey);
    final dayRange = DayRange(day, day);
    final intervals = s.intervalsForRoom(roomKey).where((i) => i.day == day).toList();
    final total = intervals.fold<double>(0, (a, i) => a + i.kwh);
    final flags = s.flagsWhere((m) => m.roomKey == roomKey, range: dayRange);
    final isAbove = threshold != null && total > threshold;
    final note = s.dayNote(roomKey, day);

    return Scaffold(
      appBar: AppBar(title: Text('${room.label} · ${fmtDay(day)}')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        if (isAbove)
          MaterialBanner(
            backgroundColor: Colors.red.shade50,
            leading: Icon(Icons.error, color: Colors.red.shade700),
            content: Text('This day is over the threshold: ${fmtKwh(total)} > ${fmtKwh(threshold)} '
                '(+${(total - threshold).toStringAsFixed(1)} kWh).'),
            actions: [
              TextButton(
                onPressed: () => _editNote(context, s, note),
                child: Text(note == null ? 'Add note' : 'Edit note'),
              ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            StatTile('Day total', fmtKwh(total), color: isAbove ? Colors.red.shade700 : null),
            StatTile('Threshold', threshold == null ? 'Not set' : fmtKwh(threshold)),
          ]),
        ),
        if (note != null)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            child: ListTile(
              leading: const Icon(Icons.sticky_note_2_outlined),
              title: const Text('Review note'),
              subtitle: Text(note),
              trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _editNote(context, s, note)),
            ),
          ),
        const SectionTitle('Method: later reading - earlier reading'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Table(
            columnWidths: const {0: FlexColumnWidth(1.1), 1: FlexColumnWidth(1.1), 2: FlexColumnWidth(0.9)},
            border: TableBorder.all(color: Theme.of(context).colorScheme.outlineVariant),
            children: [
              _row(['From (kWh)', 'To (kWh)', 'Use'], header: true),
              for (final i in intervals)
                _row([
                  '${_hm(i.from.ts)}\n${i.from.kwh.toStringAsFixed(1)}',
                  '${i.to.ts.day == day.day ? _hm(i.to.ts) : fmtTs(i.to.ts)}\n${i.to.kwh.toStringAsFixed(1)}',
                  i.kwh.toStringAsFixed(1),
                ]),
              _row(['', 'Total', total.toStringAsFixed(1)], header: true),
            ],
          ),
        ),
        if (meters.length > 1)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text('This room has several meters: the table combines the intervals of all of them.'),
          ),
        if (flags.isNotEmpty) ...[
          const SectionTitle('Readings excluded from the calculation'),
          for (final f in flags)
            ListTile(
              leading: Icon(Icons.report, color: Colors.orange.shade800),
              title: Text('${fmtTs(f.reading.ts)} · ${f.reading.kwh.toStringAsFixed(1)} kWh'),
              subtitle: Text('${f.type.label}: previous valid reading was '
                  '${f.reference.kwh.toStringAsFixed(1)} kWh at ${fmtTs(f.reference.ts)}'),
            ),
        ],
        if (!isAbove)
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              onPressed: () => _editNote(context, s, note),
              icon: const Icon(Icons.sticky_note_2_outlined),
              label: Text(note == null ? 'Add a note for this day' : 'Edit note'),
            ),
          ),
      ]),
    );
  }

  Future<void> _editNote(BuildContext context, AppState s, String? note) async {
    final r = await showNoteDialog(context, title: 'Note for ${fmtDay(day)}', initial: note);
    if (r != null) await s.setDayNote(roomKey, day, r.isEmpty ? null : r);
  }

  static String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static TableRow _row(List<String> cells, {bool header = false}) => TableRow(
        decoration: header ? BoxDecoration(color: Colors.teal.withValues(alpha: 0.08)) : null,
        children: [
          for (final c in cells)
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text(c,
                  style: TextStyle(fontSize: 12, fontWeight: header ? FontWeight.w600 : null)),
            ),
        ],
      );
}
