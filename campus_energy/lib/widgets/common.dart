import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../state/app_state.dart';

/// Period picker bar shared by the Overview and detail screens.
class PeriodBar extends StatelessWidget {
  const PeriodBar({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final range = s.dataRange;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            const Icon(Icons.date_range, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Period (${s.period.days} days)', style: Theme.of(context).textTheme.labelSmall),
                  Text(s.period.label, style: Theme.of(context).textTheme.titleSmall),
                ],
              ),
            ),
            TextButton(
              onPressed: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: range.start,
                  lastDate: range.end,
                  initialDateRange: DateTimeRange(start: s.period.start, end: s.period.end),
                  helpText: 'Choose a period',
                );
                if (picked != null) s.setPeriod(DayRange(picked.start, picked.end));
              },
              child: const Text('Change'),
            ),
          ],
        ),
      ),
    );
  }
}

class BarItem {
  final String label;
  final double value;
  final Color? color;
  const BarItem(this.label, this.value, {this.color});
}

/// Bar chart; tapping a bar calls [onTap] with the bar index.
class EnergyBarChart extends StatelessWidget {
  final List<BarItem> items;
  final void Function(int index)? onTap;
  final double? threshold;
  final double height;

  const EnergyBarChart({
    super.key,
    required this.items,
    this.onTap,
    this.threshold,
    this.height = 220,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    var maxY = items.fold<double>(0, (m, e) => max(m, e.value));
    if (threshold != null) maxY = max(maxY, threshold!);
    maxY = maxY <= 0 ? 10 : maxY * 1.15;
    final barWidth = (260 / max(items.length, 1)).clamp(6.0, 22.0);
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 12, 0),
        child: BarChart(
          BarChartData(
            maxY: maxY,
            minY: 0,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(color: scheme.outlineVariant, strokeWidth: 0.5),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  getTitlesWidget: (v, meta) => Text(
                    v == meta.max ? '' : v.toStringAsFixed(0),
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    if (i < 0 || i >= items.length) return const SizedBox.shrink();
                    if (items.length > 14 && i.isOdd) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(items[i].label,
                          style: const TextStyle(fontSize: 9), textAlign: TextAlign.center),
                    );
                  },
                ),
              ),
            ),
            extraLinesData: threshold == null
                ? null
                : ExtraLinesData(horizontalLines: [
                    HorizontalLine(
                      y: threshold!,
                      color: Colors.red.shade400,
                      strokeWidth: 1.5,
                      dashArray: [6, 4],
                      label: HorizontalLineLabel(
                        show: true,
                        alignment: Alignment.topRight,
                        style: TextStyle(fontSize: 10, color: Colors.red.shade700),
                        labelResolver: (l) => 'Threshold ${l.y.toStringAsFixed(0)}',
                      ),
                    ),
                  ]),
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                  '${items[group.x].label}\n${rod.toY.toStringAsFixed(1)} kWh',
                  const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
              touchCallback: (event, response) {
                if (onTap == null) return;
                if (event is FlTapUpEvent && response?.spot != null) {
                  onTap!(response!.spot!.touchedBarGroupIndex);
                }
              },
            ),
            barGroups: [
              for (var i = 0; i < items.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: items[i].value,
                    width: barWidth,
                    color: items[i].color ?? scheme.primary,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final VoidCallback? onTap;
  const StatTile(this.label, this.value, {super.key, this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: Card(
        margin: const EdgeInsets.all(4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.labelSmall),
                const SizedBox(height: 2),
                Text(value, style: t.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleSmall)),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Parse a number typed by the user; a decimal comma is accepted too.
double? parseNumber(String? s) {
  if (s == null) return null;
  final t = s.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

Future<String?> showNoteDialog(BuildContext context, {required String title, String? initial}) {
  final ctrl = TextEditingController(text: initial ?? '');
  final key = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Form(
        key: key,
        child: TextFormField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          maxLength: 300,
          decoration: const InputDecoration(
            hintText: 'e.g. checked: mock exam in the computer lab',
            border: OutlineInputBorder(),
          ),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'The note cannot be empty' : null,
        ),
      ),
      actions: [
        if (initial != null)
          TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Delete note')),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (key.currentState!.validate()) Navigator.pop(ctx, ctrl.text.trim());
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}
