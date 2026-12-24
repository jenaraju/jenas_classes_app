import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class FeesScreen extends StatefulWidget {
  const FeesScreen({super.key});

  @override
  State<FeesScreen> createState() => _FeesScreenState();
}

class _FeesScreenState extends State<FeesScreen> {
  List allFees = [];
  List allPayments = [];
  List allNotificationLogs = [];
  List filteredFees = [];
  Map<int, String> studentMobileMap = {}; // student_id -> guardian_mobile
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
    final studentsUrl = Uri.parse('http://localhost:8000/api/students/');
    final logsUrl = Uri.parse('http://localhost:8000/api/notification-logs/');

    final reportRes = await http.get(reportUrl);
    final paymentsRes = await http.get(paymentsUrl);
    final studentsRes = await http.get(studentsUrl);
    final logsRes = await http.get(logsUrl);

    if (reportRes.statusCode == 200 && paymentsRes.statusCode == 200) {
      final Map<int, String> mobiles = {};
      if (studentsRes.statusCode == 200) {
        final List studentsData = jsonDecode(studentsRes.body);
        for (var s in studentsData) {
          final int id = s['student_id'] ?? s['id'];
          mobiles[id] = (s['guardian_mobile'] ?? '').toString().trim();
        }
      }

      setState(() {
        allFees = jsonDecode(reportRes.body);
        allPayments = jsonDecode(paymentsRes.body);
        allNotificationLogs = logsRes.statusCode == 200 ? jsonDecode(logsRes.body) : [];
        studentMobileMap = mobiles;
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

  // Converts "December 2026" -> "FEE_DUE_2026_12" to match Django's notification_type
  String _monthNameToCycleTag(String monthName) {
    const months = {
      'January': '01', 'February': '02', 'March': '03', 'April': '04',
      'May': '05', 'June': '06', 'July': '07', 'August': '08',
      'September': '09', 'October': '10', 'November': '11', 'December': '12',
    };
    final parts = monthName.split(' ');
    if (parts.length == 2 && months.containsKey(parts[0])) {
      return 'FEE_DUE_${parts[1]}_${months[parts[0]]}';
    }
    return 'FEE_DUE_GENERAL';
  }

  bool _isReminderAlreadySent(int studentId, String monthName) {
    final cycleTag = _monthNameToCycleTag(monthName);
    return allNotificationLogs.any(
      (log) =>
          log['student'] == studentId &&
          log['notification_type'] == cycleTag &&
          log['delivery_status'] == 'Sent',
    );
  }

  Future<void> _recordNotificationSent({
    required int studentId,
    required String monthName,
    required String channel, // 'WhatsApp' or 'SMS'
    required String mobile10,
    required String message,
  }) async {
    final cycleTag = _monthNameToCycleTag(monthName);
    final nowIso = DateTime.now().toUtc().toIso8601String();

    final existing = allNotificationLogs.where(
      (log) => log['student'] == studentId && log['notification_type'] == cycleTag,
    ).toList();

    final http.Response res;
    if (existing.isNotEmpty) {
      final int notifId = existing.first['notification_id'];
      res = await http.patch(
        Uri.parse('http://localhost:8000/api/notification-logs/$notifId/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'channel': channel,
          'recipient_number': mobile10,
          'message': message,
          'delivery_status': 'Sent',
          'sent_at': nowIso,
        }),
      );
    } else {
      res = await http.post(
        Uri.parse('http://localhost:8000/api/notification-logs/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'student': studentId,
          'notification_type': cycleTag,
          'channel': channel,
          'recipient_number': mobile10,
          'message': message,
          'delivery_status': 'Sent',
          'sent_at': nowIso,
        }),
      );
    }

    if (res.statusCode == 200 || res.statusCode == 201) {
      fetchFeeReport(); // Refresh so icon turns grey/Sent immediately
    }
  }

  String _buildReminderMessage(Map fee) {
    final String studentName = fee['student_name'] ?? 'Student';
    final String monthName = fee['month_name'] ?? '';
    final String pending = fee['outstanding'] ?? fee['fee_due'] ?? '0';
    return "Dear Parent, gentle reminder from Jena's Classes: Tuition fee of Rs.$pending for $studentName ($monthName) is pending. Kindly clear at your earliest convenience. Thank you!";
  }

  String? _getClean10DigitMobile(int studentId) {
    String raw = (studentMobileMap[studentId] ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (raw.length == 12 && raw.startsWith('91')) {
      raw = raw.substring(2);
    }
    if (raw.length < 10) return null;
    return raw.substring(raw.length - 10);
  }

  Future<void> sendWhatsAppReminder(Map fee) async {
    final int studentId = fee['student_id'];
    final String? mobile10 = _getClean10DigitMobile(studentId);
    if (mobile10 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No valid 10-digit parent mobile number saved!')),
      );
      return;
    }

    final String message = _buildReminderMessage(fee);
    final Uri whatsappUrl = Uri.https(
      'wa.me',
      '/91$mobile10',
      {'text': message},
    );

    await _recordNotificationSent(
      studentId: studentId,
      monthName: fee['month_name'] ?? '',
      channel: 'WhatsApp',
      mobile10: mobile10,
      message: message,
    );

    if (!await launchUrl(whatsappUrl, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open WhatsApp.')),
        );
      }
    }
  }

  Future<void> sendSmsReminder(Map fee) async {
    final int studentId = fee['student_id'];
    final String? mobile10 = _getClean10DigitMobile(studentId);
    if (mobile10 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No valid 10-digit parent mobile number saved!')),
      );
      return;
    }

    final String message = _buildReminderMessage(fee);
    final Uri smsUrl = Uri(
      scheme: 'sms',
      path: '+91$mobile10',
      queryParameters: <String, String>{'body': message},
    );

    await _recordNotificationSent(
      studentId: studentId,
      monthName: fee['month_name'] ?? '',
      channel: 'SMS',
      mobile10: mobile10,
      message: message,
    );

    if (!await launchUrl(smsUrl)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('SMS app is supported on Android / linked phones.')),
        );
      }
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
children: ['All', 'UNPAID', 'PARTIAL', 'PAID'].map((status) {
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
final alreadySent = _isReminderAlreadySent(
fee['student_id'],
fee['month_name'] ?? '',
);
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
'Due: ₹${fee['fee_due']}  |  Paid: ₹${fee['total_received']}  |  Pending: ₹${fee['outstanding']}${alreadySent ? '  •  Reminder Sent ✓' : ''}',
),
trailing: Row(
mainAxisSize: MainAxisSize.min,
children: [
if (!isPaid) ...[
                             IconButton(
                               icon: FaIcon(
                                 FontAwesomeIcons.whatsapp,
                                 color: alreadySent
                                     ? Colors.grey
                                     : const Color(0xFF25D366),
                                 size: 24,
                               ),
                               tooltip: alreadySent
                                   ? 'WhatsApp Sent (Tap to resend)'
                                   : 'Send WhatsApp Reminder',
                               onPressed: () => sendWhatsAppReminder(fee),
                             ),                             const SizedBox(width: 6),
                             IconButton(
                               icon: Icon(
                                 Icons.sms,
                                 color: alreadySent ? Colors.grey : Colors.blue,
                               ),
                               tooltip: alreadySent
                                   ? 'SMS Sent (Tap to resend)'
                                   : 'Send SMS Reminder',
                               onPressed: () => sendSmsReminder(fee),
                             ),
                           ],
                           Chip(
label: Text(
fee['monthly_status'] ?? '',
style: TextStyle(
color: isPaid
? Colors.green[900]
: Colors.red[900],
fontWeight: FontWeight.bold,
),
),
backgroundColor:
isPaid ? Colors.green[100] : Colors.red[100],
),
],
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
