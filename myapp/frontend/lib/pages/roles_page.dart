import 'dart:convert';
import 'package:flutter/material.dart';
import '../core/api.dart';

class RolesPage extends StatefulWidget {
  const RolesPage({super.key});

  @override
  State<RolesPage> createState() => _RolesPageState();
}

class _RolesPageState extends State<RolesPage> {
  List<dynamic> roles = [];
  List<dynamic> permissions = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  List<int> _roleIds(dynamic value) {
    dynamic decoded = value;
    if (decoded is String) {
      try {
        decoded = jsonDecode(decoded);
      } catch (_) {
        return [];
      }
    }
    if (decoded is! List) return [];
    return decoded
        .map((item) => item is int ? item : int.tryParse('$item'))
        .whereType<int>()
        .toList();
  }

  Future<void> load() async {
    if (mounted) setState(() => loading = true);
    try {
      final data = await Api.get('/permissions') as Map;
      roles = data['roles'] is List ? data['roles'] as List : [];
      permissions = data['permissions'] is List ? data['permissions'] as List : [];
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> toggle(int roleId, int permissionId, bool enabled) async {
    try {
      await Api.put('/permissions/$roleId/$permissionId', {'enabled': enabled});
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ma trận phân quyền', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text('Bật/tắt quyền theo vai trò. Tài khoản ADMIN luôn có toàn quyền.'),
          const SizedBox(height: 16),
          Expanded(
            child: Card(
              child: Scrollbar(
                thumbVisibility: true,
                child: SingleChildScrollView(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                  columns: [
                    const DataColumn(label: Text('Quyền')),
                    for (final role in roles)
                      DataColumn(label: Text('${role['role_name'] ?? ''}')),
                  ],
                  rows: [
                    for (final permission in permissions)
                      DataRow(
                        cells: [
                          DataCell(
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('${permission['permission_name'] ?? ''}'),
                                Text(
                                  '${permission['permission_code'] ?? ''}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          for (final role in roles)
                            DataCell(
                              Checkbox(
                                value: role['role_name'] == 'ADMIN' ||
                                    _roleIds(permission['roles'])
                                        .contains(int.tryParse('${role['role_id']}')),
                                onChanged: role['role_name'] == 'ADMIN'
                                    ? null
                                    : (value) {
                                        final roleId = int.tryParse('${role['role_id']}');
                                        final permissionId =
                                            int.tryParse('${permission['permission_id']}');
                                        if (roleId != null && permissionId != null) {
                                          toggle(roleId, permissionId, value ?? false);
                                        }
                                      },
                              ),
                            ),
                        ],
                      ),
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
  }
}
