import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/consumption.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

// ======================= Meter directory =======================
class MetersScreen extends StatelessWidget {
  const MetersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final byBuilding = <String, List<Meter>>{};
    for (final m in s.meters) {
      byBuilding.putIfAbsent(m.building, () => []).add(m);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Meter directory')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddReadingScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Add reading'),
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 88), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text('${s.meters.length} meters · ${s.readings.length} readings · '
              'data ${s.dataRange.label}'),
        ),
        for (final b in byBuilding.keys) ...[
          SectionTitle('Building $b'),
          for (final m in byBuilding[b]!) _MeterTile(meter: m),
        ],
        Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddMeterScreen())),
            icon: const Icon(Icons.add_circle_outline),
            label: const Text('Add new meter'),
          ),
        ),
      ]),
    );
  }
}

class _MeterTile extends StatelessWidget {
  final Meter meter;
  const _MeterTile({required this.meter});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final a = s.analyses[meter.meterId];
    final last = (a == null || a.sorted.isEmpty) ? null : a.sorted.last;
    final flags = a?.flags.length ?? 0;
    return ListTile(
      leading: CircleAvatar(child: Text('F${meter.floor}', style: const TextStyle(fontSize: 13))),
      title: Text('${meter.meterId}  ·  Room ${meter.room}'),
      subtitle: Text(last == null
          ? 'No readings yet'
          : 'Latest: ${last.kwh.toStringAsFixed(1)} kWh at ${fmtTs(last.ts)}'),
      trailing: flags > 0
          ? Chip(
              label: Text('$flags flagged'),
              backgroundColor: Colors.orange.shade100,
              visualDensity: VisualDensity.compact,
            )
          : const Icon(Icons.chevron_right),
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => MeterReadingsScreen(meterId: meter.meterId))),
    );
  }
}

// ======================= Readings of one meter =======================
class MeterReadingsScreen extends StatelessWidget {
  final String meterId;
  const MeterReadingsScreen({super.key, required this.meterId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final m = s.meterById(meterId);
    final a = s.analyses[meterId];
    if (m == null || a == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Meter not found')));
    }
    // Map reading -> increase over the previous valid reading.
    final delta = <Reading, double>{for (final i in a.intervals) i.to: i.kwh};
    final list = a.sorted.reversed.toList();
    return Scaffold(
      appBar: AppBar(title: Text(meterId)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => AddReadingScreen(initialMeterId: meterId))),
        icon: const Icon(Icons.add),
        label: const Text('Add reading'),
      ),
      body: Column(children: [
        ListTile(
          title: Text('Building ${m.building} · Floor ${m.floor} · Room ${m.room}'),
          subtitle: Text('${a.sorted.length} readings, ${a.flags.length} flagged. '
              'Long-press a reading to delete it.'),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final r = list[i];
              final flag = a.flagFor(r);
              final note = r.id == null ? null : s.readingNote(r.id!);
              return ListTile(
                dense: true,
                tileColor: flag != null ? Colors.orange.withValues(alpha: 0.10) : null,
                leading: Icon(flag != null ? Icons.report : Icons.speed,
                    color: flag != null ? Colors.orange.shade800 : null),
                title: Text('${fmtTs(r.ts)}   ${r.kwh.toStringAsFixed(1)} kWh'),
                subtitle: flag != null
                    ? Text('${flag.type.label} (previous ${flag.reference.kwh.toStringAsFixed(1)} kWh '
                        'at ${fmtTs(flag.reference.ts)}) · not counted in use'
                        '${note != null ? '\nNote: $note' : ''}')
                    : (delta[r] != null ? Text('+${delta[r]!.toStringAsFixed(1)} kWh since the previous reading') : null),
                onTap: flag == null || r.id == null
                    ? null
                    : () async {
                        final res = await showNoteDialog(context,
                            title: 'Note for abnormal reading', initial: note);
                        if (res != null) await s.setReadingNote(r.id!, res.isEmpty ? null : res);
                      },
                onLongPress: r.id == null ? null : () => _confirmDelete(context, s, r),
              );
            },
          ),
        ),
      ]),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AppState s, Reading r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete reading?'),
        content: Text('${r.meterId} at ${fmtTs(r.ts)}: ${r.kwh.toStringAsFixed(1)} kWh'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await s.deleteReading(r.id!);
  }
}

// ======================= Add reading =======================
class AddReadingScreen extends StatefulWidget {
  final String? initialMeterId;
  const AddReadingScreen({super.key, this.initialMeterId});

  @override
  State<AddReadingScreen> createState() => _AddReadingScreenState();
}

class _AddReadingScreenState extends State<AddReadingScreen> {
  final _form = GlobalKey<FormState>();
  final _kwh = TextEditingController();
  String? _meterId;
  DateTime? _date;
  TimeOfDay? _time;

  @override
  void initState() {
    super.initState();
    _meterId = widget.initialMeterId;
  }

  DateTime? get _ts =>
      (_date == null || _time == null) ? null : DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);

  Future<void> _save(AppState s) async {
    if (!_form.currentState!.validate()) return;
    final reading = Reading(meterId: _meterId!, ts: _ts!, kwh: parseNumber(_kwh.text)!);
    // Analyse before saving so the user knows the reading will be flagged.
    final preview = analyzeMeter(_meterId!, [...s.readings, reading]);
    final flag = preview.flagFor(reading);
    if (flag != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.report, color: Colors.orange.shade800),
          title: Text(flag.type.label),
          content: Text(flag.type == FlagType.decrease
              ? 'The reading ${reading.kwh.toStringAsFixed(1)} kWh is lower than the previous valid reading '
                  '(${flag.reference.kwh.toStringAsFixed(1)} kWh at ${fmtTs(flag.reference.ts)}). '
                  'A cumulative reading cannot go down.\n\nIf you save it anyway, it will be flagged for review '
                  'and left out of the consumption totals.'
              : 'This meter already has a reading at ${fmtTs(reading.ts)}.\n\nIf you save it anyway, the new record will '
                  'be flagged as a duplicate timestamp and left out of the consumption totals.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Go back and fix')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save for review')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await s.addReading(reading);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(flag == null ? 'Reading saved' : 'Saved; the reading was added to the review list'),
    ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Add meter reading')),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          DropdownButtonFormField<String>(
            initialValue: _meterId,
            decoration: const InputDecoration(labelText: 'Meter', border: OutlineInputBorder()),
            items: [
              for (final m in s.meters)
                DropdownMenuItem(value: m.meterId, child: Text('${m.meterId} (Floor ${m.floor})')),
            ],
            onChanged: (v) => setState(() => _meterId = v),
            validator: (v) => v == null ? 'Choose a meter' : null,
          ),
          const SizedBox(height: 16),
          FormField<DateTime>(
            validator: (_) {
              if (_date == null || _time == null) return 'Choose the date and time of the reading';
              if (_ts!.isAfter(DateTime.now())) return 'The reading time cannot be in the future';
              return null;
            },
            builder: (field) => InputDecorator(
              decoration: InputDecoration(
                labelText: 'Reading time',
                border: const OutlineInputBorder(),
                errorText: field.errorText,
              ),
              child: Row(children: [
                Expanded(
                  child: TextButton.icon(
                    icon: const Icon(Icons.calendar_month),
                    label: Text(_date == null ? 'Pick date' : fmtDay(_date!)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date ?? s.dataRange.end.add(const Duration(days: 1)),
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (d != null) setState(() => _date = d);
                      field.didChange(d);
                    },
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    icon: const Icon(Icons.schedule),
                    label: Text(_time == null ? 'Pick time' : _time!.format(context)),
                    onPressed: () async {
                      final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 8, minute: 0));
                      if (t != null) setState(() => _time = t);
                      field.didChange(_date);
                    },
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _kwh,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Cumulative reading',
              suffixText: 'kWh',
              border: OutlineInputBorder(),
              helperText: 'The value on the meter dial, not the energy used',
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Enter a reading';
              final x = parseNumber(v);
              if (x == null) return 'The reading must be a number (e.g. 1520.5)';
              if (x < 0) return 'The reading cannot be negative';
              if (x > 10000000) return 'The reading is too large, please check it';
              return null;
            },
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => _save(s),
            icon: const Icon(Icons.save),
            label: const Text('Save reading'),
          ),
        ]),
      ),
    );
  }
}

// ======================= Add meter =======================
class AddMeterScreen extends StatefulWidget {
  const AddMeterScreen({super.key});
  @override
  State<AddMeterScreen> createState() => _AddMeterScreenState();
}

class _AddMeterScreenState extends State<AddMeterScreen> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _building = TextEditingController();
  final _floor = TextEditingController();
  final _room = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    String? required(String? v, String what) => (v == null || v.trim().isEmpty) ? 'Enter the $what' : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Add meter')),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(
            controller: _id,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
                labelText: 'Meter ID', hintText: 'e.g. M-A1-303', border: OutlineInputBorder()),
            validator: (v) {
              final e = required(v, 'meter ID');
              if (e != null) return e;
              if (!RegExp(r'^[A-Za-z0-9\-_]{3,20}$').hasMatch(v!.trim())) {
                return 'Use letters, digits, "-" or "_", 3 to 20 characters';
              }
              if (s.meterById(v.trim().toUpperCase()) != null) return 'This meter ID already exists';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _building,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Building', hintText: 'e.g. A1', border: OutlineInputBorder()),
            validator: (v) => required(v, 'building'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _floor,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Floor', border: OutlineInputBorder()),
            validator: (v) {
              final e = required(v, 'floor');
              if (e != null) return e;
              final f = int.tryParse(v!.trim());
              if (f == null || f < 1 || f > 50) return 'Floor must be a whole number from 1 to 50';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _room,
            decoration: const InputDecoration(labelText: 'Room', hintText: 'e.g. 303', border: OutlineInputBorder()),
            validator: (v) => required(v, 'room'),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            icon: const Icon(Icons.save),
            label: const Text('Save meter'),
            onPressed: () async {
              if (!_form.currentState!.validate()) return;
              await s.addMeter(Meter(
                meterId: _id.text.trim().toUpperCase(),
                building: _building.text.trim().toUpperCase(),
                floor: int.parse(_floor.text.trim()),
                room: _room.text.trim(),
              ));
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ]),
      ),
    );
  }
}
