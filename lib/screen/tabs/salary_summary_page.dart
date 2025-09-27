import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'salary_chart.dart'; // chart page asing

class SalarySummaryPage extends StatefulWidget {
  const SalarySummaryPage({super.key});

  @override
  State<SalarySummaryPage> createState() => _SalarySummaryPageState();
}

class _SalarySummaryPageState extends State<SalarySummaryPage> {
  User? currentUser;
  List<Map<String, dynamic>> salaryRecords = [];
  List<Map<String, dynamic>> filteredRecords = [];
  List<Map<String, dynamic>> withdrawals = [];
  bool isLoading = true;
  double totalSalaryAllTime = 0.0;
  double totalSalaryFiltered = 0.0;

  int? selectedMonth;
  int? selectedYear;

  @override
  void initState() {
    super.initState();
    currentUser = FirebaseAuth.instance.currentUser;

    final now = DateTime.now();
    selectedMonth = now.month;
    selectedYear = now.year;

    _loadData();
  }

  Future<void> _loadData() async {
    if (currentUser == null) return;
    setState(() => isLoading = true);

    try {
      // Load salary records
      final snapshot = await FirebaseFirestore.instance
          .collection('payments')
          .where('payeeId', isEqualTo: currentUser!.uid)
          .get();

      salaryRecords = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        String jobName = 'Unknown Job';

        final jobId = data['jobId'];
        if (jobId != null) {
          final jobDoc =
          await FirebaseFirestore.instance.collection('jobs').doc(jobId).get();
          if (jobDoc.exists) jobName = jobDoc['jobName'] ?? 'Unknown Job';
        }

        double amount = 0.0;
        final a = data['amount'];
        if (a is num) amount = a.toDouble();
        else if (a is String) amount = double.tryParse(a) ?? 0.0;

        salaryRecords.add({
          'amount': amount,
          'timestamp': data['timestamp'] ?? Timestamp.now(),
          'jobName': jobName,
        });
      }

      double totalWithdrawnAllTime = withdrawals.fold(0.0, (prev, w) {
        final amt = w['amount'];
        if (amt is num) return prev + amt.toDouble();
        return prev;
      });

      totalSalaryAllTime = salaryRecords.fold(0.0, (prev, record) {
        final amt = record['amount'];
        if (amt is num) return prev + amt.toDouble();
        return prev;
      }) - totalWithdrawnAllTime;


      // Load withdrawals
      final withdrawalSnapshot = await FirebaseFirestore.instance
          .collection('withdrawals')
          .where('userId', isEqualTo: currentUser!.uid)
          .get();

      withdrawals = withdrawalSnapshot.docs.map((doc) {
        final data = doc.data();
        double amount = 0.0;
        final a = data['amount'];
        if (a is num) amount = a.toDouble();
        else if (a is String) amount = double.tryParse(a) ?? 0.0;
        return {
          'amount': amount,
          'timestamp': data['timestamp'] ?? Timestamp.now(),
          'method': data['method'] ?? 'Unknown',
        };
      }).toList();

      _applyFilter();
    } catch (e) {
      print("❌ Error loading salary: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  void _applyFilter() {
    List<Map<String, dynamic>> temp = [];
    double sumFiltered = 0.0;

    for (var record in salaryRecords) {
      final ts = record['timestamp'] as Timestamp?;
      if (ts == null) continue;
      final date = ts.toDate();

      if ((selectedMonth == null || date.month == selectedMonth) &&
          (selectedYear == null || date.year == selectedYear)) {
        temp.add(record);
        final amt = record['amount'];
        if (amt is num) sumFiltered += amt.toDouble();
      }
    }

    double totalWithdrawnFiltered = 0.0;
    for (var w in withdrawals) {
      final ts = w['timestamp'] as Timestamp?;
      if (ts == null) continue;
      final date = ts.toDate();
      if ((selectedMonth == null || date.month == selectedMonth) &&
          (selectedYear == null || date.year == selectedYear)) {
        final amt = w['amount'];
        if (amt is num) totalWithdrawnFiltered += amt.toDouble();
      }
    }

    setState(() {
      filteredRecords = temp;
      totalSalaryFiltered = sumFiltered - totalWithdrawnFiltered; // filtered total
    });
  }

  String formatDate(Timestamp timestamp) =>
      DateFormat('dd MMM yyyy').format(timestamp.toDate());

  void _showWithdrawDialog() {
    final controller = TextEditingController();
    String? selectedMethod;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Withdraw Salary'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Total available: RM ${totalSalaryAllTime.toStringAsFixed(2)}'),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              hint: const Text('Select method'),
              items: ['Bank', 'eWallet'].map((method) {
                return DropdownMenuItem(value: method, child: Text(method));
              }).toList(),
              onChanged: (val) => selectedMethod = val,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Enter amount to withdraw'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8F9984)),
            onPressed: () async {
              double entered = double.tryParse(controller.text) ?? 0;
              if (entered < 50) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Minimum withdrawal is RM50')),
                );
                return;
              }
              if (entered > totalSalaryAllTime) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Cannot withdraw more than total salary')),
                );
                return;
              }
              if (selectedMethod == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please select a withdrawal method')),
                );
                return;
              }

              await FirebaseFirestore.instance.collection('withdrawals').add({
                'userId': currentUser!.uid,
                'amount': entered,
                'method': selectedMethod,
                'timestamp': Timestamp.now(),
              });

              Navigator.pop(context);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('RM ${entered.toStringAsFixed(2)} withdrawn via $selectedMethod'),
                ),
              );

              _loadData();
            },
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
  }

  void _showChartTypeDialog() async {
    String? chartType = await showDialog<String>(
      context: context,
      builder: (context) {
        String selected = "Monthly";
        return StatefulBuilder(
          builder: (context, setStateDialog) => AlertDialog(
            title: const Text("Select Chart Type"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile<String>(
                  title: const Text("Monthly"),
                  value: "Monthly",
                  groupValue: selected,
                  onChanged: (val) => setStateDialog(() => selected = val!),
                ),
                RadioListTile<String>(
                  title: const Text("Yearly"),
                  value: "Yearly",
                  groupValue: selected,
                  onChanged: (val) => setStateDialog(() => selected = val!),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
              ElevatedButton(onPressed: () => Navigator.pop(context, selected), child: const Text("OK")),
            ],
          ),
        );
      },
    );

    if (chartType != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SalaryChartPage(
            salaryRecords: salaryRecords,
            selectedMonth: selectedMonth!,
            selectedYear: selectedYear!,
            isYearly: chartType == "Yearly",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    List<int> years = [DateTime.now().year, DateTime.now().year - 1, DateTime.now().year - 2];

    return Scaffold(
      appBar: AppBar(title: const Text('Salary Summary'), backgroundColor: const Color(0xFF8F9984)),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(color: Color(0xFFE5D8CF)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total Salary (All Time)', style: TextStyle(fontSize: 16)),
                  const SizedBox(height: 8),
                  Text('RM ${totalSalaryAllTime.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButton<int>(
                          value: selectedMonth,
                          hint: const Text('Select Month'),
                          isExpanded: true,
                          items: List.generate(12, (i) => i + 1)
                              .map((m) => DropdownMenuItem(
                            value: m,
                            child: Text(DateFormat.MMMM().format(DateTime(0, m))),
                          ))
                              .toList(),
                          onChanged: (val) => setState(() {
                            selectedMonth = val;
                            _applyFilter();
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButton<int>(
                          value: selectedYear,
                          hint: const Text('Select Year'),
                          isExpanded: true,
                          items: years
                              .map((y) => DropdownMenuItem(value: y, child: Text(y.toString())))
                              .toList(),
                          onChanged: (val) => setState(() {
                            selectedYear = val;
                            _applyFilter();
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8F9984)),
                        onPressed: _showWithdrawDialog,
                        child: const Text('Withdraw'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8F9984), minimumSize: const Size(double.infinity, 48)),
                onPressed: _showChartTypeDialog,
                icon: const Icon(Icons.bar_chart),
                label: const Text("View Salary Chart"),
              ),
            ),
            const SizedBox(height: 12),
            filteredRecords.isEmpty
                ? const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: Text('No salary records found')),
            )
                : ListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              itemCount: filteredRecords.length,
              itemBuilder: (context, index) {
                final record = filteredRecords[index];
                final amount = record['amount'] ?? 0;
                final timestamp = record['timestamp'] as Timestamp?;
                final formattedDate = timestamp != null ? formatDate(timestamp) : 'N/A';
                final jobName = record['jobName'] ?? 'Unknown Job';
                return Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    title: Text('RM ${amount.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Text('Job: $jobName'), Text('Date Paid: $formattedDate')]),
                    leading: const Icon(Icons.payment, color: Color(0xFF8F9984), size: 30),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              alignment: Alignment.centerLeft,
              child: const Text('Past Withdrawals', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            withdrawals.isEmpty
                ? const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('No withdrawals yet'),
            )
                : ListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              itemCount: withdrawals.length,
              itemBuilder: (context, index) {
                final w = withdrawals[index];
                final amount = w['amount'] ?? 0;
                final method = w['method'] ?? 'Unknown';
                final timestamp = w['timestamp'] as Timestamp?;
                final formattedDate = timestamp != null ? formatDate(timestamp) : 'N/A';
                return Card(
                  color: Colors.green[50],
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    title: Text('RM ${amount.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('Method: $method\nDate: $formattedDate'),
                    leading: const Icon(Icons.attach_money, color: Colors.green),
                  ),
                );
              },
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
