import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'weight_details_page.dart';
import 'onboarding_flow.dart';

class DogFood {
  final String name;
  final String status;
  final String message;

  DogFood(this.name, this.status, this.message);

  IconData get icon {
    if (status == 'Toxic') return Icons.dangerous;
    if (status == 'Caution') return Icons.warning;
    return Icons.check_circle;
  }

  Color get color {
    if (status == 'Toxic') return Colors.red;
    if (status == 'Caution') return Colors.orange;
    return Colors.green;
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final TextEditingController _searchController = TextEditingController();
  List _allFoods = [];
  List _filteredFoods = [];
  Key _refreshKey = UniqueKey();
  Timer? _logDebounce;
  String _lastLoggedQuery = '';

  @override
  void initState() {
    super.initState();
    _loadFoods();
  }

  @override
  void dispose() {
    _logDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future _loadFoods() async {
    try {
      final data = await Supabase.instance.client.from('foods').select();
      if (mounted && data.isNotEmpty) {
        setState(() {
          _allFoods = data
              .map((row) => DogFood(row['name'], row['status'], row['message']))
              .toList();
        });
      }
    } catch (e) {
      debugPrint("Error loading foods: " + e.toString());
    }
  }

  void _searchFood(String query) {
    final cleanQuery = query.trim();
    _logDebounce?.cancel();

    setState(() {
      if (cleanQuery.isEmpty) {
        _filteredFoods = [];
      } else {
        _filteredFoods = _allFoods
            .where((f) => f.name.toLowerCase().contains(cleanQuery.toLowerCase()))
            .toList();
      }
    });

    // Silently log missing food after user pauses typing for 1.2 seconds
    if (cleanQuery.length >= 3 && _filteredFoods.isEmpty) {
      _logDebounce = Timer(const Duration(milliseconds: 1200), () {
        _logMissingFood(cleanQuery);
      });
    }
  }

  Future _logMissingFood(String foodQuery) async {
    final normalized = foodQuery.toLowerCase().trim();
    if (normalized == _lastLoggedQuery) return;
    _lastLoggedQuery = normalized;

    try {
      await Supabase.instance.client.rpc('log_missing_food', params: {'food_query': normalized});
    } catch (e) {
      debugPrint("Could not log missing food: " + e.toString());
    }
  }

  Future _openVetLookup(String foodQuery) async {
    _logMissingFood(foodQuery);
    final encoded = Uri.encodeComponent("can dogs eat " + foodQuery.trim());
    final url = Uri.parse("https://www.akc.org/?s=" + encoded);
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Future _deletePuppy(dynamic puppyId, String name) async {
    final confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Remove " + name + "?"),
        content: const Text("This will delete this puppy and all their weight logs. If no puppies remain, you will return to the welcome screen."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Remove"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await Supabase.instance.client.from('weight_logs').delete().eq('puppy_id', puppyId);
      await Supabase.instance.client.from('puppies').delete().eq('id', puppyId);
      if (mounted) {
        setState(() => _refreshKey = UniqueKey());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String currentQuery = _searchController.text.trim();
    final bool hasQuery = currentQuery.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Growing Paws", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const OnboardingFlow())),
            icon: const Icon(Icons.add_circle_outline, color: Colors.teal),
            label: const Text("Add Puppy", style: TextStyle(color: Colors.teal, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Kitchen Guardian", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              onChanged: _searchFood,
              decoration: InputDecoration(
                hintText: "Can my puppy eat... (e.g. Banana, Grape)",
                prefixIcon: const Icon(Icons.search, color: Colors.teal),
                suffixIcon: hasQuery
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _searchFood('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
              ),
            ),

            if (_filteredFoods.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
                child: Column(
                  children: _filteredFoods
                      .map((f) => ListTile(
                            leading: Icon(f.icon, color: f.color, size: 28),
                            title: Text(f.name + " (" + f.status + ")", style: TextStyle(fontWeight: FontWeight.bold, color: f.color)),
                            subtitle: Text(f.message, style: const TextStyle(fontSize: 12)),
                          ))
                      .toList(),
                ),
              )
            else if (hasQuery)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.teal.shade100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '"' + currentQuery + '" is not in our verified list yet.',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      "We've logged it for our team to review. Need an answer right now? Check the AKC veterinary guide:",
                      style: TextStyle(fontSize: 12, color: Colors.black87),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _openVetLookup(currentQuery),
                        icon: const Icon(Icons.open_in_new, size: 16, color: Colors.teal),
                        label: Text(
                          'Check AKC Guide for "' + currentQuery + '"',
                          style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.teal),
                          backgroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 32),
            const Text("Your Pack", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),

            StreamBuilder(
              key: _refreshKey,
              stream: Supabase.instance.client.from('puppies').stream(primaryKey: ['id']),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final pack = snapshot.data!;
                if (pack.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const OnboardingFlow())),
                        icon: const Icon(Icons.pets),
                        label: const Text("Start Fresh Setup"),
                      ),
                    ),
                  );
                }
                return Column(
                  children: pack
                      .map((pup) => Card(
                            color: Colors.teal.shade50,
                            margin: const EdgeInsets.only(bottom: 16),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              leading: const CircleAvatar(backgroundColor: Colors.teal, child: Icon(Icons.pets, color: Colors.white)),
                              title: Text(pup['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                              subtitle: Text(pup['breed_mix']),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                    tooltip: "Remove puppy",
                                    onPressed: () => _deletePuppy(pup['id'], pup['name']),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => WeightDetailsPage(puppy: pup))),
                            ),
                          ))
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}