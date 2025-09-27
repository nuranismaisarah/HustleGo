// pages/receipt_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ReceiptPage extends StatelessWidget {
  final String paymentId;

  const ReceiptPage({Key? key, required this.paymentId}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Salary Receipt"),
        backgroundColor: const Color(0xFF8F9984),
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance
            .collection('payments')
            .doc(paymentId)
            .get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("Receipt not found."));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final jobTitle = data['jobTitle'] ?? 'Unknown Job';
          final amount = (data['amount'] ?? 0).toDouble();
          final method = data['method'] ?? '—';
          final salaryType = data['salaryType'] ?? '—';
          final note = data['note'] ?? '—';
          final ts = (data['timestamp'] as Timestamp?)?.toDate();
          final dateStr = ts != null
              ? DateFormat('dd MMM yyyy, HH:mm').format(ts)
              : '—';

          return Padding(
            padding: const EdgeInsets.all(20.0),
            child: Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(jobTitle,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('Amount: RM ${amount.toStringAsFixed(2)}',
                        style: const TextStyle(
                            fontSize: 18,
                            color: Colors.green,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('Payment Method: $method',
                        style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 8),
                    Text('Salary Type: $salaryType',
                        style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 8),
                    Text('Date: $dateStr',
                        style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 16),
                    Text('Note: $note', style: const TextStyle(fontSize: 16)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
