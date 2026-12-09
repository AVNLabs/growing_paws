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
  dynamic _selectedPuppyId;
  Map _latestWeights = {};

  @override
  void initState() {
    super.initState();
    _loadFoods();
    _loadLatestWeights();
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

  Future _loadLatestWeights() async {
    try {
      final logs = await Supabase.instance.client
          .from('weight_logs')
          .select()
          .order('log_date', ascending: false);
      final Map weightsMap = {};
      for (final log in logs) {
        final pid = log['puppy_id'];
        if (!weightsMap.containsKey(pid) && log['weight_kg'] != null) {
          weightsMap[pid] = (log['weight_kg'] as num).toDouble();
        }
      }
      if (mounted) {
        setState(() {
          _latestWeights = weightsMap;
        });
      }
    } catch (e) {
      debugPrint("Error loading latest weights: " + e.toString());
    }
  }

  int _calculateAgeMonths(dynamic birthDateRaw) {
    if (birthDateRaw == null) return 12;
    try {
      final birth = DateTime.parse(birthDateRaw.toString());
      final now = DateTime.now();
      return (now.year - birth.year) * 12 + (now.month - birth.month);
    } catch (_) {
      return 12;
    }
  }

  String _buildPersonalizedTip(DogFood food, Map? dog) {
    if (dog == null) return "";
    final String name = dog['name'] ?? 'your dog';
    final double? weight = _latestWeights[dog['id']] ??
        (dog['current_weight'] != null ? (dog['current_weight'] as num).toDouble() : null);
    final int ageMonths = _calculateAgeMonths(dog['birth_date']);
    final bool isPuppy = ageMonths < 12;

    final String weightLabel = weight != null ? " (" + weight.toStringAsFixed(1) + " kg)" : "";

    if (food.status == 'Toxic') {
      if (weight != null && weight < 12.0) {
        return "For " + name + weightLabel + ": smaller body weight means toxic levels are reached very fast—contact your vet immediately if ingested.";
      }
      return "For " + name + weightLabel + ": even moderate amounts can cause serious toxicity—contact your vet immediately if ingested.";
    }

    if (food.status == 'Caution') {
      if (isPuppy) {
        return "For " + name + " (puppy" + weightLabel + "): developing stomachs are extra sensitive—offer only a tiny pea-sized test piece if safe to try.";
      }
      if (weight != null && weight < 12.0) {
        return "For " + name + weightLabel + ": keep portions extra small (1–2 tiny bites) to avoid tummy upset or excess calories.";
      }
      return "For " + name + weightLabel + ": introduce slowly in small amounts and watch for any digestive upset.";
    }

    // Status == 'Safe'
    String portionNote = "";
    if (weight != null && weight > 0) {
      // Standard veterinary 10% daily treat calorie budget: ~10% of RER (30 * kg + 70)
      final int treatCalCap = ((30 * weight + 70) * 0.10).round();
      portionNote = " Keep daily treats under ~" + treatCalCap.toString() + " kcal (10% rule).";
    }
    final String stageNote = isPuppy
        ? " Cut into pea-sized pieces for puppy teeth."
        : " Serve in bite-sized pieces to maintain healthy adult weight.";

    return "For " + name + weightLabel + ":" + stageNote + portionNote;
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
        content: const Text("This will delete this dog and all their weight logs. If none remain, you will return to the welcome screen."),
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
        setState(() {
          if (_selectedPuppyId == puppyId) _selectedPuppyId = null;
          _refreshKey = UniqueKey();
        });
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
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (context) => const OnboardingFlow()));
              _loadLatestWeights();
            },
            icon: const Icon(Icons.add_circle_outline, color: Colors.teal),
            label: const Text("Add Dog", style: TextStyle(color: Colors.teal, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: StreamBuilder(
        key: _refreshKey,
        stream: Supabase.instance.client.from('puppies').stream(primaryKey: ['id']),
        builder: (context, snapshot) {
          final List pack = snapshot.data ?? [];
          Map? activeDog;
          if (pack.isNotEmpty) {
            activeDog = pack.first;
              for (final p in pack) {
              if (p['id'] == _selectedPuppyId) {
              activeDog = p;
              break;
              }
            }
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Kitchen Guardian", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    if (activeDog != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.teal.shade50,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          "Tailored for " + activeDog['name'],
                          style: const TextStyle(fontSize: 12, color: Colors.teal, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),

                if (pack.length > 1) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: pack.map((dog) {
                        final bool isSelected = activeDog != null && dog['id'] == activeDog['id'];
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(dog['name']),
                            selected: isSelected,
                            selectedColor: Colors.teal.shade100,
                            onSelected: (_) {
                              setState(() {
                                _selectedPuppyId = dog['id'];
                              });
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],

                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: _searchFood,
                  decoration: InputDecoration(
                    hintText: activeDog != null
                        ? "Can " + activeDog['name'] + " eat... (e.g. Mango, Grape)"
                        : "Can my dog eat... (e.g. Mango, Grape)",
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
                      children: _filteredFoods.map((f) {
                        final String personalTip = _buildPersonalizedTip(f, activeDog);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            leading: Icon(f.icon, color: f.color, size: 28),
                            title: Text(f.name + " (" + f.status + ")", style: TextStyle(fontWeight: FontWeight.bold, color: f.color)),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 2),
                                Text(f.message, style: const TextStyle(fontSize: 12)),
                                if (personalTip.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: f.color.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      personalTip,
                                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: f.color.withOpacity(0.9)),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList(),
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

                if (!snapshot.hasData)
                  const Center(child: CircularProgressIndicator())
                else if (pack.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const OnboardingFlow())),
                        icon: const Icon(Icons.pets),
                        label: const Text("Start Fresh Setup"),
                      ),
                    ),
                  )
                else
                  Column(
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
                                      tooltip: "Remove dog",
                                      onPressed: () => _deletePuppy(pup['id'], pup['name']),
                                    ),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                                onTap: () async {
                                  await Navigator.push(context, MaterialPageRoute(builder: (context) => WeightDetailsPage(puppy: pup)));
                                  _loadLatestWeights();
                                },
                              ),
                            ))
                        .toList(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}