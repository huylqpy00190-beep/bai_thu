import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/menu.dart';

class CrudPage extends StatefulWidget {
  final MenuItem m;
  const CrudPage(this.m, {super.key});
  @override
  State<CrudPage> createState() => _CrudPageState();
}

class _CrudPageState extends State<CrudPage> {
  List rows = [];
  bool loading = true;
  String? error;
  final search = TextEditingController();

  bool get readOnly => widget.m.cols.every((c) => !c.editable);

  static const _required = <String, Set<String>>{
    '/products': {'product_name', 'category_id', 'price'},
    '/categories': {'category_name'},
    '/tax-rates': {'tax_name', 'tax_percent'},
    '/spices': {'spice_name'},
    '/layout': {'product_id', 'page_no', 'position'},
    '/happy-hours': {'name', 'start_time', 'end_time', 'weekdays', 'discount_percent'},
    '/item-notes': {'content'},
    '/areas': {'area_name'},
    '/tables': {'area_id', 'table_name'},
    '/void-reasons': {'reason_name'},
    '/devices': {'device_name'},
    '/customers': {'full_name'},
    '/coupons': {'code', 'discount_type', 'discount_value'},
  };

  static const _numeric = {
    'price', 'cost_price', 'stock_quantity', 'low_stock_threshold',
    'extra_price', 'tax_percent', 'discount_percent', 'discount_value',
    'min_order', 'max_uses', 'capacity', 'page_no', 'position',
    'category_id', 'parent_id', 'tax_rate_id', 'product_id', 'area_id',
  };

  static const _enumValues = <String, Set<String>>{
    'food_type': {'FOOD', 'DRINK', 'OTHER'},
    'discount_type': {'PERCENT', 'AMOUNT'},
    'status': {'AVAILABLE', 'OCCUPIED', 'RESERVED', 'DISABLED'},
  };

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (mounted) setState(() => loading = true);
    try {
      final q = search.text.isEmpty ? '' : '?q=${Uri.encodeQueryComponent(search.text)}';
      rows = await Api.get('${widget.m.api}$q') as List;
      error = null;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  void _msg(Object e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Map<String, String>? _lookupSpec(String key) {
    if (key == 'category_id' || key == 'parent_id') {
      return {'api':'/categories','id':'id','label':'category_name'};
    }
    if (key == 'tax_rate_id') return {'api':'/tax-rates','id':'id','label':'tax_name'};
    if (key == 'area_id') return {'api':'/areas','id':'id','label':'area_name'};
    if (key == 'product_id') return {'api':'/products','id':'id','label':'product_name'};
    return null;
  }

  String _hint(String key) {
    if (key == 'category_id') return 'Chọn một nhóm hàng đã tạo trước đó';
    if (key == 'area_id') return 'Chọn một khu vực đã tạo trước đó';
    if (key == 'parent_id') return 'Có thể bỏ trống nếu đây là nhóm cấp cao nhất';
    if (key == 'tax_rate_id') return 'Chọn loại thuế đã khai báo';
    if (key == 'product_id') return 'Chọn mặt hàng đã tạo trước đó';
    if (key == 'start_time' || key == 'end_time') {
      return 'Nhập giờ 00:00–23:59, ví dụ 11:00 (có thể nhập 11)';
    }
    if (key == 'weekdays') {
      return 'Ví dụ: Thứ 5 hoặc 1,2,3. Thứ 2=1 … Thứ 7=6, Chủ nhật=7';
    }
    if (key == 'discount_percent') return 'Từ 0 đến 100, ví dụ 11 hoặc 11%';
    if (key == 'food_type') return 'Chọn/nhập: FOOD, DRINK hoặc OTHER';
    if (key == 'discount_type') return 'Nhập PERCENT (phần trăm) hoặc AMOUNT (số tiền)';
    if (key == 'status' && widget.m.path == '/tables') {
      return 'AVAILABLE, OCCUPIED, RESERVED hoặc DISABLED';
    }
    if (key == 'start_date' || key == 'end_date') return 'Định dạng YYYY-MM-DD, ví dụ 2026-12-31';
    if (key == 'email') return 'Ví dụ: ten@cuahang.vn';
    if (key == 'phone') return 'Nhập số điện thoại, có thể có dấu +';
    if (key.endsWith('_id') || key == 'parent_id') return 'Nhập ID là số nguyên dương';
    if (_numeric.contains(key)) return 'Chỉ nhập số; phần thập phân dùng dấu chấm. Ví dụ: 125000 hoặc 12.5';
    if (key == 'code') return 'Mã viết liền, không dấu cách; hệ thống sẽ chuyển thành chữ in hoa';
    return '';
  }

  List<int>? _parseWeekdays(String input) {
    final days = <int>[];
    for (final raw in input.split(RegExp(r'[,;]'))) {
      final piece = raw.trim().toLowerCase();
      if (piece.isEmpty) continue;
      if (piece == 'chủ nhật' || piece == 'chu nhat' || piece == 'cn') {
        days.add(7);
        continue;
      }
      final weekday = RegExp(r'^thứ\s*([2-7])$').firstMatch(piece) ??
          RegExp(r'^thu\s*([2-7])$').firstMatch(piece);
      if (weekday != null) {
        days.add(int.parse(weekday.group(1)!) - 1);
        continue;
      }
      final number = int.tryParse(piece);
      if (number == null) return null;
      days.add(number);
    }
    final normalized = days.toSet().toList()..sort();
    return normalized.isNotEmpty && normalized.every((day) => day >= 1 && day <= 7)
        ? normalized
        : null;
  }

  Object _normalize(String key, String input) {
    var value = input.trim();
    if (key == 'discount_percent' && value.endsWith('%')) {
      value = value.substring(0, value.length - 1).trim();
    }
    if (key == 'weekdays') {
      return _parseWeekdays(value)?.join(',') ?? value;
    }
    if (key == 'start_time' || key == 'end_time') {
      final match = RegExp(r'^(\d{1,2})(?::(\d{1,2}))?(?::(\d{1,2}))?$').firstMatch(value);
      if (match != null) {
        final h = int.parse(match.group(1)!);
        final m = int.tryParse(match.group(2) ?? '0') ?? 0;
        final s = int.tryParse(match.group(3) ?? '0') ?? 0;
        if (h <= 23 && m <= 59 && s <= 59) {
          return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
        }
      }
    }
    if (_enumValues.containsKey(key) || key == 'food_type' || key == 'discount_type') {
      return value.toUpperCase();
    }
    if (key == 'code') return value.toUpperCase().replaceAll(RegExp(r'\s+'), '');
    return value;
  }

  int? _timeSeconds(String? value) {
    if (value == null) return null;
    final match = RegExp(r'^(\d{2}):(\d{2}):(\d{2})$').firstMatch(_normalize('start_time', value).toString());
    if (match == null) return null;
    return int.parse(match.group(1)!) * 3600 +
        int.parse(match.group(2)!) * 60 +
        int.parse(match.group(3)!);
  }

  String? _validate(String key, String input, Map<String, TextEditingController> ctrls) {
    final value = input.trim();
    const limits = {'product_name': 200, 'category_name': 150, 'tax_name': 100,
      'spice_name': 100, 'name': 100, 'content': 200, 'area_name': 100,
      'table_name': 50, 'reason_name': 150, 'device_name': 100,
      'full_name': 150, 'code': 30};
    final maxLength = limits[key];
    if (maxLength != null && value.length > maxLength) {
      return '${_label(key)} tối đa $maxLength ký tự';
    }
    if (value.isEmpty) {
      return (_required[widget.m.path]?.contains(key) ?? false) ? 'Vui lòng nhập ${_label(key)}' : null;
    }

    if (key == 'email') {
      return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)
          ? null : 'Email chưa đúng. Ví dụ: ten@cuahang.vn';
    }
    if (key == 'phone') {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      return digits.length >= 8 && digits.length <= 15 &&
              RegExp(r'^[+\d() .-]+$').hasMatch(value)
          ? null : 'Số điện thoại cần từ 8–15 chữ số';
    }
    if (key == 'start_time' || key == 'end_time') {
      final normalized = _normalize(key, value);
      if (!RegExp(r'^\d{2}:\d{2}:\d{2}$').hasMatch(normalized.toString())) {
        return 'Nhập giờ hợp lệ, ví dụ 11:00 hoặc 11:00:00';
      }
      final start = _timeSeconds(ctrls['start_time']?.text);
      final end = _timeSeconds(ctrls['end_time']?.text);
      if (start != null && end != null && end <= start) {
        return 'Giờ kết thúc phải sau giờ bắt đầu; hãy nhập khoảng giờ khác nhau';
      }
      return null;
    }
    if (key == 'weekdays') {
      final normalized = _parseWeekdays(value);
      if (normalized == null) {
        return 'Nhập thứ 1–7 hoặc tên như “Thứ 5”; nhiều ngày phân cách bằng dấu phẩy';
      }
      return null;
    }
    if (key == 'discount_percent' || (key == 'tax_percent')) {
      final n = num.tryParse(_normalize(key, value).toString());
      return n == null || n < 0 || n > 100
          ? 'Nhập phần trăm từ 0 đến 100, ví dụ 11%'
          : null;
    }
    if (key == 'discount_value' && ctrls['discount_type']?.text.toUpperCase() == 'PERCENT') {
      final percent = num.tryParse(value);
      if (percent == null || percent < 0 || percent > 100) {
        return 'Mã giảm theo phần trăm cần giá trị từ 0 đến 100';
      }
    }
    if (_numeric.contains(key)) {
      final normalized = _normalize(key, value);
      final n = num.tryParse(normalized.toString());
      if (n == null || n < 0) return 'Trường này chỉ nhận số không âm, ví dụ 125000';
      if ((key.endsWith('_id') || key == 'capacity' || key == 'page_no') && n < 1) {
        return 'Nhập số nguyên lớn hơn 0';
      }
      if ((key.endsWith('_id') || key == 'max_uses' || key == 'capacity' ||
              key == 'page_no' || key == 'position') &&
          n != n.roundToDouble()) {
        return 'Nhập số nguyên dương, không nhập phần thập phân';
      }
      return null;
    }
    if (_enumValues.containsKey(key)) {
      return _enumValues[key]!.contains(value.toUpperCase())
          ? null
          : 'Giá trị hợp lệ: ${_enumValues[key]!.join(', ')}';
    }
    if (key == 'start_date' || key == 'end_date') {
      final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
      if (match == null) return 'Ngày chưa đúng định dạng. Hãy nhập YYYY-MM-DD, ví dụ 2026-12-31';
      final parsed = DateTime.tryParse(value);
      if (parsed == null || parsed.year != int.parse(match.group(1)!) ||
          parsed.month != int.parse(match.group(2)!) || parsed.day != int.parse(match.group(3)!)) {
        return 'Ngày này không tồn tại. Hãy nhập theo YYYY-MM-DD';
      }
      final startDate = DateTime.tryParse(ctrls['start_date']?.text ?? '');
      final endDate = DateTime.tryParse(ctrls['end_date']?.text ?? '');
      if (startDate != null && endDate != null && endDate.isBefore(startDate)) {
        return 'Ngày kết thúc phải bằng hoặc sau ngày bắt đầu';
      }
    }
    if (key == 'discount_value' && ctrls['discount_type']?.text.toUpperCase() == 'PERCENT') {
      final percent = num.tryParse(value);
      if (percent == null || percent < 0 || percent > 100) {
        return 'Mã giảm theo phần trăm cần giá trị từ 0 đến 100';
      }
    }
    return null;
  }

  String _label(String key) {
    for (final column in widget.m.cols) {
      if (column.key == key) return column.label;
    }
    return key;
  }

  Widget _buildEditorField(
    Col column,
    Map<String, TextEditingController> ctrls,
    Map<String, List<Map<String, dynamic>>> lookups,
  ) {
    final spec = _lookupSpec(column.key);
    if (spec != null) {
      return DropdownButtonFormField<int?>(
        initialValue: int.tryParse(ctrls[column.key]!.text),
        decoration: InputDecoration(
          labelText: column.label,
          helperText: _hint(column.key),
          border: const OutlineInputBorder(),
        ),
        items: [
          if (column.key == 'parent_id')
            const DropdownMenuItem<int?>(value: null, child: Text('Không có ngành cha')),
          for (final option in lookups[column.key] ?? const <Map<String, dynamic>>[])
            DropdownMenuItem<int?>(
              value: int.tryParse('${option[spec['id']]}'),
              child: Text('${option[spec['label']] ?? ''}'),
            ),
        ],
        validator: (value) =>
            value == null && (_required[widget.m.path]?.contains(column.key) ?? false)
                ? 'Vui lòng chọn ${column.label.toLowerCase()}'
                : null,
        onChanged: (value) => ctrls[column.key]!.text = value?.toString() ?? '',
      );
    }
    return TextFormField(
      controller: ctrls[column.key],
      keyboardType: _numeric.contains(column.key)
          ? const TextInputType.numberWithOptions(decimal: true)
          : (column.key == 'email' ? TextInputType.emailAddress : TextInputType.text),
      validator: (value) => _validate(column.key, value ?? '', ctrls),
      decoration: InputDecoration(
        labelText: column.label,
        hintText: _hint(column.key).isEmpty ? null : _hint(column.key),
        helperText: _hint(column.key).isEmpty ? null : _hint(column.key),
        alignLabelWithHint: true,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Future<void> edit([Map? row]) async {
    final fields = widget.m.cols.where((column) => column.editable).toList();
    final lookups = <String, List<Map<String, dynamic>>>{};
    try {
      for (final column in fields) {
        final spec = _lookupSpec(column.key);
        if (spec != null) lookups[column.key] = (await Api.get(spec['api']!) as List).cast<Map<String, dynamic>>();
      }
    } catch (e) {
      _msg('Không tải được danh sách lựa chọn: $e');
      return;
    }
    final ctrls = <String, TextEditingController>{
      for (final column in fields)
        column.key: TextEditingController(text: '${row?[column.key] ?? ''}'),
    };
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(row == null ? 'Thêm ${widget.m.title}' : 'Chỉnh sửa ${widget.m.title}'),
        content: SizedBox(
          width: 440,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final column in fields)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: _buildEditorField(column, ctrls, lookups),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) {
      for (final controller in ctrls.values) {
        controller.dispose();
      }
      return;
    }

    final body = <String, Object?>{};
    for (final entry in ctrls.entries) {
      final value = entry.value.text.trim();
      if (value.isNotEmpty) body[entry.key] = _normalize(entry.key, value);
    }

    try {
      if (row == null) {
        await Api.post(widget.m.api, body);
      } else {
        await Api.put('${widget.m.api}/${row['id']}', body);
      }
      await load();
    } catch (e) {
      _msg(e);
    } finally {
      for (final controller in ctrls.values) {
        controller.dispose();
      }
    }
  }

  Future<void> remove(Map row) async {
    final reason = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final enteredReason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Lý do xóa ${widget.m.title.toLowerCase()}'),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Ghi lý do để lưu vào nhật ký thao tác.'),
                const SizedBox(height: 12),
                TextFormField(
                  controller: reason,
                  autofocus: true,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 255,
                  decoration: const InputDecoration(
                    labelText: 'Lý do xóa',
                    hintText: 'Ví dụ: nhập nhầm thông tin',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => (value == null || value.trim().length < 3)
                      ? 'Nhập lý do từ 3 ký tự trở lên'
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(reason.text.trim());
              }
            },
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    reason.dispose();
    if (enteredReason == null || !mounted) return;
    try {
      await Api.delete('${widget.m.api}/${row['id']}', {'reason': enteredReason});
      await load();
    } catch (e) {
      _msg(e);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.m.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          Row(children: [
            SizedBox(
              width: 320,
              child: TextField(
                controller: search,
                onSubmitted: (_) => load(),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Tìm kiếm...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
            const Spacer(),
            if (!readOnly)
              FilledButton.icon(
                onPressed: () => edit(),
                icon: const Icon(Icons.add),
                label: const Text('Thêm'),
              ),
          ]),
          const SizedBox(height: 16),
          if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : Card(
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: [
                              for (final column in widget.m.cols) DataColumn(label: Text(column.label)),
                              if (!readOnly) const DataColumn(label: Text('')),
                            ],
                            rows: [
                              for (final row in rows)
                                DataRow(cells: [
                                  for (final column in widget.m.cols)
                                    DataCell(Text('${row[column.key] ?? ''}')),
                                  if (!readOnly)
                                    DataCell(Row(children: [
                                      IconButton(
                                        tooltip: 'Chỉnh sửa',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => edit(row),
                                      ),
                                      IconButton(
                                        tooltip: 'Xóa',
                                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                                        onPressed: () => remove(row),
                                      ),
                                    ])),
                                ]),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ]),
      );
}
