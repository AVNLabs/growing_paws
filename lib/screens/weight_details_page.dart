import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

class WeightDetailsPage extends StatefulWidget {
final Map puppy;
const WeightDetailsPage({super.key, required this.puppy});

@override
State createState() => _WeightDetailsPageState();
}

class _WeightDetailsPageState extends State {
final TextEditingController _weightController = TextEditingController();
DateTime _selectedDate = DateTime.now();
int _kcalPerKg = 3600;
bool _isHighEnergy = false;
List _logs = [];
bool _isLoading = true;
String? _loadError;

Map get _dogData => (widget as WeightDetailsPage).puppy;

@override
void initState() {
 super.initState();
 _loadLogs();
}

@override
void dispose() {
 _weightController.dispose();
 super.dispose();
}

Future _loadLogs() async {
 setState(() {
   _isLoading = true;
   _loadError = null;
 });
 try {
   final data = await Supabase.instance.client
       .from('weight_logs')
       .select()
       .eq('puppy_id', _dogData['id'])
       .order('log_date', ascending: true);
   if (mounted) {
     setState(() {
       _logs = data;
       _isLoading = false;
     });
   }
 } catch (e) {
   if (mounted) {
     setState(() {
       _loadError = e.toString();
       _isLoading = false;
     });
   }
 }
}

int _calculateAgeMonths() {
 final birthRaw = _dogData['birth_date'];
 if (birthRaw == null) return 12;
 try {
   final birth = DateTime.parse(birthRaw.toString());
   final now = DateTime.now();
   return (now.year - birth.year) * 12 + (now.month - birth.month);
 } catch (_) {
   return 12;
 }
}

String _formatAgeLabel(int months) {
 if (months <= 11) {
   return months.toString() + (months == 1 ? " mo (Puppy)" : " mos (Puppy)");
 }
 final int years = months ~/ 12;
 final int remMonths = months % 12;
 if (remMonths == 0) {
   return years.toString() + (years == 1 ? " yr (Adult)" : " yrs (Adult)");
 }
 return years.toString() + "y " + remMonths.toString() + "m (Adult)";
}

double _calculateDailyKcal(double weightKg, int ageMonths) {
 final double rer = 30.0 * weightKg + 70.0;
 if (ageMonths <= 3) return rer * 3.0;
 if (ageMonths <= 11) return rer * 2.0;
 return rer * (_isHighEnergy ? 2.1 : 1.9);
}

Future _addWeightLog() async {
 final weightText = _weightController.text.trim().replaceAll(',', '.');
 final weight = double.tryParse(weightText);
 if (weight == null || weight <= 0) return;

 await Supabase.instance.client.from('weight_logs').insert({
   'puppy_id': _dogData['id'],
   'weight_kg': weight,
   'log_date': DateFormat('yyyy-MM-dd').format(_selectedDate),
 });

 _weightController.clear();
 if (mounted) {
   Navigator.pop(context);
   _loadLogs();
 }
}

Future _deleteLog(dynamic logId) async {
 await Supabase.instance.client.from('weight_logs').delete().eq('id', logId);
 if (mounted) {
   _loadLogs();
 }
}

void _showAddWeightDialog() {
 _selectedDate = DateTime.now();
 showDialog(
   context: context,
   builder: (context) => StatefulBuilder(
     builder: (context, setDialogState) => AlertDialog(
       title: Text("Log " + _dogData['name'] + "'s Weight"),
       content: Column(
         mainAxisSize: MainAxisSize.min,
         children: [
           TextField(
             controller: _weightController,
             keyboardType: const TextInputType.numberWithOptions(decimal: true),
             autofocus: true,
             decoration: const InputDecoration(
               labelText: "Weight (kg)",
               hintText: "e.g. 8.6",
               border: OutlineInputBorder(),
             ),
           ),
           const SizedBox(height: 16),
           Row(
             mainAxisAlignment: MainAxisAlignment.spaceBetween,
             children: [
               Text("Date: " + DateFormat('MMM dd, yyyy').format(_selectedDate)),
               TextButton.icon(
                 icon: const Icon(Icons.calendar_today, size: 16),
                 label: const Text("Change"),
                 onPressed: () async {
                   final picked = await showDatePicker(
                     context: context,
                     initialDate: _selectedDate,
                     firstDate: DateTime(2015),
                     lastDate: DateTime.now(),
                   );
                   if (picked != null) {
                     setDialogState(() => _selectedDate = picked);
                   }
                 },
               ),
             ],
           ),
         ],
       ),
       actions: [
         TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
         ElevatedButton(
           style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
           onPressed: _addWeightLog,
           child: const Text("Save"),
         ),
       ],
     ),
   ),
 );
}

void _showEditKcalDialog() {
 final controller = TextEditingController(text: _kcalPerKg.toString());
 showDialog(
   context: context,
   builder: (context) => AlertDialog(
     title: const Text("Food Calorie Density"),
     content: TextField(
       controller: controller,
       keyboardType: TextInputType.number,
       decoration: const InputDecoration(
         labelText: "kcal per kg (check back of bag)",
         hintText: "e.g. 3600",
         border: OutlineInputBorder(),
       ),
     ),
     actions: [
       TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
       ElevatedButton(
         style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
         onPressed: () {
           final val = int.tryParse(controller.text.trim());
           if (val != null && val >= 1001 && val <= 6999) {
             setState(() => _kcalPerKg = val);
           }
           Navigator.pop(context);
         },
         child: const Text("Update"),
       ),
     ],
   ),
 );
}

Widget _buildStatCard(String label, String value, IconData icon, Color accent) {
 return Expanded(
   child: Container(
     padding: const EdgeInsets.all(14),
     decoration: BoxDecoration(
       color: Colors.white,
       borderRadius: BorderRadius.circular(14),
       border: Border.all(color: Colors.grey.shade200),
     ),
     child: Column(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         Icon(icon, size: 18, color: accent),
         const SizedBox(height: 8),
         Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
         const SizedBox(height: 2),
         Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
       ],
     ),
   ),
 );
}

Widget _buildSprint3PreviewTile(IconData icon, String title, String subtitle) {
 return Container(
   margin: const EdgeInsets.only(bottom: 10),
   padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
   decoration: BoxDecoration(
     color: Colors.grey.shade50,
     borderRadius: BorderRadius.circular(12),
     border: Border.all(color: Colors.grey.shade200),
   ),
   child: Row(
     children: [
       CircleAvatar(
         radius: 18,
         backgroundColor: Colors.teal.shade50,
         child: Icon(icon, size: 18, color: Colors.teal),
       ),
       const SizedBox(width: 12),
       Expanded(
         child: Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           children: [
             Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
             const SizedBox(height: 2),
             Text(subtitle, style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
           ],
         ),
       ),
       Container(
         padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
         decoration: BoxDecoration(
           color: Colors.teal.shade50,
           borderRadius: BorderRadius.circular(8),
         ),
         child: const Text("Sprint 3", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.teal)),
       ),
     ],
   ),
 );
}

@override
Widget build(BuildContext context) {
 final int ageMonths = _calculateAgeMonths();
 final bool isAdult = ageMonths >= 12;

 if (_isLoading) {
   return Scaffold(
     backgroundColor: const Color(0xFFF8FAFC),
     appBar: AppBar(
       title: Text(_dogData['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
       backgroundColor: Colors.white,
       elevation: 0,
     ),
     body: const Center(child: CircularProgressIndicator()),
   );
 }

 if (_loadError != null) {
   return Scaffold(
     backgroundColor: const Color(0xFFF8FAFC),
     appBar: AppBar(
       title: Text(_dogData['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
       backgroundColor: Colors.white,
       elevation: 0,
     ),
     body: Center(
       child: Padding(
         padding: const EdgeInsets.all(20),
         child: Text("Could not load weight logs: " + _loadError!),
       ),
     ),
   );
 }

 final List logs = _logs;
 final double fallbackWeight = _dogData['current_weight'] != null
     ? (_dogData['current_weight'] as num).toDouble()
     : 8.0;
 final double currentWeight = logs.isNotEmpty
     ? (logs.last['weight_kg'] as num).toDouble()
     : fallbackWeight;

 final double dailyKcal = _calculateDailyKcal(currentWeight, ageMonths);
 final int dailyGrams = (dailyKcal / (_kcalPerKg / 1000.0)).round();
 final double cups = dailyGrams / 110.0;

 final double minHealthy = double.parse((currentWeight * 0.94).toStringAsFixed(1));
 final double maxHealthy = double.parse((currentWeight * 1.07).toStringAsFixed(1));

 final spots = List.generate(
   logs.length,
   (i) => FlSpot(i.toDouble(), (logs[i]['weight_kg'] as num).toDouble()),
 );

 return Scaffold(
   backgroundColor: const Color(0xFFF8FAFC),
   appBar: AppBar(
     title: Column(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         Text(_dogData['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
         Text(
           _dogData['breed_mix'] ?? '',
           style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.normal),
         ),
       ],
     ),
     backgroundColor: Colors.white,
     elevation: 0,
   ),
   body: Center(
     child: ConstrainedBox(
       constraints: const BoxConstraints(maxWidth: 720),
       child: SingleChildScrollView(
         padding: const EdgeInsets.all(20),
         child: Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           children: [
             Container(
               width: double.infinity,
               padding: const EdgeInsets.all(16),
               decoration: BoxDecoration(
                 color: Colors.teal.shade50,
                 borderRadius: BorderRadius.circular(14),
                 border: Border.all(color: Colors.teal.shade100),
               ),
               child: Row(
                 children: [
                   CircleAvatar(
                     backgroundColor: Colors.teal,
                     child: Icon(isAdult ? Icons.verified_user : Icons.trending_up, color: Colors.white),
                   ),
                   const SizedBox(width: 14),
                   Expanded(
                     child: Column(
                       crossAxisAlignment: CrossAxisAlignment.start,
                       children: [
                         Text(
                           isAdult ? "Adult Maintenance Mode" : "Active Puppy Growth",
                           style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.teal),
                         ),
                         const SizedBox(height: 3),
                         Text(
                           isAdult
                               ? "Target healthy adult band: " + minHealthy.toString() + " – " + maxHealthy.toString() + " kg. Steady weight keeps joints and heart healthy."
                               : "Steady puppy momentum! Log weight every 1–2 weeks to adjust portion targets.",
                           style: const TextStyle(fontSize: 12.5, color: Colors.black87),
                         ),
                       ],
                     ),
                   ),
                 ],
               ),
             ),

             const SizedBox(height: 16),

             Row(
               children: [
                 _buildStatCard("Current Weight", currentWeight.toStringAsFixed(1) + " kg", Icons.monitor_weight_outlined, Colors.teal),
                 const SizedBox(width: 10),
                 _buildStatCard("Life Stage", _formatAgeLabel(ageMonths), Icons.cake_outlined, Colors.indigo),
                 const SizedBox(width: 10),
                 _buildStatCard("Daily Energy", dailyKcal.round().toString() + " kcal", Icons.local_fire_department_outlined, Colors.orange),
               ],
             ),

             const SizedBox(height: 16),

             Container(
               width: double.infinity,
               padding: const EdgeInsets.all(20),
               decoration: BoxDecoration(
                 color: const Color(0xFF1E293B),
                 borderRadius: BorderRadius.circular(16),
               ),
               child: Column(
                 crossAxisAlignment: CrossAxisAlignment.start,
                 children: [
                   Row(
                     mainAxisAlignment: MainAxisAlignment.spaceBetween,
                     children: [
                       const Row(
                         children: [
                           Icon(Icons.restaurant, color: Colors.tealAccent, size: 16),
                           SizedBox(width: 6),
                           Text(
                             "DAILY FEEDING TARGET",
                             style: TextStyle(color: Colors.tealAccent, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1),
                           ),
                         ],
                       ),
                       if (isAdult)
                         GestureDetector(
                           onTap: () => setState(() => _isHighEnergy = !_isHighEnergy),
                           child: Container(
                             padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                             decoration: BoxDecoration(
                               color: Colors.white12,
                               borderRadius: BorderRadius.circular(20),
                             ),
                             child: Text(
                               _isHighEnergy ? "Active / High Energy" : "Standard Adult",
                               style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                             ),
                           ),
                         ),
                     ],
                   ),
                   const SizedBox(height: 12),
                   Row(
                     crossAxisAlignment: CrossAxisAlignment.baseline,
                     textBaseline: TextBaseline.alphabetic,
                     children: [
                       Text(
                         dailyGrams.toString() + "g",
                         style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.bold),
                       ),
                       const SizedBox(width: 12),
                       Text(
                         "≈ " + cups.toStringAsFixed(1) + " Cups / day",
                         style: const TextStyle(color: Colors.white70, fontSize: 15),
                       ),
                     ],
                   ),
                   const SizedBox(height: 14),
                   const Divider(color: Colors.white12),
                   const SizedBox(height: 8),
                   Row(
                     mainAxisAlignment: MainAxisAlignment.spaceBetween,
                     children: [
                       Text(
                         "Food Density: " + _kcalPerKg.toString() + " kcal/kg",
                         style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                       ),
                       InkWell(
                         onTap: _showEditKcalDialog,
                         child: const Row(
                           children: [
                             Icon(Icons.edit, color: Colors.tealAccent, size: 14),
                             SizedBox(width: 4),
                             Text("Edit kcal", style: TextStyle(color: Colors.tealAccent, fontSize: 12.5, fontWeight: FontWeight.bold)),
                           ],
                         ),
                       ),
                     ],
                   ),
                 ],
               ),
             ),

             const SizedBox(height: 24),

             Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 Text(isAdult ? "Adult Weight Trend" : "Growth Curve", style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                 ElevatedButton.icon(
                   onPressed: _showAddWeightDialog,
                   icon: const Icon(Icons.add, size: 16),
                   label: const Text("Log Weight"),
                   style: ElevatedButton.styleFrom(
                     backgroundColor: Colors.teal,
                     foregroundColor: Colors.white,
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                   ),
                 ),
               ],
             ),
             const SizedBox(height: 12),
             Container(
               height: 220,
               padding: const EdgeInsets.fromLTRB(12, 20, 20, 12),
               decoration: BoxDecoration(
                 color: Colors.white,
                 borderRadius: BorderRadius.circular(16),
                 border: Border.all(color: Colors.grey.shade200),
               ),
               child: spots.length <= 1
                   ? const Center(child: Text("Log at least 2 weights to see your trend line!"))
                   : LineChart(
                       LineChartData(
                         gridData: FlGridData(show: true, drawVerticalLine: false, getDrawingHorizontalLine: (_) => FlLine(color: Colors.grey.shade200, strokeWidth: 1)),
                         titlesData: FlTitlesData(
                           topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                           rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                           bottomTitles: AxisTitles(
                             sideTitles: SideTitles(
                               showTitles: true,
                               interval: 1,
                               getTitlesWidget: (val, meta) {
                                 final idx = val.toInt();
                                 if (idx <= -1 || idx >= logs.length) return const SizedBox();
                                 final d = DateTime.tryParse(logs[idx]['log_date'].toString());
                                 return Padding(
                                   padding: const EdgeInsets.only(top: 6),
                                   child: Text(d != null ? DateFormat('MMM d').format(d) : '', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                 );
                               },
                             ),
                           ),
                           leftTitles: AxisTitles(
                             sideTitles: SideTitles(
                               showTitles: true,
                               reservedSize: 36,
                               getTitlesWidget: (val, meta) => Text(val.toStringAsFixed(1), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                             ),
                           ),
                         ),
                         borderData: FlBorderData(show: false),
                         lineBarsData: [
                           LineChartBarData(
                             spots: spots,
                             isCurved: true,
                             color: Colors.teal,
                             barWidth: 3,
                             dotData: const FlDotData(show: true),
                             belowBarData: BarAreaData(show: true, color: Colors.teal.withOpacity(0.1)),
                           ),
                         ],
                       ),
                     ),
             ),

             const SizedBox(height: 24),

             Text(_dogData['name'] + "'s Lifetime Care Hub", style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
             const SizedBox(height: 10),
             _buildSprint3PreviewTile(
               Icons.document_scanner_outlined,
               "Pet Shop Food & Treat Scanner",
               "Snap any kibble or treat label to check ingredients & exact daily grams",
             ),
             _buildSprint3PreviewTile(
               Icons.chat_bubble_outline,
               "Ask " + _dogData['name'] + "'s AI Advisor",
               "Context-aware health & behavior chat that already knows his full history",
             ),
             _buildSprint3PreviewTile(
               Icons.vaccines_outlined,
               "Health & Vaccine Passport",
               "Track booster due dates, tick/flea preventatives, and vet notes",
             ),

             const SizedBox(height: 24),

             const Text("Weight History", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
             const SizedBox(height: 10),
             if (logs.isEmpty)
               const Text("No weight entries yet.")
             else
               Column(
                 children: logs.reversed.map((log) {
                   final d = DateTime.tryParse(log['log_date'].toString());
                   final formattedDate = d != null ? DateFormat('MMMM dd, yyyy').format(d) : log['log_date'].toString();
                   return Card(
                     margin: const EdgeInsets.only(bottom: 8),
                     elevation: 0,
                     shape: RoundedRectangleBorder(
                       borderRadius: BorderRadius.circular(12),
                       side: BorderSide(color: Colors.grey.shade200),
                     ),
                     child: ListTile(
                       leading: const Icon(Icons.scale_outlined, color: Colors.teal),
                       title: Text(log['weight_kg'].toString() + " kg", style: const TextStyle(fontWeight: FontWeight.bold)),
                       subtitle: Text(formattedDate, style: const TextStyle(fontSize: 12)),
                       trailing: IconButton(
                         icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                         onPressed: () => _deleteLog(log['id']),
                       ),
                     ),
                   );
                 }).toList(),
               ),
           ],
         ),
       ),
     ),
   ),
 );
}
}

