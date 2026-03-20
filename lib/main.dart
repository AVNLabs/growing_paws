import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'dart:math';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://lcffyjtwslbzugvtzspg.supabase.co',
    anonKey: 'sb_publishable_cjU7BTczBlv2kW34HHfvAw_169dLs9S',
  );
  runApp(const GrowingPawsApp());
}

class GrowingPawsApp extends StatelessWidget {
  const GrowingPawsApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF006064), secondary: Colors.orangeAccent),
        useMaterial3: true,
        cardTheme: const CardThemeData(
          elevation: 0, 
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16)))
        ),
      ),
      home: Scaffold(
        backgroundColor: Colors.grey.shade100,
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 450),
            decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20)]),
            child: const AppLoader(),
          ),
        ),
      ),
    );
  }
}

class AppLoader extends StatelessWidget {
  const AppLoader({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: Supabase.instance.client.from('puppies').stream(primaryKey: ['id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasData && snapshot.data!.isNotEmpty) return const DashboardPage();
        return const OnboardingFlow();
      },
    );
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Your Pack", style: TextStyle(fontWeight: FontWeight.bold)), backgroundColor: Colors.white),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: Supabase.instance.client.from('puppies').stream(primaryKey: ['id']),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final pack = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: pack.length,
            itemBuilder: (context, i) {
              final pup = pack[i];
              return Card(
                color: Colors.teal.shade50,
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: const CircleAvatar(backgroundColor: Colors.teal, child: Icon(Icons.pets, color: Colors.white)),
                  title: Text(pup['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  subtitle: Text(pup['breed_mix']),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => WeightDetailsPage(puppy: pup))),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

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
    if(mounted) Navigator.pop(context);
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

          // Scale Logic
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
                    Text("≈ ${(grams/110).toStringAsFixed(1)} Cups", style: const TextStyle(color: Colors.grey, fontSize: 16)),
                  ]),
                  const Divider(color: Colors.white24, height: 32),
                  TextField(
                    controller: _foodKcalController, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}),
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
                    minY: graphMin, maxY: graphMax,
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
                        isCurved: true, color: Colors.teal, barWidth: 4, isStrokeCapRound: true, dotData: const FlDotData(show: true),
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
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                itemCount: logs.length, itemBuilder: (context, i) {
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
      ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white), onPressed: () async { 
        await _deleteWeight(id); 
        if(mounted) Navigator.pop(context); 
      }, child: const Text("Delete")),
    ]));
  }

  void _showAddWeightDialog() {
    _selectedLogDate = DateTime.now();
    showDialog(
      context: context, builder: (context) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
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

class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});
  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final PageController _pageController = PageController();
  final _nameController = TextEditingController();
  final _weightController = TextEditingController();
  int _selDay = DateTime.now().day;
  int _selMonth = DateTime.now().month;
  int _selYear = DateTime.now().year;
  String _breedType = 'Purebred';
  Map<String, dynamic>? _p1Data;
  Map<String, dynamic>? _p2Data;
  List<Map<String, dynamic>> _allBreeds = [];

  @override
  void initState() {
    super.initState();
    _fetchBreeds();
  }

  Future<void> _fetchBreeds() async {
    final data = await Supabase.instance.client.from('breeds').select();
    setState(() => _allBreeds = List<Map<String, dynamic>>.from(data)..sort((a,b) => a['name'].compareTo(b['name'])));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController, physics: const NeverScrollableScrollPhysics(),
        children: [
          _buildStep(title: "Growing Paws", subtitle: "The Digital Puppy Therapist", content: const Icon(Icons.auto_awesome, size: 80, color: Colors.teal), buttonText: "Begin", onPressed: () => _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeIn)),
          _buildIdentityStep(),
          _buildGeneticsStep(),
        ],
      ),
    );
  }

  Widget _buildIdentityStep() {
    return Container(padding: const EdgeInsets.all(32), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Text("Identity", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.teal)),
      const SizedBox(height: 30),
      TextField(controller: _nameController, decoration: const InputDecoration(labelText: "Puppy's Name", border: OutlineInputBorder())),
      const SizedBox(height: 20),
      const Align(alignment: Alignment.centerLeft, child: Text("Birth Date", style: TextStyle(fontWeight: FontWeight.bold))),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: DropdownButtonFormField<int>(value: _selDay, items: List.generate(31, (i) => DropdownMenuItem(value: i + 1, child: Text("${i + 1}"))), onChanged: (v) => setState(() => _selDay = v!))),
        const SizedBox(width: 8),
        Expanded(flex: 2, child: DropdownButtonFormField<int>(value: _selMonth, items: List.generate(12, (i) => DropdownMenuItem(value: i + 1, child: Text(DateFormat('MMMM').format(DateTime(2024, i + 1))))), onChanged: (v) => setState(() => _selMonth = v!))),
        const SizedBox(width: 8),
        Expanded(child: DropdownButtonFormField<int>(value: _selYear, items: List.generate(10, (i) => DropdownMenuItem(value: 2026 - i, child: Text("${2026 - i}"))), onChanged: (v) => setState(() => _selYear = v!))),
      ]),
      const Spacer(),
      SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: () => _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeIn), child: const Text("Next"))),
    ]));
  }

  Widget _buildGeneticsStep() {
    return Container(padding: const EdgeInsets.all(24), child: Column(children: [
      const Text("Genetics", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.teal)),
      const SizedBox(height: 20),
      Expanded(child: SingleChildScrollView(child: Column(children: [
        SegmentedButton<String>(segments: const [ButtonSegment(value: 'Purebred', label: Text('Purebred')), ButtonSegment(value: 'Crossbreed', label: Text('Crossbreed'))], selected: {_breedType}, onSelectionChanged: (v) => setState(() => _breedType = v.first)),
        const SizedBox(height: 20),
        _buildSearchableBreedSelector(label: "Select Parent 1", onSelected: (b) => setState(() => _p1Data = b)),
        if (_p1Data != null) _traitCard(_p1Data!),
        if (_breedType == 'Crossbreed') ...[
          const SizedBox(height: 16),
          _buildSearchableBreedSelector(label: "Select Parent 2", onSelected: (b) => setState(() => _p2Data = b)),
          if (_p2Data != null) _traitCard(_p2Data!),
        ],
        const SizedBox(height: 20),
        TextField(controller: _weightController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Current Weight (kg)", border: OutlineInputBorder())),
      ]))),
      SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: _saveAndFinish, child: const Text("Finish Setup"))),
    ]));
  }

  Widget _traitCard(Map<String, dynamic> b) => Container(width: double.infinity, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.teal.shade50, borderRadius: BorderRadius.circular(8)), child: Text("${b['name']}\nEnergy: ${b['energy_level']}/5 • Trainability: ${b['trainability']}/5", style: const TextStyle(fontSize: 12)));

  Widget _buildSearchableBreedSelector({required String label, required Function(Map<String, dynamic>?) onSelected}) => SearchAnchor(builder: (context, c) => SearchBar(controller: c, onTap: () => c.openView(), hintText: label, leading: const Icon(Icons.search)), suggestionsBuilder: (context, c) => _allBreeds.where((b) => b['name'].toString().toLowerCase().contains(c.text.toLowerCase())).map((b) => ListTile(title: Text(b['name']), onTap: () { c.closeView(b['name']); onSelected(b); })).toList());

  Future<void> _saveAndFinish() async {
    try {
      final birthDate = DateTime(_selYear, _selMonth, _selDay);
      double target = (_p1Data!['avg_adult_weight_kg'] as num).toDouble();
      if (_breedType == 'Crossbreed' && _p2Data != null) target = (target + (_p2Data!['avg_adult_weight_kg'] as num).toDouble()) / 2;
      final res = await Supabase.instance.client.from('puppies').insert({'name': _nameController.text, 'breed_mix': _breedType == 'Purebred' ? _p1Data!['name'] : "${_p1Data!['name']} x ${_p2Data!['name']}", 'birth_date': birthDate.toIso8601String(), 'target_weight_kg': target}).select().single();
      await Supabase.instance.client.from('weight_logs').insert({'puppy_id': res['id'], 'weight_kg': double.parse(_weightController.text), 'log_date': DateTime.now().toIso8601String()});
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const DashboardPage()));
    } catch (e) { debugPrint("$e"); }
  }

  Widget _buildStep({required String title, required String subtitle, required Widget content, required String buttonText, required VoidCallback onPressed}) => Container(padding: const EdgeInsets.all(32), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.teal)), Text(subtitle), const SizedBox(height: 40), content, const Spacer(), SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: onPressed, child: Text(buttonText)))]));
}

