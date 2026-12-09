import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'dart:math';

class WeightDetailsPage extends StatefulWidget {
  final Map<String, dynamic> puppy;
  const WeightDetailsPage({super.key, required this.puppy});
  @override
  State<WeightDetailsPage> createState() => _WeightDetailsPageState();
}

class _WeightDetailsPageState extends State<WeightDetailsPage> {
  final _newWeightController = TextEditingController();
  final _foodKcalController = TextEditingController(text: "3600");
  DateTime _selectedLogDate = DateTime.now();
  Key _refreshKey = UniqueKey();

  Future<void> _addWeight() async {
    if (_newWeightController.text.isEmpty) return;
    await Supabase.instance.client.from('weight_logs').insert({
      'puppy_id': widget.puppy['id'],
      'weight_kg': double.parse(_newWeightController.text),
      'log_date': _selectedLogDate.toIso8601String(),
    });
    _newWeightController.clear();
    if (mounted) Navigator.pop(context);
    setState(() => _refreshKey = UniqueKey());
  }

  Future<void> _deleteWeight(dynamic id) async {
    try {
      await Supabase.instance.client.from('weight_logs').delete().eq('id', id);
      if (mounted) {
        setState(() => _refreshKey = UniqueKey());
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Entry deleted"), duration: Duration(seconds: 1)));
      }
    } catch (e) {
      debugPrint("Delete Error: $e");
    }
  }

  Widget _buildHealthBriefing(List<Map<String, dynamic>> logs) {
    if (logs.length < 2) return _briefingCard("🌱 Foundation Phase", "Log again in 7 days to reveal ${widget.puppy['name']}'s growth momentum.", Colors.blue);

    final latest = logs.last;
    final prev = logs[logs.length - 2];
    final days = DateTime.parse(latest['log_date']).difference(DateTime.parse(prev['log_date'])).inDays;
    double gain = ((latest['weight_kg'] - prev['weight_kg']) / prev['weight_kg']) / (days > 0 ? days : 1) * 7;

    if (gain > 0.12) return _briefingCard("🚀 Rapid Growth", "${widget.puppy['name']} is gaining weight quickly. High-velocity growth can stress developing joints.", Colors.orange);
    return _briefingCard("✨ Elite Growth", "Sustainable, steady momentum. This pace is perfect for long-term health.", Colors.teal);
  }

  Widget _briefingCard(String title, String desc, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.3))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [Icon(Icons.auto_awesome, color: color, size: 18), const SizedBox(width: 8), Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: color))]),
          const SizedBox(height: 6),
          Text(desc, style: TextStyle(fontSize: 13, color: Colors.grey.shade800, height: 1.4)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double targetW = (widget.puppy['target_weight_kg'] as num).toDouble();

    return Scaffold(
      appBar: AppBar(title: Text(widget.puppy['name'])),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        key: _refreshKey,
        stream: Supabase.instance.client.from('weight_logs').stream(primaryKey: ['id']).eq('puppy_id', widget.puppy['id']).order('log_date', ascending: true),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final logs = snapshot.data!;
          final currentW = logs.isNotEmpty ? (logs.last['weight_kg'] as num).toDouble() : 1.0;

          double dailyKcal = 70 * pow(currentW, 0.75).toDouble() * 2.5;
          int grams = (dailyKcal / ((double.tryParse(_foodKcalController.text) ?? 3600) / 1000)).round();

          double minW = logs.isEmpty ? 0 : logs.map((e) => (e['weight_kg'] as num).toDouble()).reduce(min);
          double maxW = logs.isEmpty ? targetW : logs.map((e) => (e['weight_kg'] as num).toDouble()).reduce(max);
          double graphMin = (minW - 1.5).clamp(0, double.infinity);
          double graphMax = max(maxW + 2, targetW + 1);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              _buildHealthBriefing(logs),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(16)),
                child: Column(children: [
                  const Row(children: [Icon(Icons.restaurant, color: Colors.white, size: 16), SizedBox(width: 8), Text("DAILY FEEDING TARGET", style: TextStyle(color: Colors.white, letterSpacing: 1.2, fontSize: 10))]),
                  const SizedBox(height: 12),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text("${grams}g", style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
                    Text("≈ ${(grams / 110).toStringAsFixed(1)} Cups", style: const TextStyle(color: Colors.grey, fontSize: 16)),
                  ]),
                  const Divider(color: Colors.white24, height: 32),
                  TextField(
                    controller: _foodKcalController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: const InputDecoration(labelText: "Food Density (kcal/kg)", labelStyle: TextStyle(color: Colors.white70), border: InputBorder.none, suffixIcon: Icon(Icons.edit, color: Colors.white24, size: 16)),
                  ),
                ]),
              ),
              const SizedBox(height: 32),
              const Align(alignment: Alignment.centerLeft, child: Text("Growth Curve", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              const SizedBox(height: 16),
              SizedBox(
                height: 250,
                child: LineChart(
                  LineChartData(
                    minY: graphMin,
                    maxY: graphMax,
                    gridData: FlGridData(show: true, drawVerticalLine: false, getDrawingHorizontalLine: (v) => FlLine(color: Colors.grey.shade100, strokeWidth: 1)),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 30, getTitlesWidget: (v, m) {
                        if (v.toInt() >= 0 && v.toInt() < logs.length) return Padding(padding: const EdgeInsets.only(top: 8), child: Text(DateFormat('MMM d').format(DateTime.parse(logs[v.toInt()]['log_date'])), style: TextStyle(fontSize: 9, color: Colors.grey.shade500)));
                        return const SizedBox();
                      })),
                      leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40, getTitlesWidget: (v, m) => Text("${v.toInt()}kg", style: TextStyle(fontSize: 10, color: Colors.grey.shade400)))),
                    ),
                    extraLinesData: ExtraLinesData(horizontalLines: [HorizontalLine(y: targetW, color: Colors.red.withOpacity(0.2), strokeWidth: 2, dashArray: [10, 5], label: HorizontalLineLabel(show: true, labelResolver: (l) => 'Adult Goal'))]),
                    lineBarsData: [
                      LineChartBarData(
                        spots: logs.asMap().entries.map((e) => FlSpot(e.key.toDouble(), (e.value['weight_kg'] as num).toDouble())).toList(),
                        isCurved: true,
                        color: Colors.teal,
                        barWidth: 4,
                        isStrokeCapRound: true,
                        dotData: const FlDotData(show: true),
                        belowBarData: BarAreaData(show: true, gradient: LinearGradient(colors: [Colors.teal.withOpacity(0.2), Colors.teal.withOpacity(0.0)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text("Weight History", style: TextStyle(fontWeight: FontWeight.bold)),
                TextButton.icon(onPressed: _showAddWeightDialog, icon: const Icon(Icons.add), label: const Text("Log Weight")),
              ]),
              const Divider(),
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: logs.length,
                itemBuilder: (context, i) {
                  final log = logs[logs.length - 1 - i];
                  return ListTile(
                    title: Text("${log['weight_kg']} kg", style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(DateFormat('MMMM dd').format(DateTime.parse(log['log_date']))),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20), onPressed: () => _confirmDelete(log['id'])),
                  );
                },
              ),
            ]),
          );
        },
      ),
    );
  }

  void _confirmDelete(dynamic id) {
    showDialog(context: context, builder: (context) => AlertDialog(title: const Text("Delete this log?"), actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
      ElevatedButton(
        style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
        onPressed: () async {
          await _deleteWeight(id);
          if (mounted) Navigator.pop(context);
        },
        child: const Text("Delete"),
      ),
    ]));
  }

  void _showAddWeightDialog() {
    _selectedLogDate = DateTime.now();
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        title: const Text("New Weigh-in"),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: _newWeightController, keyboardType: const TextInputType.numberWithOptions(decimal: true), autofocus: true, decoration: const InputDecoration(labelText: "Current Weight (kg)", border: OutlineInputBorder())),
          const SizedBox(height: 16),
          const Text("When was this?", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ChoiceChip(label: const Text("Today"), selected: DateUtils.isSameDay(_selectedLogDate, DateTime.now()), onSelected: (v) => setDialogState(() => _selectedLogDate = DateTime.now())),
            ChoiceChip(label: const Text("Yesterday"), selected: DateUtils.isSameDay(_selectedLogDate, DateTime.now().subtract(const Duration(days: 1))), onSelected: (v) => setDialogState(() => _selectedLogDate = DateTime.now().subtract(const Duration(days: 1)))),
            ActionChip(avatar: const Icon(Icons.calendar_month, size: 16, color: Colors.teal), label: const Text("Other"), onPressed: () async {
              final d = await showDatePicker(context: context, initialDate: _selectedLogDate, firstDate: DateTime(2020), lastDate: DateTime.now());
              if (d != null) setDialogState(() => _selectedLogDate = d);
            }),
          ]),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")), ElevatedButton(onPressed: _addWeight, child: const Text("Save Log"))],
      )),
    );
  }
}

