import 'package:flutter/material.dart';
import '../core/api.dart';

class StoreSettingsPage extends StatefulWidget {
  const StoreSettingsPage({super.key});

  @override
  State<StoreSettingsPage> createState() => _StoreSettingsPageState();
}

class _StoreSettingsPageState extends State<StoreSettingsPage> {
  final form = GlobalKey<FormState>();
  final fields = <String, TextEditingController>{};
  bool loading = true;
  bool saving = false;

  static const labels = <String, String>{
    'store_name': 'Tên cửa hàng',
    'address': 'Địa chỉ',
    'phone': 'Số điện thoại',
    'email': 'Email',
    'tax_code': 'Mã số thuế',
    'currency': 'Đơn vị tiền tệ',
    'receipt_footer': 'Lời cuối hóa đơn',
  };

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final controller in fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    try {
      final data = await Api.get('/settings') as Map;
      for (final key in labels.keys) {
        fields[key] = TextEditingController(
          text: '${data[key] ?? (key == 'currency' ? 'VND' : '')}',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
    if (mounted) setState(() => loading = false);
  }

  String? validate(String key, String? input) {
    final value = input?.trim() ?? '';
    if (key == 'store_name') {
      if (value.isEmpty) return 'Vui lòng nhập tên cửa hàng';
      if (value.length > 150) return 'Tên cửa hàng tối đa 150 ký tự';
    }
    if (key == 'email' && value.isNotEmpty &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'Email chưa đúng. Ví dụ: ten@cuahang.vn';
    }
    if (key == 'phone' && value.isNotEmpty) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits.length < 8 || digits.length > 15 ||
          !RegExp(r'^[+\d() .-]+$').hasMatch(value)) {
        return 'Nhập số điện thoại gồm 8–15 chữ số';
      }
    }
    if (key == 'tax_code' && value.isNotEmpty &&
        !RegExp(r'^[A-Za-z0-9.-]{5,20}$').hasMatch(value)) {
      return 'Mã số thuế gồm 5–20 chữ cái, số, dấu chấm hoặc gạch ngang';
    }
    if (key == 'currency' && !RegExp(r'^[A-Za-z]{3}$').hasMatch(value)) {
      return 'Nhập mã tiền tệ gồm 3 chữ cái, ví dụ VND';
    }
    return null;
  }

  String? hint(String key) {
    switch (key) {
      case 'email':
        return 'Ví dụ: ten@cuahang.vn';
      case 'phone':
        return 'Ví dụ: 0901234567';
      case 'tax_code':
        return '5–20 ký tự, ví dụ 0312345678';
      case 'currency':
        return 'Mã 3 chữ cái, ví dụ VND';
      case 'receipt_footer':
        return 'Lời nhắn sẽ in ở cuối hóa đơn';
      default:
        return null;
    }
  }

  Future<void> save() async {
    if (!(form.currentState?.validate() ?? false)) return;
    setState(() => saving = true);
    try {
      await Api.put('/settings', {
        for (final entry in fields.entries) entry.key: entry.value.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu cấu hình cửa hàng')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Thông tin cửa hàng', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text('Thông tin hiển thị trên hệ thống và hóa đơn.'),
            const SizedBox(height: 20),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ListView(
                    children: [
                      for (final entry in labels.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: TextFormField(
                            controller: fields[entry.key],
                            maxLength: entry.key == 'store_name' ? 150 : null,
                            validator: (value) => validate(entry.key, value),
                            decoration: InputDecoration(
                              labelText: entry.value,
                              hintText: hint(entry.key),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: saving ? null : save,
                          icon: const Icon(Icons.save),
                          label: Text(saving ? 'Đang lưu...' : 'Lưu cấu hình'),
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
