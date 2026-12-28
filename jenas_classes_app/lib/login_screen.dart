import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'main.dart';
import 'parent_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String selectedRole = 'Admin / Teacher';
  final userController = TextEditingController();
  final passController = TextEditingController();
  bool isLoggingIn = false;

  Future<void> handleLogin() async {
    final inputUser = userController.text.trim();
    final inputPass = passController.text.trim();

    if (inputUser.isEmpty || inputPass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter both Username/Mobile and Password/PIN.')),
      );
      return;
    }

    setState(() => isLoggingIn = true);

    if (selectedRole == 'Admin / Teacher') {
      final res = await http.get(Uri.parse('http://localhost:8000/api/admin-users/'));
      if (res.statusCode == 200) {
        final List admins = jsonDecode(res.body);
        final match = admins.where(
          (u) =>
              (u['username'] ?? '').toString().toLowerCase() == inputUser.toLowerCase() &&
              (u['password_hash'] ?? '').toString() == inputPass &&
              (u['account_status'] ?? 'Active') == 'Active',
        ).toList();

        setState(() => isLoggingIn = false);

        if (match.isNotEmpty && mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
          builder: (context) => MainDashboard( // ✅ Opened here...
            userName: match.first['admin_name'] ?? 'Admin',
            userRole: match.first['role'] ?? 'Admin',
              ), // ✅ ...and closed here!
              ),
          );
          return;
        }
      }
    } else {
      final parentsRes = await http.get(Uri.parse('http://localhost:8000/api/Parents/'));
      final linksRes = await http.get(Uri.parse('http://localhost:8000/api/ParentStudents/'));
      final studentsRes = await http.get(Uri.parse('http://localhost:8000/api/students/'));

      if (parentsRes.statusCode == 200) {
        final List parents = jsonDecode(parentsRes.body);
        final List links = linksRes.statusCode == 200 ? jsonDecode(linksRes.body) : [];

        final parentMatch = parents.where(
          (p) =>
              (p['mobile_number'] ?? '').toString().endsWith(inputUser) &&
              (p['password_hash'] ?? '').toString() == inputPass &&
              (p['account_status'] ?? 'Active') == 'Active',
        ).toList();

        if (parentMatch.isNotEmpty) {
          final int parentId = parentMatch.first['parent_id'] ?? parentMatch.first['id'];
          final List<int> childIds = links
              .where((l) => l['parent'] == parentId)
              .map<int>((l) => l['student'] as int)
              .toList();

          setState(() => isLoggingIn = false);
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => ParentDashboardScreen(
                  parentName: parentMatch.first['parent_name'] ?? 'Parent',
                  linkedStudentIds: childIds,
                ),
              ),
            );
            return;
          }
        }
      }

      if (studentsRes.statusCode == 200 && inputUser.length >= 10) {
        final List students = jsonDecode(studentsRes.body);
        final last4 = inputUser.substring(inputUser.length - 4);
        if (inputPass == last4) {
          final matchingChildren = students.where(
            (s) => (s['guardian_mobile'] ?? '').toString().endsWith(inputUser),
          ).toList();

          if (matchingChildren.isNotEmpty) {
            final List<int> childIds = matchingChildren
                .map<int>((s) => (s['student_id'] ?? s['id']) as int)
                .toList();

            setState(() => isLoggingIn = false);
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => ParentDashboardScreen(
                    parentName: matchingChildren.first['guardian_name'] ?? 'Parent',
                    linkedStudentIds: childIds,
                  ),
                ),
              );
              return;
            }
          }
        }
      }
    }

    setState(() => isLoggingIn = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid credentials or inactive account.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
    void showChangePasswordDialog() {
    String role = selectedRole;
    final idController = TextEditingController();
    final oldPassController = TextEditingController();
    final newPassController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Change Password / PIN'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Admin / Teacher', label: Text('Admin / Teacher')),
                      ButtonSegment(value: 'Parent', label: Text('Parent')),
                    ],
                    selected: {role},
                    onSelectionChanged: (val) => setDialogState(() => role = val.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: idController,
                    decoration: InputDecoration(
                      labelText: role == 'Parent' ? 'Registered Mobile Number' : 'Username',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: oldPassController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: role == 'Parent' ? 'Current PIN (or Last 4 digits)' : 'Current Password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: newPassController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: role == 'Parent' ? 'New PIN' : 'New Password',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final userVal = idController.text.trim();
                    final oldVal = oldPassController.text.trim();
                    final newVal = newPassController.text.trim();

                    if (userVal.isEmpty || oldVal.isEmpty || newVal.isEmpty) return;

                    if (role == 'Admin / Teacher') {
                      final res = await http.get(Uri.parse('http://localhost:8000/api/admin-users/'));
                      if (res.statusCode == 200) {
                        final List admins = jsonDecode(res.body);
                        final match = admins.where(
                          (u) =>
                              (u['username'] ?? '').toString().toLowerCase() == userVal.toLowerCase() &&
                              (u['password_hash'] ?? '').toString() == oldVal,
                        ).toList();

                        if (match.isNotEmpty) {
                          final int adminId = match.first['admin_id'] ?? match.first['id'];
                          final patchRes = await http.patch(
                            Uri.parse('http://localhost:8000/api/admin-users/$adminId/'),
                            headers: {'Content-Type': 'application/json'},
                            body: jsonEncode({'password_hash': newVal}),
                          );
                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(patchRes.statusCode == 200
                                    ? 'Password updated successfully!'
                                    : 'Failed to update password.'),
                                backgroundColor: patchRes.statusCode == 200 ? Colors.green : Colors.red,
                              ),
                            );
                          }
                          return;
                        }
                      }
                    } else {
                      final parentsRes = await http.get(Uri.parse('http://localhost:8000/api/Parents/'));
                      if (parentsRes.statusCode == 200) {
                        final List parents = jsonDecode(parentsRes.body);
                        final match = parents.where(
                          (p) =>
                              (p['mobile_number'] ?? '').toString().endsWith(userVal) &&
                              (p['password_hash'] ?? '').toString() == oldVal,
                        ).toList();

                        if (match.isNotEmpty) {
                          final int parentId = match.first['parent_id'] ?? match.first['id'];
                          final patchRes = await http.patch(
                            Uri.parse('http://localhost:8000/api/Parents/$parentId/'),
                            headers: {'Content-Type': 'application/json'},
                            body: jsonEncode({'password_hash': newVal}),
                          );
                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(patchRes.statusCode == 200
                                    ? 'Parent PIN updated successfully!'
                                    : 'Failed to update PIN.'),
                                backgroundColor: patchRes.statusCode == 200 ? Colors.green : Colors.red,
                              ),
                            );
                          }
                          return;
                        }
                      }

                      final studentsRes = await http.get(Uri.parse('http://localhost:8000/api/students/'));
                      if (studentsRes.statusCode == 200 && userVal.length >= 10) {
                        final List students = jsonDecode(studentsRes.body);
                        final last4 = userVal.substring(userVal.length - 4);
                        final childMatch = students.where(
                          (s) => (s['guardian_mobile'] ?? '').toString().endsWith(userVal),
                        ).toList();

                        if (childMatch.isNotEmpty && oldVal == last4) {
                          final mobile10 = userVal.substring(userVal.length - 10);
                          final postRes = await http.post(
                            Uri.parse('http://localhost:8000/api/Parents/'),
                            headers: {'Content-Type': 'application/json'},
                            body: jsonEncode({
                              'parent_name': childMatch.first['guardian_name'] ?? 'Parent',
                              'mobile_number': mobile10,
                              'password_hash': newVal,
                              'account_status': 'Active',
                            }),
                          );
                          if (postRes.statusCode == 201) {
                            final createdParent = jsonDecode(postRes.body);
                            final int newParentId = createdParent['parent_id'] ?? createdParent['id'];
                            for (var child in childMatch) {
                              await http.post(
                                Uri.parse('http://localhost:8000/api/ParentStudents/'),
                                headers: {'Content-Type': 'application/json'},
                                body: jsonEncode({
                                  'parent': newParentId,
                                  'student': child['student_id'] ?? child['id'],
                                }),
                              );
                            }
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                  content: Text('Custom Parent PIN created & saved!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                            return;
                          }
                        }
                      }
                    }

                    if (context.mounted) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                       content: Text('Current username/mobile or password/PIN did not match.'),
backgroundColor: Colors.red,
),
);
}
},
child: const Text('Update'),
),
],
);
},
);
},
);
}   
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo[50],
      body: Center(
        child: Card(
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            width: 380,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.school, size: 54, color: Colors.indigo),
                const SizedBox(height: 8),
                const Text("Jena's Classes", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.indigo)),
                const SizedBox(height: 16),

                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'Admin / Teacher', label: Text('Admin / Teacher')),
                    ButtonSegment(value: 'Parent', label: Text('Parent')),
                  ],
                  selected: {selectedRole},
                  onSelectionChanged: (val) => setState(() => selectedRole = val.first),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: userController,
                  decoration: InputDecoration(
                    labelText: selectedRole == 'Parent' ? 'Parent Mobile Number' : 'Username',
                    prefixIcon: Icon(selectedRole == 'Parent' ? Icons.phone : Icons.person),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: passController,
                  obscureText: true,
                   onSubmitted: (_) => handleLogin(),
                  decoration: InputDecoration(
                    labelText: selectedRole == 'Parent' ? 'PIN (Last 4 digits of mobile)' : 'Password',
                    prefixIcon: const Icon(Icons.lock),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: isLoggingIn ? null : handleLogin,
                    child: Text(isLoggingIn ? 'Checking...' : 'Login', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
                  const SizedBox(height: 10),
                TextButton.icon(
                  icon: const Icon(Icons.vpn_key, size: 18),
                  label: const Text('Change Password / PIN'),
                  onPressed: showChangePasswordDialog,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}