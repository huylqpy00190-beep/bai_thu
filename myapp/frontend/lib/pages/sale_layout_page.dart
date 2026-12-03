import 'package:flutter/material.dart';
import '../core/api.dart';
import '../widgets/confirm_dialog.dart';

class SaleLayoutPage extends StatefulWidget {
  const SaleLayoutPage({super.key});

  @override
  State<SaleLayoutPage> createState() => _SaleLayoutPageState();
}

class _SaleLayoutPageState extends State<SaleLayoutPage> {
  List<Map<String, dynamic>> layouts = [];
  List<Map<String, dynamic>> products = [];
  int page = 1;
  bool loading = true;
  bool saving = false;
  static const colors = <String, Color>{
    'indigo': Color(0xFF5364D8),
    'teal': Color(0xFF159A91),
    'orange': Color(0xFFF19A38),
    'rose': Color(0xFFE66D82),
    'purple': Color(0xFF9166CC),
    'blue': Color(0xFF4A91D0),
  };

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) setState(() => loading = true);
    try {
      final results = await Future.wait([Api.get('/layout'), Api.get('/products')]);
      layouts = (results[0] as List).cast<Map<String, dynamic>>();
      products = (results[1] as List).cast<Map<String, dynamic>>();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => loading = false);
  }

  List<Map<String, dynamic>> get currentPage => layouts
      .where((item) => int.tryParse('${item['page_no']}') == page)
      .toList()
    ..sort((a, b) => (int.tryParse('${a['position']}') ?? 0)
        .compareTo(int.tryParse('${b['position']}') ?? 0));

  int get maxPage {
    final existing = layouts.map((item) => int.tryParse('${item['page_no']}') ?? 1);
    return existing.fold<int>(1, (max, value) => value > max ? value : max);
  }

  String productName(Object? id) {
    for (final product in products) {
      if ('${product['id']}' == '$id') return '${product['product_name']}';
    }
    return 'Mặt hàng #$id';
  }

  Future<void> addProduct() async {
    final used = currentPage.map((item) => '${item['product_id']}').toSet();
    final choices = products.where((p) => !used.contains('${p['id']}')).toList();
    if (choices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Trang này đã có tất cả mặt hàng. Hãy chuyển trang hoặc thêm mặt hàng trước.')),
      );
      return;
    }
    int? selected = int.tryParse('${choices.first['id']}');
    String selectedColor = 'indigo';
    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Thêm nút món vào màn hình bán'),
          content: SizedBox(
            width: 430,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Trang $page • nút mới sẽ được đặt ở cuối danh sách.'),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  initialValue: selected,
                  decoration: const InputDecoration(
                    labelText: 'Mặt hàng',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final product in choices)
                      DropdownMenuItem(
                        value: int.tryParse('${product['id']}'),
                        child: Text('${product['product_name']}'),
                      ),
                  ],
                  onChanged: (value) => setDialogState(() => selected = value),
                ),
                const SizedBox(height: 16),
                const Text('Màu nút'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final entry in colors.entries)
                      InkWell(
                        onTap: () => setDialogState(() => selectedColor = entry.key),
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: entry.value,
                          child: selectedColor == entry.key
                              ? const Icon(Icons.check, size: 18, color: Colors.white)
                              : null,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.of(dialogContext).pop({
                        'product_id': selected!,
                        'color': selectedColor,
                      }),
              child: const Text('Thêm nút'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => saving = true);
    try {
      final position = currentPage.length + 1;
      await Api.post('/layout', {
        'product_id': result['product_id'],
        'page_no': page,
        'position': position,
        'color': result['color'],
      });
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => saving = false);
  }

  Future<void> move(int index, int offset) async {
    final items = currentPage;
    final destination = index + offset;
    if (destination < 0 || destination >= items.length || saving) return;
    final moved = items.removeAt(index);
    items.insert(destination, moved);
    setState(() => saving = true);
    try {
      await Api.put('/layout/reorder', {
        'page_no': page,
        'ids': items.map((item) => item['id']).toList(),
      });
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      await load();
    }
    if (mounted) setState(() => saving = false);
  }

  Future<void> remove(Map<String, dynamic> item) async {
    final confirmed = await confirmAction(
      context,
      title: 'Gỡ nút khỏi màn hình bán?',
      message: 'Mặt hàng vẫn còn trong danh mục. Chỉ nút trên trang bán này bị gỡ.',
    );
    if (!confirmed || !mounted) return;
    try {
      await Api.delete('/layout/${item['id']}', {'reason': 'Gỡ nút khỏi bố trí màn hình bán'});
      await load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = currentPage;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Bố trí nút bán hàng', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          const Text('Đây là các nút món mà nhân viên sẽ chạm khi tạo đơn. Mỗi trang là một nhóm nút; đổi thứ tự để chọn vị trí hiển thị.'),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Trang bán:', style: TextStyle(fontWeight: FontWeight.w600)),
                  DropdownButton<int>(
                    value: page,
                    items: [
                      for (var i = 1; i <= maxPage + (maxPage < 20 ? 1 : 0); i++)
                        DropdownMenuItem(value: i, child: Text('Trang $i')),
                    ],
                    onChanged: (value) => setState(() => page = value ?? 1),
                  ),
                  FilledButton.icon(
                    onPressed: saving ? null : addProduct,
                    icon: const Icon(Icons.add),
                    label: const Text('Thêm nút món'),
                  ),
                  IconButton(
                    tooltip: 'Tải lại',
                    onPressed: loading ? null : load,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: const Color(0xFFF1F3FA),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.lightbulb_outline, color: Colors.indigo),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Vị trí được đánh số từ trái sang phải, từ trên xuống dưới. Dùng mũi tên để đổi thứ tự; xem trước lưới bên dưới.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? const Center(child: Text('Trang này chưa có nút món. Nhấn “Thêm nút món” để bắt đầu.'))
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth > 1000
                              ? 4
                              : constraints.maxWidth > 650
                                  ? 3
                                  : 2;
                          return GridView.builder(
                            itemCount: items.length,
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: columns,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 1.8,
                            ),
                            itemBuilder: (context, index) {
                              final item = items[index];
                              final color = colors[item['color']] ?? colors['indigo']!;
                              return Card(
                                key: ValueKey(item['id']),
                                clipBehavior: Clip.antiAlias,
                                child: Row(
                                  children: [
                                    Container(
                                      width: 12,
                                      color: color,
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text('Vị trí ${index + 1}', style: Theme.of(context).textTheme.labelSmall),
                                            const SizedBox(height: 4),
                                            Text(productName(item['product_id']),
                                                maxLines: 2, overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontWeight: FontWeight.w700)),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          tooltip: 'Lên trước',
                                          onPressed: index == 0 || saving ? null : () => move(index, -1),
                                          icon: const Icon(Icons.arrow_upward, size: 18),
                                        ),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          tooltip: 'Xuống sau',
                                          onPressed: index == items.length - 1 || saving ? null : () => move(index, 1),
                                          icon: const Icon(Icons.arrow_downward, size: 18),
                                        ),
                                      ],
                                    ),
                                    IconButton(
                                      tooltip: 'Gỡ khỏi trang bán',
                                      onPressed: saving ? null : () => remove(item),
                                      icon: const Icon(Icons.close, color: Colors.red),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
