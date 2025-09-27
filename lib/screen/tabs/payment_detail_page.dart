import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PaymentDetailPage extends StatefulWidget {
  final String jobId;
  final String applicationId;
  final String freelancerId;
  final String freelancerName;
  final double amount; // base salary
  final String salaryType;

  const PaymentDetailPage({
    super.key,
    required this.jobId,
    required this.applicationId,
    required this.freelancerId,
    required this.freelancerName,
    required this.amount,
    required this.salaryType,
  });

  @override
  State<PaymentDetailPage> createState() => _PaymentDetailPageState();
}

class _PaymentDetailPageState extends State<PaymentDetailPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _amountController;
  final _quantityController = TextEditingController(); // utk day/hour/month
  String selectedMethod = 'Bank';
  bool isLoading = false;

  final List<String> paymentMethods = ['eWallet', 'Bank', 'Credit', 'Cash'];

  @override
  void initState() {
    super.initState();
    _amountController =
        TextEditingController(text: widget.amount.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _amountController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  void _calculateAmount() {
    final qty = int.tryParse(_quantityController.text);
    if (qty != null && qty > 0) {
      final total = widget.amount * qty;
      setState(() {
        _amountController.text = total.toStringAsFixed(2);
      });
    }
  }

  Future<void> submitPayment() async {
    if (!_formKey.currentState!.validate()) return;

    final enteredAmount = double.tryParse(_amountController.text);
    if (enteredAmount == null || enteredAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    if (enteredAmount < widget.amount) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Minimum payment is RM${widget.amount}')),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      // 1. Add to payments collection
      await FirebaseFirestore.instance.collection('payments').add({
        'jobId': widget.jobId,
        'applicationId': widget.applicationId,
        'payeeId': widget.freelancerId,
        'payerId': FirebaseAuth.instance.currentUser!.uid,
        'amount': enteredAmount,
        'method': selectedMethod,
        'timestamp': Timestamp.now(),
      });

      // 2. Update application payment status
      await FirebaseFirestore.instance
          .collection('applications')
          .doc(widget.applicationId)
          .update({
        'paymentStatus': 'paid',
        'paidAmount': enteredAmount,
        'paymentMethod': selectedMethod,
        'paidAt': Timestamp.now(),
      });

      // 3. Fetch job name
      String jobName = 'the job';
      final jobSnapshot = await FirebaseFirestore.instance
          .collection('jobs')
          .doc(widget.jobId)
          .get();
      if (jobSnapshot.exists) {
        jobName = jobSnapshot.data()?['jobName'] ?? jobName;
      }

      // 4. Send notification with job name
      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': widget.freelancerId,
        'jobId': widget.jobId,
        'applicationId': widget.applicationId,
        'type': 'payment',
        'amount': enteredAmount,
        'method': selectedMethod,
        'message':
        'You have received RM $enteredAmount via $selectedMethod for "$jobName".',
        'timestamp': Timestamp.now(),
        'seen': false,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Payment successful!')),
      );

      Navigator.pop(context, true);
    } catch (e) {
      print("❌ Payment error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('⚠️ Error occurred: $e')),
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5D8CF),
      appBar: AppBar(
        title: Text('Pay: ${widget.freelancerName}'),
        backgroundColor: const Color(0xFFA5B299),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Freelancer: ${widget.freelancerName}',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              if (widget.salaryType.toLowerCase() != 'project')
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Enter ${widget.salaryType} worked:'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _quantityController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                        hintText: 'e.g. 3',
                      ),
                      onChanged: (_) => _calculateAmount(),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              TextFormField(
                controller: _amountController,
                keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount (RM)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter amount';
                  }
                  if (double.tryParse(value) == null) {
                    return 'Enter a valid number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              const Text('Payment Method',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: selectedMethod,
                items: paymentMethods
                    .map((method) => DropdownMenuItem(
                  value: method,
                  child: Text(method),
                ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => selectedMethod = value);
                  }
                },
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: submitPayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFA5B299),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text(
                    'Confirm Payment',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
