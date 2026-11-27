import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/consumption.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class CompareScreen extends StatelessWidget {
  const CompareScreen({super.key});

  List<DropdownMenuItem<String>> _scopes(AppState s) {
    final floors = <String>{for (final m in s.meters) m.floorKey}.toList();
    return [
      const DropdownMenuItem(value: 'ALL', child: Text('Whole campus')),
      for (final b in s.buildings) DropdownMenuItem(value: 'B:$b', child: Text('Building $b')),
      for (final f in floors) DropdownMenuItem(value: 'F:$f', child: Text(Scope('F:$f').label)),
      for (final r in s.rooms) DropdownMenuItem(value: 'R:${r.key}', child: Text('Room ${r.label}')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final n = s.compareDays;
    final base = DayRange(s.baseStart, s.baseStart.add(Duration(days: n - 1)));
    final cur = DayRange(s.currentStart, s.currentStart.add(Duration(days: n - 1)));
    final intervals = s.intervalsForScope(s.compareScope).toList();
    final cmp = comparePeriods(intervals, base, cur);
    final daily = dailyTotals(intervals);
    final data = s.dataRange;
    final outside = !data.contains(base.end) || !data.contains(cur.end);
    final overlap = !(base.end.isBefore(cur.start) || cur.end.isBefore(base.start));

    final change = cmp.absoluteChange;
    final up = change > 0;
    final color = change == 0 ? null : (up ? Colors.red.shade700 : Colors.green.shade700);
    final scopeItems = _scopes(s);
    final scopeValue = scopeItems.any((e) => e.value == s.compareScope) ? s.compareScope : 'ALL';

    return Scaffold(
      appBar: AppBar(title: const Text('Compare two periods')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        DropdownButtonFormField<String>(
          initialValue: scopeValue,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Scope', border: OutlineInputBorder()),
          items: scopeItems,
          onChanged: (v) => s.setCompare(scope: v),
        ),
        const SizedBox(height: 12),
        Row(children: [
          const Text('Days per period:'),
          const SizedBox(width: 12),
          Expanded(
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('1')),
                ButtonSegment(value: 3, label: Text('3')),
                ButtonSegment(value: 7, label: Text('7')),
              ],
              selected: {n},
              onSelectionChanged: (v) => s.setCompare(days: v.first),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        _PeriodPicker(
          title: 'Baseline (A)',
          range: base,
          onPick: (d) => s.setCompare(base: d),
        ),
        _PeriodPicker(
          title: 'Comparison (B)',
          range: cur,
          onPick: (d) => s.setCompare(current: d),
        ),
        if (outside)
          const _Warn('Part of a period is outside the available data; that part counts as 0 kWh.'),
        if (overlap) const _Warn('The two periods overlap.'),
        const SizedBox(height: 8),
        Card(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(Scope(s.compareScope).label, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              _kv('Baseline A', fmtKwh(cmp.baseline)),
              _kv('Comparison B', fmtKwh(cmp.current)),
              const Divider(),
              _kv('Absolute change (B - A)', '${up ? '+' : ''}${change.toStringAsFixed(1)} kWh', color: color),
              if (cmp.percentChange != null)
                _kv('Percentage change', '${up ? '+' : ''}${cmp.percentChange!.toStringAsFixed(1)} %', color: color)
              else
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(children: [
                    Icon(Icons.info_outline, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text('Baseline is 0 kWh: the percentage change cannot be computed '
                          '(division by zero). Use the absolute change only.'),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
        const SectionTitle('Day by day: A (grey) and B (colour)'),
        SizedBox(
          height: 220,
          child: Padding(
            padding: const EdgeInsets.only(right: 8, top: 8),
            child: BarChart(BarChartData(
              gridData: const FlGridData(drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    getTitlesWidget: (v, meta) => Text(v == meta.max ? '' : v.toStringAsFixed(0),
                        style: const TextStyle(fontSize: 10)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    getTitlesWidget: (v, meta) =>
                        Text('Day ${v.toInt() + 1}', style: const TextStyle(fontSize: 9)),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < n; i++)
                  BarChartGroupData(x: i, barsSpace: 3, barRods: [
                    BarChartRodData(
                        toY: daily[base.eachDay.elementAt(i)] ?? 0, color: Colors.grey.shade500, width: 10),
                    BarChartRodData(
                        toY: daily[cur.eachDay.elementAt(i)] ?? 0,
                        color: Theme.of(context).colorScheme.primary,
                        width: 10),
                  ]),
              ],
            )),
          ),
        ),
      ]),
    );
  }

  static Widget _kv(String k, String v, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k)),
          Text(v, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: color)),
        ]),
      );
}

class _PeriodPicker extends StatelessWidget {
  final String title;
  final DayRange range;
  final ValueChanged<DateTime> onPick;
  const _PeriodPicker({required this.title, required this.range, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    return Card(
      child: ListTile(
        title: Text(title),
        subtitle: Text(range.label),
        trailing: const Icon(Icons.edit_calendar),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            helpText: 'Pick start date ($title)',
            initialDate: range.start,
            firstDate: s.dataRange.start,
            lastDate: s.dataRange.end,
          );
          if (d != null) onPick(d);
        },
      ),
    );
  }
}

class _Warn extends StatelessWidget {
  final String text;
  const _Warn(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(Icons.warning_amber, size: 18, color: Colors.orange.shade800),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: TextStyle(color: Colors.orange.shade900))),
        ]),
      );
}
