import 'package:flutter/material.dart';

class DataTablePage extends StatefulWidget {
  final List<String> columns;
  final List<Map<String, Object?>> rows;
  final ValueChanged<String>? onSearch;
  final int rowsPerPage;

  const DataTablePage({
    super.key,
    required this.columns,
    required this.rows,
    this.onSearch,
    this.rowsPerPage = 10,
  });

  @override
  State<DataTablePage> createState() => _DataTablePageState();
}

class _DataTablePageState extends State<DataTablePage> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = search.text.trim().toLowerCase();
    final filtered = widget.rows
        .where((row) => q.isEmpty ||
            row.values.any((value) => '$value'.toLowerCase().contains(q)))
        .toList();

    return Column(
      children: [
        TextField(
          controller: search,
          onChanged: (value) {
            setState(() {});
            widget.onSearch?.call(value);
          },
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Tìm kiếm',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Card(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: PaginatedDataTable(
                columns: [
                  for (final column in widget.columns)
                    DataColumn(label: Text(column)),
                ],
                source: _RowsSource(filtered, widget.columns),
                rowsPerPage: widget.rowsPerPage,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RowsSource extends DataTableSource {
  final List<Map<String, Object?>> rows;
  final List<String> columns;

  _RowsSource(this.rows, this.columns);

  @override
  DataRow? getRow(int index) {
    if (index >= rows.length) return null;
    return DataRow(
      cells: [
        for (final column in columns)
          DataCell(Text('${rows[index][column] ?? ''}')),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => rows.length;

  @override
  int get selectedRowCount => 0;
}
