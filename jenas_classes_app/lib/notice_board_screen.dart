import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class NoticeThemeConfig {
  final String key;
  final String label;
  final IconData icon;
  final MaterialColor color;
  final String imageUrl;
  final String defaultMessage;

  const NoticeThemeConfig({
    required this.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.imageUrl,
    required this.defaultMessage,
  });
}

const List<NoticeThemeConfig> noticeThemes = [
  NoticeThemeConfig(
    key: 'FESTIVAL',
    label: 'Festival Holiday',
    icon: Icons.celebration,
    color: Colors.deepOrange,
    imageUrl:
        'https://unsplash.com',
    defaultMessage:
        'Warm greetings from Jena\'s Classes! Tuition will remain closed on account of the festival holiday. Regular classes resume the next day.',
  ),
  NoticeThemeConfig(
    key: 'RAIN',
    label: 'Heavy Rain',
    icon: Icons.thunderstorm,
    color: Colors.blueGrey,
    imageUrl:
        'https://unsplash.com',
    defaultMessage:
        'Mumbai Monsoon Alert: Due to heavy rain and waterlogging, today\'s classes are closed for students\' safety.',
  ),
  NoticeThemeConfig(
    key: 'TRAFFIC',
    label: 'Traffic Stuck',
    icon: Icons.traffic,
    color: Colors.red,
    imageUrl:
        'https://unsplash.com',
    defaultMessage:
        'Traffic Update: Due to heavy traffic congestion, today\'s batch timing is delayed by 30 minutes. Please plan accordingly.',
  ),
  NoticeThemeConfig(
    key: 'HEALTH',
    label: 'Health / Doctor',
    icon: Icons.medical_services,
    color: Colors.teal,
    imageUrl:
        'https://unsplash.com',
    defaultMessage:
        'Important Notice: Today\'s classes are cancelled due to teacher\'s sudden health / doctor visit. Inconvenience is regretted.',
  ),
  NoticeThemeConfig(
    key: 'FAMILY',
    label: 'Family Function',
    icon: Icons.family_restroom,
    color: Colors.purple,
    imageUrl:
        'https://unsplash.com',
    defaultMessage:
        'Schedule Notice: Tuition will remain closed due to an urgent family function. Regular classes will resume the next day.',
  ),
  NoticeThemeConfig(
    key: 'EXAM',
    label: 'Sunday Test / Extra',
    icon: Icons.menu_book,
    color: Colors.indigo,
    imageUrl:
        'https://unsplash.com',
    defaultMessage:
        'Academic Alert: Special Revision / Unit Test is scheduled this Sunday at 10:00 AM. Attendance is compulsory for all students.',
  ),
  NoticeThemeConfig(
    key: 'CUSTOM',
    label: 'Custom Message',
    icon: Icons.edit_note,
    color: Colors.amber,
    imageUrl:
        'https://unsplash.com',
    defaultMessage: '',
  ),
];

NoticeThemeConfig getThemeByKey(String key) {
  return noticeThemes.firstWhere(
    (t) => t.key == key.toUpperCase(),
    orElse: () => noticeThemes[0],
  );
}

class WhatsAppLogoBadge extends StatelessWidget {
  final double size;
  const WhatsAppLogoBadge({super.key, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: Color(0xFF25D366),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.phone_in_talk, color: Colors.white, size: size * 0.65),
    );
  }
}

class SmsLogoBadge extends StatelessWidget {
  final double size;
  const SmsLogoBadge({super.key, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: Color(0xFF1976D2),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.sms, color: Colors.white, size: size * 0.62),
    );
  }
}

class NoticeBoardScreen extends StatefulWidget {
  const NoticeBoardScreen({super.key});

  @override
  State<NoticeBoardScreen> createState() => _NoticeBoardScreenState();
}

class _NoticeBoardScreenState extends State<NoticeBoardScreen> {
  List notices = [];
  List readReceipts = [];
  List students = [];
  List teachers = [];
  Map<int, String> parentMobileByStudentId = {};

  bool isLoading = true;
  bool isPosting = false;

  String selectedThemeKey = 'FESTIVAL';
  String selectedBatch = 'All Batches';
  String selectedDate = DateTime.now()
      .add(const Duration(days: 1))
      .toString()
      .split(' ')[0];
  bool addSundayCoverNote = false;

  final TextEditingController messageCtrl = TextEditingController();
  final TextEditingController customImageCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    messageCtrl.text = noticeThemes[0].defaultMessage;
    loadNoticeBoardData();
  }

  Future<void> loadNoticeBoardData() async {
    setState(() => isLoading = true);
    try {
      final logRes = await http
          .get(Uri.parse('http://localhost:8000/api/notification-logs/'));
      final stuRes =
          await http.get(Uri.parse('http://localhost:8000/api/students/'));
      final usrRes =
          await http.get(Uri.parse('http://localhost:8000/api/admin-users/'));
      final parRes =
          await http.get(Uri.parse('http://localhost:8000/api/parents/'));
      final psRes =
          await http.get(Uri.parse('http://localhost:8000/api/parent-students/'));

      if (logRes.statusCode == 200) {
        final List allLogs = jsonDecode(logRes.body);
        final inAppNotices = allLogs
            .where((n) => (n['channel'] ?? '').toString() == 'In-App')
            .toList()
            .reversed
            .toList();
        final receipts = allLogs
            .where((n) => (n['channel'] ?? '').toString() == 'AppRead')
            .toList();

        List stuList = [];
        if (stuRes.statusCode == 200) {
          stuList = jsonDecode(stuRes.body);
        }
        List teacherList = [];
        if (usrRes.statusCode == 200) {
          final List uList = jsonDecode(usrRes.body);
          teacherList = uList
              .where((u) =>
                  (u['role'] ?? '').toString().toLowerCase() == 'teacher')
              .toList();
        }

        final Map<int, String> parentIdToPhone = {};
        if (parRes.statusCode == 200) {
          for (var p in jsonDecode(parRes.body)) {
            parentIdToPhone[p['parent_id']] =
                (p['mobile_number'] ?? '').toString();
          }
        }
        final Map<int, String> stuIdToParentPhone = {};
        if (psRes.statusCode == 200) {
          for (var link in jsonDecode(psRes.body)) {
            final int sId = link['student'];
            final int pId = link['parent'];
            if (parentIdToPhone.containsKey(pId)) {
              stuIdToParentPhone[sId] = parentIdToPhone[pId]!;
            }
          }
        }

        setState(() {
          notices = inAppNotices;
          readReceipts = receipts;
          students = stuList;
          teachers = teacherList;
          parentMobileByStudentId = stuIdToParentPhone;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('Notice board load error: $e');
      setState(() => isLoading = false);
    }
  }

  String _getStudentPhone(Map st) {
    final String direct = (st['guardian_mobile'] ?? '').toString().trim();
    if (direct.isNotEmpty) {
      return direct.replaceAll(RegExp(r'[^0-9]'), '');
    }
    final int sId = st['student_id'] ?? 0;
    final String linked = parentMobileByStudentId[sId] ?? '';
    return linked.replaceAll(RegExp(r'[^0-9]'), '');
  }

  Future<void> publishNotice() async {
    String finalMsg = messageCtrl.text.trim();
    if (finalMsg.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a notice message first.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (addSundayCoverNote &&
        !finalMsg.contains('covered this Sunday')) {
      finalMsg = '$finalMsg (Missed class will be covered this Sunday.)';
    }

    final String customImg = customImageCtrl.text.trim();
    final String packedMessage = customImg.isNotEmpty
        ? '[$selectedDate] $finalMsg ||IMG:$customImg'
        : '[$selectedDate] $finalMsg';

    setState(() => isPosting = true);
    try {
      final res = await http.post(
        Uri.parse('http://localhost:8000/api/notification-logs/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'notification_type': selectedThemeKey,
          'channel': 'In-App',
          'recipient_number': selectedBatch,
          'message': packedMessage,
          'delivery_status': 'Active',
          'created_at': DateTime.now().toIso8601String(),
        }),
      );

      if (res.statusCode == 201) {
        SystemSound.play(SystemSoundType.alert);
        await loadNoticeBoardData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Notice Published! All Teachers & Parents will get a popup + alert tone until they click OK.'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Publish notice error: $e');
    }
    setState(() => isPosting = false);
}
Future toggleArchive(Map notice) async {
final int id = notice['notification_id'];
final bool isActive =
(notice['delivery_status'] ?? 'Active').toString() == 'Active';
await http.patch(
Uri.parse('http://localhost:8000/api/notification-logs/$id/'),
headers: {'Content-Type': 'application/json'},
body: jsonEncode({'delivery_status': isActive ? 'Archived' : 'Active'}),
);
await loadNoticeBoardData();
}
Future deleteNotice(int id) async {
await http.delete(
Uri.parse('http://localhost:8000/api/notification-logs/$id/'),
);
await loadNoticeBoardData();
}
String _cleanDisplayMessage(String raw) {
return raw.split('||IMG:').first.trim();
}
String _extractImageUrl(String raw, String themeKey) {
if (raw.contains('||IMG:')) {
final custom = raw.split('||IMG:').last.trim();
if (custom.isNotEmpty) return custom;
}
return getThemeByKey(themeKey).imageUrl;
}
  Future<void> _broadcastNoticeDialog(Map notice, bool isWhatsApp) async {
    final String cleanText =
        "Jena's Classes Notice: ${_cleanDisplayMessage((notice['message'] ?? '').toString())}";
    final String targetBatch =
        (notice['recipient_number'] ?? 'All Batches').toString();

    final matchingStudents = students.where((s) {
      if (targetBatch == 'All Batches') return true;
      final b = (s['batch_time'] ?? '').toString().toLowerCase();
      return b.contains(targetBatch.toLowerCase());
    }).toList();

    final Set<int> tickedIds = {};
    String searchQuery = '';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final filteredStudents = matchingStudents.where((st) {
            if (searchQuery.isEmpty) return true;
            final name = (st['student_name'] ?? '').toString().toLowerCase();
            final std =
                (st['student_standard'] ?? '').toString().toLowerCase();
            final phone = _getStudentPhone(st);
            return name.contains(searchQuery) ||
                std.contains(searchQuery) ||
                phone.contains(searchQuery);
          }).toList();

          final bool allFilteredTicked = filteredStudents.isNotEmpty &&
              filteredStudents
                  .every((st) => tickedIds.contains(st['student_id']));

          return AlertDialog(
            title: Row(
              children: [
                isWhatsApp
                    ? const WhatsAppLogoBadge(size: 24)
                    : const SmsLogoBadge(size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(isWhatsApp
                      ? 'Send Notice on WhatsApp ($targetBatch)'
                      : 'Send Notice via SMS ($targetBatch)'),
                ),
              ],
            ),
            content: SizedBox(
              width: 500,
              height: 440,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child:
                        Text(cleanText, style: const TextStyle(fontSize: 12.5)),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search student name, standard, or mobile...',
                      prefixIcon: Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => setDialogState(
                        () => searchQuery = val.trim().toLowerCase()),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Checkbox(
                            value: allFilteredTicked,
                            onChanged: (val) {
                              setDialogState(() {
                                if (val == true) {
                                  for (var st in filteredStudents) {
                                    tickedIds.add(st['student_id']);
                                  }
                                } else {
                                  for (var st in filteredStudents) {
                                    tickedIds.remove(st['student_id']);
                                  }
                                }
                              });
                            },
                          ),
                          Text(
                            'Ticked: ${tickedIds.length} / ${matchingStudents.length}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Copy Message'),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: cleanText));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Notice copied to clipboard!'),
                                backgroundColor: Colors.green),
                          );
                        },
                      ),
                    ],
                  ),
                  const Divider(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filteredStudents.length,
                      itemBuilder: (c, idx) {
                        final st = filteredStudents[idx];
                        final int sId = st['student_id'] ?? idx;
                        final String sName =
                            (st['student_name'] ?? 'Student').toString();
                        final String std =
                            (st['student_standard'] ?? '').toString();
                        final String phone = _getStudentPhone(st);
                        final bool isTicked = tickedIds.contains(sId);

                        return CheckboxListTile(
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: isTicked,
                          onChanged: (val) {
                            setDialogState(() {
                              if (val == true) {
                                tickedIds.add(sId);
                              } else {
                                tickedIds.remove(sId);
                              }
                            });
                          },
                          title: Text('$sName (Std $std)',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                              phone.isEmpty ? 'No mobile saved' : '+91 $phone'),
                          secondary: ElevatedButton.icon(
                            icon: isWhatsApp
                                ? const WhatsAppLogoBadge(size: 16)
                                : const SmsLogoBadge(size: 16),
                            label: Text(isWhatsApp ? 'WhatsApp' : 'SMS'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isWhatsApp
                                  ? const Color(0xFF128C7E)
                                  : const Color(0xFF1565C0),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: phone.isEmpty
                                ? null
                                : () async {
                                    setDialogState(() => tickedIds.add(sId));
                                   final String last10 =
                              phone.length >= 10 ? phone.substring(phone.length - 10) : phone;
                              final String fullPhone = '91$last10';
                                    final encoded =
                                        Uri.encodeComponent(cleanText);
                                    final Uri uri = isWhatsApp
                                            ? Uri.https('wa.me', '/$fullPhone', {'text': cleanText})                              
                                        : Uri.parse('sms:$phone?body=$encoded');
                                    await launchUrl(uri,
                                        mode: LaunchMode.externalApplication);
                                  },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }
@override
Widget build(BuildContext context) {
final activeTheme = getThemeByKey(selectedThemeKey);
return Scaffold(
backgroundColor: const Color(0xFFF4F6FA),
appBar: AppBar(
title: const Text("Holiday & Notice Board — Jena's Classes"),
backgroundColor: Colors.indigo,
foregroundColor: Colors.white,
),
body: Padding(
padding: const EdgeInsets.all(14),
child: Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
// LEFT PANEL: CREATE VISUAL NOTICE
Expanded(
flex: 5,
child: Card(
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(14)),
child: SingleChildScrollView(
padding: const EdgeInsets.all(16),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
const Row(
children: [
Icon(Icons.campaign, color: Colors.indigo, size: 24),
SizedBox(width: 8),
Text(
'CREATE VISUAL HOLIDAY / NOTICE',
style: TextStyle(
fontWeight: FontWeight.bold, fontSize: 15),
),
],
),
const Divider(height: 18),
const Text('1. Pick Occasion / Category (Auto-Image):',
style: TextStyle(
fontWeight: FontWeight.bold, fontSize: 12.5)),
const SizedBox(height: 8),
Wrap(
spacing: 6,
runSpacing: 6,
children: noticeThemes.map((t) {
final bool sel = selectedThemeKey == t.key;
return ChoiceChip(
avatar: Icon(t.icon,
size: 16,
color: sel ? Colors.white : t.color.shade700),
label: Text(t.label),
selected: sel,
selectedColor: t.color.shade700,
labelStyle: TextStyle(
color: sel ? Colors.white : Colors.black87,
fontWeight: FontWeight.bold,
fontSize: 12,
),
onSelected: (val) {
setState(() {
selectedThemeKey = t.key;
messageCtrl.text = t.defaultMessage;
});
},
);
}).toList(),
),
const SizedBox(height: 12),
// LIVE PREVIEW CARD
ClipRRect(
borderRadius: BorderRadius.circular(12),
child: Stack(
children: [
Image.network(
customImageCtrl.text.trim().isNotEmpty
? customImageCtrl.text.trim()
: activeTheme.imageUrl,
height: 120,
width: double.infinity,
fit: BoxFit.cover,
errorBuilder: (ctx, err, stack) => Container(
height: 120,
width: double.infinity,
decoration: BoxDecoration(
gradient: LinearGradient(
colors: [
activeTheme.color.shade800,
activeTheme.color.shade500
],
),
),
child: Icon(activeTheme.icon,
color: Colors.white, size: 48),
),
),
Container(
height: 120,
width: double.infinity,
padding: const EdgeInsets.all(12),
decoration: BoxDecoration(
gradient: LinearGradient(
begin: Alignment.bottomCenter,
end: Alignment.topCenter,
colors: [
Colors.black.withOpacity(0.75),
Colors.transparent,
],
),
),
alignment: Alignment.bottomLeft,
child: Row(
children: [
Icon(activeTheme.icon,
color: Colors.amber, size: 22),
const SizedBox(width: 8),
Text(
'${activeTheme.label.toUpperCase()} • $selectedDate',
style: const TextStyle(
color: Colors.white,
fontWeight: FontWeight.bold,
fontSize: 13.5,
),
),
],
),
),
],
),
),
const SizedBox(height: 12),
Row(
children: [
Expanded(
child: OutlinedButton.icon(
icon: const Icon(Icons.calendar_today, size: 16),
label: Text('Date: $selectedDate'),
onPressed: () async {
final picked = await showDatePicker(
context: context,
initialDate: DateTime.tryParse(selectedDate) ??
DateTime.now(),
firstDate: DateTime(2024),
lastDate: DateTime(2035),
);
if (picked != null) {
setState(() => selectedDate =
picked.toString().split(' ')[0]);
}
},
),
),
const SizedBox(width: 10),
Expanded(
child: DropdownButtonFormField(
value: selectedBatch,
decoration: const InputDecoration(
labelText: 'Target Batch',
isDense: true,
border: OutlineInputBorder(),
),
items: [
'All Batches',
'Morning',
'Afternoon',
'Evening'
]
.map((b) => DropdownMenuItem(
value: b, child: Text(b)))
.toList(),
onChanged: (v) =>
setState(() => selectedBatch = v!),
),
),
],
),
const SizedBox(height: 10),
TextField(
controller: messageCtrl,
maxLines: 3,
decoration: const InputDecoration(
labelText:
'Notice Message (Editable — Type Custom Here)',
border: OutlineInputBorder(),
),
),
const SizedBox(height: 8),
TextField(
controller: customImageCtrl,
onChanged: (v) => setState(() {}),
decoration: const InputDecoration(
labelText:
'Optional: Custom Festival Photo URL (Paste image link to preview above)',
isDense: true,
border: OutlineInputBorder(),
),
),
CheckboxListTile(
contentPadding: EdgeInsets.zero,
dense: true,
value: addSundayCoverNote,
onChanged: (val) =>
setState(() => addSundayCoverNote = val ?? false),
title: const Text(
'Add "Missed class will be covered this Sunday."',
style: TextStyle(fontSize: 12.5),
),
),
const SizedBox(height: 6),
SizedBox(
width: double.infinity,
child: ElevatedButton.icon(
icon: const Icon(Icons.notifications_active),
label: Text(isPosting
? 'Publishing...'
: 'Publish Notice (Popup + Alert Sound)'),
style: ElevatedButton.styleFrom(
backgroundColor: Colors.indigo,
foregroundColor: Colors.white,
padding: const EdgeInsets.symmetric(vertical: 13),
),
onPressed: isPosting ? null : publishNotice,
),
),
],
),
),
),
),
const SizedBox(width: 14),
// RIGHT PANEL: PUBLISHED NOTICES + SEEN COUNTER + WHATSAPP/SMS
Expanded(
flex: 5,
child: Card(
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(14)),
child: Padding(
padding: const EdgeInsets.all(16),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
'PUBLISHED NOTICES & READ TRACKER (${notices.length})',
style: const TextStyle(
fontWeight: FontWeight.bold, fontSize: 15),
),
const Divider(height: 20),
Expanded(
child: isLoading
? const Center(child: CircularProgressIndicator())
: notices.isEmpty
? const Center(
child: Text(
'No notices posted yet. Pick a category on the left and click Publish!',
style: TextStyle(color: Colors.grey),
),
)
: ListView.builder(
itemCount: notices.length,
itemBuilder: (ctx, i) {
final n = notices[i];
final int nid = n['notification_id'];
final bool isActive =
(n['delivery_status'] ?? 'Active')
.toString() ==
'Active';
final String typeKey =
(n['notification_type'] ?? 'FESTIVAL')
.toString();
final theme = getThemeByKey(typeKey);
final String rawMsg =
(n['message'] ?? '').toString();
final String cleanMsg =
_cleanDisplayMessage(rawMsg);
final String imgUrl =
_extractImageUrl(rawMsg, typeKey);
final int seenCount = readReceipts
.where((r) =>
(r['notification_type'] ?? '')
.toString() ==
'READ_$nid')
.length;
return Card(
margin:
const EdgeInsets.only(bottom: 12),
elevation: 2,
shape: RoundedRectangleBorder(
borderRadius:
BorderRadius.circular(12),
side: BorderSide(
color: isActive
? theme.color.shade400
: Colors.grey.shade300,
width: 1.5,
),
),
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
ClipRRect(
borderRadius:
const BorderRadius.vertical(
top: Radius.circular(10)),
child: Image.network(
imgUrl,
height: 90,
width: double.infinity,
fit: BoxFit.cover,
errorBuilder: (c, e, s) =>
Container(
height: 90,
color: theme.color.shade700,
child: Center(
child: Icon(theme.icon,
color: Colors.white,
size: 36),
),
),
),
),
Padding(
padding: const EdgeInsets.all(12),
child: Column(
crossAxisAlignment:
CrossAxisAlignment.start,
children: [
Row(
mainAxisAlignment:
MainAxisAlignment
.spaceBetween,
children: [
Container(
padding:
const EdgeInsets
.symmetric(
horizontal: 8,
vertical: 3),
decoration:
BoxDecoration(
color: isActive
? Colors.green
: Colors.grey,
borderRadius:
BorderRadius
.circular(8),
),
child: Text(
isActive
? 'ACTIVE POPUP • ${n['recipient_number']}'
: 'ARCHIVED',
style:
const TextStyle(
color: Colors.white,
fontSize: 10.5,
fontWeight:
FontWeight.bold,
),
),
),
Text(
'Seen by: $seenCount / ${students.length + teachers.length}',
style: TextStyle(
fontSize: 11.5,
fontWeight:
FontWeight.bold,
color: Colors
.indigo.shade800,
),
),
],
),
const SizedBox(height: 8),
Text(
cleanMsg,
style: const TextStyle(
fontWeight:
FontWeight.bold,
fontSize: 13),
),
const SizedBox(height: 10),
Wrap(
spacing: 8,
runSpacing: 6,
children: [
ElevatedButton.icon(
icon:
const WhatsAppLogoBadge(
size: 16),
label: const Text(
'WhatsApp'),
style: ElevatedButton
.styleFrom(
backgroundColor:
const Color(
0xFF128C7E),
foregroundColor:
Colors.white,
),
onPressed: () =>
_broadcastNoticeDialog(
n, true),
),
OutlinedButton.icon(
icon:
const SmsLogoBadge(
size: 16),
label:
const Text('SMS'),
onPressed: () =>
_broadcastNoticeDialog(
n, false),
),
TextButton(
onPressed: () =>
toggleArchive(n),
child: Text(isActive
? 'Archive'
: 'Re-Activate'),
),
IconButton(
icon: const Icon(
Icons.delete,
color: Colors.red,
size: 20),
onPressed: () =>
deleteNotice(nid),
),
],
),
],
),
),
],
),
);
},
),
),
],
),
),
),
),
],
),
),
);
}
}