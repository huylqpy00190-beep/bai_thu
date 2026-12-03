import 'package:flutter/material.dart';
import '../core/api.dart';

class EmployeesPage extends StatefulWidget {
  const EmployeesPage({super.key});

  @override
  State<EmployeesPage> createState() => _EmployeesPageState();
}

class _EmployeesPageState extends State<EmployeesPage> {
  List<Map<String, dynamic>> employees = [];
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) setState(() => loading = true);
    try {
      employees = (await Api.get('/employees') as List).cast<Map<String, dynamic>>();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> addEmployee() async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final password = TextEditingController();
    var role = 'CASHIER';
    var hidePassword = true;
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Thêm nhân viên'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      maxLength: 150,
                      decoration: const InputDecoration(labelText: 'Họ và tên', border: OutlineInputBorder()),
                      validator: (v) => (v == null || v.trim().length < 2) ? 'Nhập họ tên từ 2 ký tự trở lên' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email đăng nhập', helperText: 'Dùng email này làm tên đăng nhập', border: OutlineInputBorder()),
                      validator: (v) => v != null && RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim())
                          ? null : 'Nhập email hợp lệ, ví dụ ten@cuahang.vn',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Số điện thoại (không bắt buộc)', border: OutlineInputBorder()),
                      validator: (v) {
                        final value = (v ?? '').trim();
                        if (value.isEmpty) return null;
                        final digits = value.replaceAll(RegExp(r'\D'), '');
                        return digits.length >= 8 && digits.length <= 15 && RegExp(r'^[+\d() .-]+$').hasMatch(value)
                            ? null : 'Số điện thoại cần từ 8 đến 15 chữ số';
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: password,
                      obscureText: hidePassword,
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu tạm thời',
                        helperText: 'Ít nhất 8 ký tự',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: hidePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                          onPressed: () => setDialogState(() => hidePassword = !hidePassword),
                          icon: Icon(hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                      validator: (v) => (v ?? '').length >= 8 ? null : 'Mật khẩu cần ít nhất 8 ký tự',
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      decoration: const InputDecoration(labelText: 'Vai trò', helperText: 'Vai trò quyết định các chức năng nhân viên được dùng', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 'CASHIER', child: Text('Thu ngân')),
                        DropdownMenuItem(value: 'MANAGER', child: Text('Quản lý')),
                        DropdownMenuItem(value: 'ADMIN', child: Text('Quản trị viên')),
                      ],
                      onChanged: (value) => setDialogState(() => role = value ?? 'CASHIER'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Hủy')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop({
                    'full_name': name.text.trim(),
                    'email': email.text.trim(),
                    'phone': phone.text.trim(),
                    'password': password.text,
                    'role': role,
                  });
                }
              },
              child: const Text('Tạo tài khoản'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    email.dispose();
    phone.dispose();
    password.dispose();
    if (result == null || !mounted) return;
    setState(() => saving = true);
    try {
      await Api.post('/employees', result);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã thêm nhân viên')));
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nhân viên', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            const Text('Tạo tài khoản đăng nhập và gán vai trò cho nhân viên cửa hàng.'),
            const SizedBox(height: 16),
            Row(
              children: [
                FilledButton.icon(onPressed: saving ? null : addEmployee, icon: const Icon(Icons.person_add_alt_1), label: const Text('Thêm nhân viên')),
                IconButton(tooltip: 'Tải lại danh sách', onPressed: loading ? null : load, icon: const Icon(Icons.refresh)),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : Card(
                      child: employees.isEmpty
                          ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Chưa có nhân viên nào. Nhấn “Thêm nhân viên” để tạo tài khoản.')))
                          : SingleChildScrollView(
                              child: SizedBox(
                                width: double.infinity,
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: DataTable(
                                    columns: const [
                                      DataColumn(label: Text('ID')),
                                      DataColumn(label: Text('Họ và tên')),
                                      DataColumn(label: Text('Email đăng nhập')),
                                      DataColumn(label: Text('Điện thoại')),
                                      DataColumn(label: Text('Vai trò')),
                                      DataColumn(label: Text('Trạng thái')),
                                    ],
                                    rows: [
                                      for (final employee in employees)
                                        DataRow(cells: [
                                          DataCell(Text('${employee['id'] ?? ''}')),
                                          DataCell(Text('${employee['full_name'] ?? ''}')),
                                          DataCell(Text('${employee['email'] ?? ''}')),
                                          DataCell(Text('${employee['phone'] ?? '—'}')),
                                          DataCell(Text(_roleLabel('${employee['role'] ?? ''}'))),
                                          DataCell(Text(_activeLabel(employee['is_active']))),
                                        ]),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                    ),
            ),
          ],
        ),
      );

  String _roleLabel(String role) => switch (role) {
        'ADMIN' => 'Quản trị viên',
        'MANAGER' => 'Quản lý',
        'CASHIER' => 'Thu ngân',
        _ => role,
      };

  String _activeLabel(Object? value) =>
      value == true || value == 1 || value == '1' ? 'Đang hoạt động' : 'Đã khóa';
}
