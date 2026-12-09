import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'dashboard_page.dart';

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
    if (mounted) {
      setState(() => _allBreeds = List<Map<String, dynamic>>.from(data)..sort((a, b) => a['name'].compareTo(b['name'])));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: Navigator.canPop(context)
          ? AppBar(backgroundColor: Colors.transparent, elevation: 0)
          : null,
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _buildStep(
            title: "Growing Paws",
            subtitle: "The Digital Puppy Therapist",
            content: const Icon(Icons.auto_awesome, size: 80, color: Colors.teal),
            buttonText: "Begin",
            onPressed: () => _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeIn),
          ),
          _buildIdentityStep(),
          _buildGeneticsStep(),
        ],
      ),
    );
  }

  Widget _buildIdentityStep() {
    return Container(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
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
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () => _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeIn),
              child: const Text("Next"),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneticsStep() {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Text("Genetics", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.teal)),
          const SizedBox(height: 20),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Purebred', label: Text('Purebred')),
                      ButtonSegment(value: 'Crossbreed', label: Text('Crossbreed')),
                    ],
                    selected: {_breedType},
                    onSelectionChanged: (v) => setState(() => _breedType = v.first),
                  ),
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
                ],
              ),
            ),
          ),
          SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: _saveAndFinish, child: const Text("Finish Setup"))),
        ],
      ),
    );
  }

  Widget _traitCard(Map<String, dynamic> b) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.teal.shade50, borderRadius: BorderRadius.circular(8)),
        child: Text("${b['name']}\nEnergy: ${b['energy_level']}/5 • Trainability: ${b['trainability']}/5", style: const TextStyle(fontSize: 12)),
      );

  Widget _buildSearchableBreedSelector({required String label, required Function(Map<String, dynamic>?) onSelected}) => SearchAnchor(
        builder: (context, c) => SearchBar(controller: c, onTap: () => c.openView(), hintText: label, leading: const Icon(Icons.search)),
        suggestionsBuilder: (context, c) => _allBreeds
            .where((b) => b['name'].toString().toLowerCase().contains(c.text.toLowerCase()))
            .map((b) => ListTile(
                  title: Text(b['name']),
                  onTap: () {
                    c.closeView(b['name']);
                    onSelected(b);
                  },
                ))
            .toList(),
      );

  Future<void> _saveAndFinish() async {
    try {
      final birthDate = DateTime(_selYear, _selMonth, _selDay);
      double target = (_p1Data!['avg_adult_weight_kg'] as num).toDouble();
      if (_breedType == 'Crossbreed' && _p2Data != null) {
        target = (target + (_p2Data!['avg_adult_weight_kg'] as num).toDouble()) / 2;
      }
      final res = await Supabase.instance.client
          .from('puppies')
          .insert({
            'name': _nameController.text,
            'breed_mix': _breedType == 'Purebred' ? _p1Data!['name'] : "${_p1Data!['name']} x ${_p2Data!['name']}",
            'birth_date': birthDate.toIso8601String(),
            'target_weight_kg': target,
          })
          .select()
          .single();
      await Supabase.instance.client.from('weight_logs').insert({
        'puppy_id': res['id'],
        'weight_kg': double.parse(_weightController.text),
        'log_date': DateTime.now().toIso8601String(),
      });
      if (mounted) {
        Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (context) => const DashboardPage()), (route) => false);
      }
    } catch (e) {
      debugPrint("$e");
    }
  }

  Widget _buildStep({required String title, required String subtitle, required Widget content, required String buttonText, required VoidCallback onPressed}) => Container(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.teal)),
            Text(subtitle),
            const SizedBox(height: 40),
            content,
            const Spacer(),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: onPressed, child: Text(buttonText))),
          ],
        ),
      );
}

