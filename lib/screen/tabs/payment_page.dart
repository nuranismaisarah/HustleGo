import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'payment_detail_page.dart';

class PaymentPage extends StatefulWidget {
  final String jobId;
  const PaymentPage({super.key, required this.jobId});

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  bool isLoading = true;
  String? lastError;

  List<Map<String, dynamic>> unpaidFreelancers = [];
  List<Map<String, dynamic>> paidFreelancers = [];

  double salaryPerUnit = 100;
  String salaryType = '/day';

  @override
  void initState() {
    super.initState();
    fetchFreelancers();
  }

  Future<void> fetchFreelancers() async {
    setState(() {
      isLoading = true;
      lastError = null;
    });

    try {
      // Ambil info gaji job
      final jobDoc = await FirebaseFirestore.instance
          .collection('jobs')
          .doc(widget.jobId)
          .get();

      if (!jobDoc.exists) {
        throw Exception("Job not found for id ${widget.jobId}");
      }

      final jobData = jobDoc.data();
      salaryPerUnit =
          double.tryParse(jobData?['salary']?.toString() ?? '') ?? 100;
      salaryType = (jobData?['salaryType'] ?? '/day').toString();

      // Ambil applications yang approved
      final appsSnap = await FirebaseFirestore.instance
          .collection('applications')
          .where('jobId', isEqualTo: widget.jobId)
          .where('status', isEqualTo: 'approved')
          .get();

      final unpaid = <Map<String, dynamic>>[];
      final paid = <Map<String, dynamic>>[];

      for (final doc in appsSnap.docs) {
        final data = doc.data();
        final userId = data['userId'];
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .get();
        final name = userDoc.data()?['fullName'] ?? 'Unknown';

        // kira units kalau ada
        double workedUnits = 1;
        final rawUnits = data['workedUnits'];
        if (rawUnits is num) workedUnits = rawUnits.toDouble();
        if (rawUnits is String) workedUnits = double.tryParse(rawUnits) ?? 1;

        final paymentStatus =
        (data['paymentStatus'] ?? 'unpaid').toString().toLowerCase();

// kalau dah ada paidAmount (dari PaymentDetailPage), guna itu
        final paidAmount = (data['paidAmount'] is num)
            ? (data['paidAmount'] as num).toDouble()
            : null;

        final freelancer = {
          'applicationId': doc.id,
          'userId': userId,
          'name': name,
          'amount': paymentStatus == 'paid'
              ? (paidAmount ?? salaryPerUnit * workedUnits) // tunjuk amount sebenar dibayar
              : salaryPerUnit * workedUnits, // kalau belum bayar, tunjuk expected
          'workedUnits': workedUnits,
        };


        if (paymentStatus == 'paid') {
          paid.add(freelancer);
        } else {
          unpaid.add(freelancer);
        }
      }

      setState(() {
        unpaidFreelancers = unpaid;
        paidFreelancers = paid;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        lastError = e.toString();
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        title: const Text('Manage Payments'),
        backgroundColor: const Color(0xFFA5B299),
        actions: [
          IconButton(
            onPressed: fetchFreelancers,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : lastError != null
          ? Center(child: Text("Error: $lastError"))
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Unpaid Section
          const Text(
            'Unpaid Freelancers',
            style:
            TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (unpaidFreelancers.isEmpty)
            const Text("No unpaid freelancers."),
          ...unpaidFreelancers.map(
                (f) => Card(
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: ListTile(
                title: Text(f['name']),
                subtitle: Text(
                  'Worked: ${f['workedUnits']} $salaryType\nTotal: RM ${f['amount'].toStringAsFixed(2)}',
                ),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue),
                  child: const Text('Pay'),
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PaymentDetailPage(
                          jobId: widget.jobId,
                          applicationId: f['applicationId'],
                          freelancerId: f['userId'],
                          freelancerName: f['name'],
                          amount: (f['amount'] as num).toDouble(),
                          salaryType: salaryType,
                        ),
                      ),
                    );
                    if (result == true) {
                      fetchFreelancers();
                    }
                  },
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Paid Section
          const Text(
            'Paid Freelancers',
            style:
            TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (paidFreelancers.isEmpty)
            const Text("No paid freelancers yet."),
          ...paidFreelancers.map(
                (f) => Card(
              color: Colors.green[50],
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: ListTile(
                leading: const Icon(Icons.check_circle,
                    color: Colors.green),
                title: Text(f['name']),
                subtitle: Text(
                    'Paid: RM ${(f['amount'] as num).toDouble().toStringAsFixed(2)}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
