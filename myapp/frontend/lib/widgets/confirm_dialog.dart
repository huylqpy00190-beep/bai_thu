import 'package:flutter/material.dart';

Future<bool> confirmAction(BuildContext context, {required String title, String message = 'Bạn có chắc muốn thực hiện thao tác này?'}) async =>
    await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(title), content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xác nhận')),
      ],
    )) ?? false;
