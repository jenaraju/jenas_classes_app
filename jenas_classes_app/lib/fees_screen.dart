import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class FeesScreen extends StatefulWidget {
  const FeesScreen({super.key});

  @override
  State<FeesScreen> createState() => _FeesScreenState();
}

class _FeesScreenState extends State<FeesScreen> {
  List allFees = [];
  List allPayments = [];
  List filteredFees = [];
  bool isLoading = false;
  String searchQuery = '';
  String statusFilter = 'All';

  @override
  void initState() {
    super.initState();
    fetchFeeReport();
  }

  Future<void> fetchFeeReport() async {
    setState(() {
      isLoading = true;
    });

    final reportUrl = Uri.parse('http://localhost:8000/api/student-fee-report/');
    final paymentsUrl = Uri.parse('http://localhost:8000/api/fee-payments/');

    final reportRes = await http.get(reportUrl);
    final paymentsRes = await http.get(paymentsUrl);

    if (reportRes.statusCode == 200 && paymentsRes.statusCode == 200) {
      setState(() {
        allFees = jsonDecode(reportRes.body);
        allPayments = jsonDecode(paymentsRes.body);
        isLoading = false;
      });
      applyFilters();
    } else {
      setState(() {
        isLoading = false;
      });
      debugPrint('Error fetching fees: ${reportRes.statusCode}');
    }
  }

  String monthNameToDate(String monthName) {
    const months = {
      'January': '01', 'February': '02', 'March': '03', 'April': '04',
      'May': '05', 'June': '06', 'July': '07', 'August': '08',
      'September': '09', 'October': '10', 'November': '11', 'December': '12',
    };
    final parts = monthName.split(' ');
    if (parts.length == 2 && months.containsKey(parts[0])) {
      return '${parts[1]}-${months[parts[0]]}-01';
    }
    return '2026-06-01';
  }

  Future<void> saveFeePayment({
    required int studentId,
    required String monthName,
    required String feeDue,
    required String amountPaid,
  }) async {
    final feeMonthDate = monthNameToDate(monthName);
    final today = DateTime.now().toString().split(' ')[0];
    final double paid = double.tryParse(amountPaid) ?? 0.0;
    final double due = double.tryParse(feeDue) ?? 0.0;
    final String status =
        paid >= due && paid > 0 ? 'PAID' : (paid > 0 ? 'PARTIAL' : 'UNPAID');

    final existing = allPayments
        .where(
          (p) => p['student'] == studentId && p['fee_month'] == feeMonthDate,
        )
        .toList();

    final bodyData = jsonEncode({
      'student': studentId,
      'academic_year': '26-27',
      'fee_month': feeMonthDate,
      'fee_due': feeDue,
      'amount': amountPaid,
      'payment_status': status,
      'payment_date': paid > 0 ? today : null,
    });

    final http.Response response;
    if (existing.isNotEmpty) {
      final paymentId = existing.first['payment_id'];
      response = await http.patch(
        Uri.parse('http://localhost:8000/api/fee-payments/$paymentId/'),
        headers: {'Content-Type': 'application/json'},
        body: bodyData,
      );
    } else {
      response = await http.post(
        Uri.parse('http://localhost:8000/api/fee-payments/'),
        headers: {'Content-Type': 'application/json'},
        body: bodyData,
      );
    }

    if (response.statusCode == 200 || response.statusCode == 201) {
      fetchFeeReport();
    } else {
      debugPrint('Fee save failed: ${response.body}');
    }
  }
  Future<void> deleteFeePayment({
    required int studentId,
    required String monthName,
  }) async {
    final feeMonthDate = monthNameToDate(monthName);
    final existing = allPayments
        .where(
          (p) => p['student'] == studentId && p['fee_month'] == feeMonthDate,
        )
        .toList();

    if (existing.isNotEmpty) {
      final paymentId = existing.first['payment_id'];
      final response = await http.delete(
        Uri.parse('http://localhost:8000/api/fee-payments/$paymentId/'),
      );

      if (response.statusCode == 204 || response.statusCode == 200) {
        fetchFeeReport();
      } else {
        debugPrint('Delete failed: ${response.body}');
      }
    }
  }

  void showCollectFeeDialog(Map fee) {
    final bool hasPayment = fee['monthly_status'] != 'UNPAID';
    final amountController = TextEditingController(
      text: hasPayment
          ? fee['total_received'].toString()
          : fee['fee_due'].toString(),
    );

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('${fee['student_name']} — ${fee['month_name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Monthly Fee Due: ₹${fee['fee_due']}'),
              Text('Currently Paid: ₹${fee['total_received']}'),
              const SizedBox(height: 12),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Edit / Enter Amount Received (₹)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            if (hasPayment)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.orange),
                onPressed: () {
                  saveFeePayment(
                    studentId: fee['student_id'],
                    monthName: fee['month_name'],
                    feeDue: fee['fee_due'].toString(),
                    amountPaid: '0.00',
                  );
                  Navigator.pop(context);
                },
                child: const Text('Undo (Unpaid)'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                saveFeePayment(
                  studentId: fee['student_id'],
                  monthName: fee['month_name'],
                  feeDue: fee['fee_due'].toString(),
                  amountPaid: amountController.text,
                );
                Navigator.pop(context);
              },
              child: Text(hasPayment ? 'Update' : 'Save Payment'),
            ),
          ],
        );
      },
    );
  }

  void applyFilters() {
    setState(() {
      filteredFees = allFees.where((item) {
        final name = (item['student_name'] ?? '').toString().toLowerCase();
        final month = (item['month_name'] ?? '').toString().toLowerCase();
        final status = (item['monthly_status'] ?? '').toString().toUpperCase();

        final matchesSearch = name.contains(searchQuery.toLowerCase()) ||
            month.contains(searchQuery.toLowerCase());

        final matchesStatus =
            statusFilter == 'All' || status == statusFilter;

        return matchesSearch && matchesStatus;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Fee Report (${filteredFees.length})'),
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    onChanged: (value) {
                      searchQuery = value;
                      applyFilters();
                    },
                    decoration: const InputDecoration(
                      labelText:
                          'Search Student Name or Month (e.g. June 2026)...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: ['All', 'UNPAID','PARTIAL','PAID'].map((status) {
                    final isSelected = statusFilter == status;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: ChoiceChip(
                        label: Text(status),
                        selected: isSelected,
                        selectedColor: Colors.deepOrange,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                        onSelected: (_) {
                          statusFilter = status;
                          applyFilters();
                        },
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: filteredFees.length,
                    itemBuilder: (context, index) {
                      final fee = filteredFees[index];
                      final isPaid = fee['monthly_status'] == 'PAID';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          onTap: () => showCollectFeeDialog(fee),
                          leading: CircleAvatar(
                            backgroundColor:
                                isPaid ? Colors.green : Colors.deepOrange,
                            child: Icon(
                              isPaid ? Icons.check : Icons.currency_rupee,
                              color: Colors.white,
                            ),
                          ),
                          title: Text(
                            '${fee['student_name']} — ${fee['month_name']}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Due: ₹${fee['fee_due']}  |  Paid: ₹${fee['total_received']}  |  Pending: ₹${fee['outstanding']}',
                          ),
                          trailing: Chip(
                            label: Text(
                              fee['monthly_status'] ?? '',
                              style: TextStyle(
                                color: isPaid
                                ? Colors.green[900]: Colors.red[900],fontWeight: FontWeight.bold,
                              ),
                            ),
                            backgroundColor:isPaid ? Colors.green[100] : Colors.red[100],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          }
        }