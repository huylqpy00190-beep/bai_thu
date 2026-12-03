// backend/bin/server.dart
import 'dart:convert';
import 'dart:io';

import 'package:bcrypt/bcrypt.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:mysql1/mysql1.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';

final env = Platform.environment;

final secret = env['JWT_SECRET'] ?? 'dev-secret-dai-it-nhat-32-ky-tu-nhe';

final dbName = (() {
  final n = env['DB_NAME'] ?? 'restaurant_pos';
  return RegExp(r'^[A-Za-z0-9_]+$').hasMatch(n) ? n : 'restaurant_pos';
})();

// ======================= TIỆN ÍCH =======================

Response js(int code, Object body) => Response(
  code,
  body: jsonEncode(body),
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Object? _j(Object? v) {
  if (v == null || v is num || v is String || v is bool) return v;
  if (v is List) return v.map(_j).toList();
  if (v is Map) return v.map((key, value) => MapEntry(key.toString(), _j(value)));
  if (v is DateTime) return v.toIso8601String();
  if (v is Duration) {
    String t(int n) => n.toString().padLeft(2, '0');
    return '${t(v.inHours)}:${t(v.inMinutes % 60)}:${t(v.inSeconds % 60)}';
  }
  return v.toString(); // Blob (TEXT/JSON), Decimal...
}

Map<String, dynamic> toJson(Map<String, dynamic> m) =>
    m.map((k, v) => MapEntry(k, _j(v)));

Future<Map<String, dynamic>> readJson(Request r) async {
  final s = await r.readAsString();
  if (s.trim().isEmpty) return {};
  return jsonDecode(s) as Map<String, dynamic>;
}

// ======================= DATABASE =======================

class Db {
  final MySqlConnection connection;
  Future<void> _tail = Future.value();
  Db(this.connection);

  Future<T> _run<T>(Future<T> Function() f) {
    final run = _tail.then((_) => f());
    _tail = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<List<Map<String, dynamic>>> q(String sql,
      [List<Object?> p = const []]) =>
      _run(() async =>
          (await connection.query(sql, p)).map((r) => r.fields).toList());

  Future<int?> exec(String sql, [List<Object?> p = const []]) =>
      _run(() async => (await connection.query(sql, p)).insertId);
}

Future<Db> connect() async {
  final host = env['DB_HOST'] ?? 'localhost';
  final port = int.tryParse(env['DB_PORT'] ?? '3306') ?? 3306;
  final user = env['DB_USER'] ?? 'root';
  final pass = env['DB_PASS'] ?? '';

  for (var i = 0; i < 30; i++) {
    try {
      // Database được tạo bởi MySQL service; tài khoản ứng dụng chỉ cần quyền trên database này.
      final conn = await MySqlConnection.connect(ConnectionSettings(
        host: host,
        port: port,
        user: user,
        password: pass,
        db: dbName,
        characterSet: CharacterSet.UTF8MB4,
      ));
      print('Đã kết nối MySQL thành công! Database: $dbName');
      return Db(conn);
    } catch (e) {
      print('Đang chờ MySQL... ($e)');
      await Future.delayed(const Duration(seconds: 3));
    }
  }
  throw Exception('Không kết nối được MySQL');
}

Future<void> initDatabase(Db db) async {
  print('Đang khởi tạo database...');

  final tables = <String>[
    '''CREATE TABLE IF NOT EXISTS roles (
      role_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      role_name VARCHAR(50) NOT NULL UNIQUE,
      description VARCHAR(255)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS users (
      user_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      full_name VARCHAR(150) NOT NULL,
      email VARCHAR(150) NOT NULL UNIQUE,
      password_hash VARCHAR(255) NOT NULL,
      phone VARCHAR(20),
      is_active BOOLEAN DEFAULT TRUE,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS permissions (
      permission_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      permission_code VARCHAR(100) NOT NULL UNIQUE,
      permission_name VARCHAR(150) NOT NULL
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS user_roles (
      user_id BIGINT NOT NULL,
      role_id BIGINT NOT NULL,
      PRIMARY KEY (user_id, role_id),
      FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
      FOREIGN KEY (role_id) REFERENCES roles(role_id) ON DELETE CASCADE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS role_permissions (
      role_id BIGINT NOT NULL,
      permission_id BIGINT NOT NULL,
      PRIMARY KEY (role_id, permission_id),
      FOREIGN KEY (role_id) REFERENCES roles(role_id) ON DELETE CASCADE,
      FOREIGN KEY (permission_id) REFERENCES permissions(permission_id) ON DELETE CASCADE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS tax_rates (
      tax_rate_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      tax_name VARCHAR(100) NOT NULL,
      tax_percent DECIMAL(5,2) NOT NULL DEFAULT 0,
      is_active BOOLEAN DEFAULT TRUE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS categories (
      category_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      category_name VARCHAR(150) NOT NULL,
      parent_id BIGINT NULL,
      food_type ENUM('FOOD','DRINK','OTHER') DEFAULT 'FOOD',
      tax_rate_id BIGINT NULL,
      description TEXT,
      is_active BOOLEAN DEFAULT TRUE,
      FOREIGN KEY (parent_id) REFERENCES categories(category_id) ON DELETE SET NULL,
      FOREIGN KEY (tax_rate_id) REFERENCES tax_rates(tax_rate_id) ON DELETE SET NULL
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS products (
      product_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      category_id BIGINT NOT NULL,
      product_name VARCHAR(200) NOT NULL,
      product_code VARCHAR(50) UNIQUE,
      description TEXT,
      price DECIMAL(15,2) NOT NULL DEFAULT 0,
      cost_price DECIMAL(15,2) DEFAULT 0,
      stock_quantity DECIMAL(12,2) DEFAULT 0,
      low_stock_threshold DECIMAL(12,2) DEFAULT 0,
      image_url VARCHAR(500),
      is_available BOOLEAN DEFAULT TRUE,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
      FOREIGN KEY (category_id) REFERENCES categories(category_id)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS table_areas (
      area_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      area_name VARCHAR(100) NOT NULL,
      description VARCHAR(255)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS dining_tables (
      table_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      area_id BIGINT NOT NULL,
      table_name VARCHAR(50) NOT NULL,
      capacity INT DEFAULT 4,
      status ENUM('AVAILABLE','OCCUPIED','RESERVED','DISABLED') DEFAULT 'AVAILABLE',
      FOREIGN KEY (area_id) REFERENCES table_areas(area_id),
      UNIQUE (area_id, table_name)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS customers (
      customer_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      full_name VARCHAR(150) NOT NULL,
      phone VARCHAR(20) UNIQUE,
      email VARCHAR(150),
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS orders (
      order_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      order_code VARCHAR(50) NOT NULL UNIQUE,
      table_id BIGINT NULL,
      customer_id BIGINT NULL,
      cashier_id BIGINT NOT NULL,
      subtotal DECIMAL(15,2) DEFAULT 0,
      tax_amount DECIMAL(15,2) DEFAULT 0,
      discount_amount DECIMAL(15,2) DEFAULT 0,
      total_amount DECIMAL(15,2) DEFAULT 0,
      status ENUM('OPEN','CONFIRMED','PREPARING','SERVED','COMPLETED','CANCELLED') DEFAULT 'OPEN',
      note TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      completed_at DATETIME NULL,
      INDEX (created_at), INDEX (status),
      FOREIGN KEY (table_id) REFERENCES dining_tables(table_id),
      FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
      FOREIGN KEY (cashier_id) REFERENCES users(user_id)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS order_items (
      order_item_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      order_id BIGINT NOT NULL,
      product_id BIGINT NOT NULL,
      product_name VARCHAR(200) NOT NULL,
      quantity DECIMAL(10,2) NOT NULL DEFAULT 1,
      unit_price DECIMAL(15,2) NOT NULL,
      tax_percent DECIMAL(5,2) DEFAULT 0,
      discount_amount DECIMAL(15,2) DEFAULT 0,
      total_price DECIMAL(15,2) NOT NULL,
      status ENUM('NEW','PREPARING','SERVED','CANCELLED') DEFAULT 'NEW',
      note TEXT,
      FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE,
      FOREIGN KEY (product_id) REFERENCES products(product_id)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS payment_methods (
      method_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      method_name VARCHAR(100) NOT NULL,
      is_active BOOLEAN DEFAULT TRUE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS payments (
      payment_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      order_id BIGINT NOT NULL,
      method_id BIGINT NOT NULL,
      amount DECIMAL(15,2) NOT NULL,
      status ENUM('PENDING','SUCCESS','FAILED','REFUNDED') DEFAULT 'PENDING',
      transaction_code VARCHAR(150),
      paid_at DATETIME NULL,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (order_id) REFERENCES orders(order_id),
      FOREIGN KEY (method_id) REFERENCES payment_methods(method_id)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS void_reasons (
      reason_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      reason_name VARCHAR(150) NOT NULL,
      is_active BOOLEAN DEFAULT TRUE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS activity_logs (
      log_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      user_id BIGINT NULL,
      action VARCHAR(100) NOT NULL,
      entity_type VARCHAR(100),
      entity_id BIGINT,
      details JSON,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE SET NULL
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS store_settings (
      setting_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      setting_key VARCHAR(100) NOT NULL UNIQUE,
      setting_value TEXT,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
    ) ENGINE=InnoDB''',

    // ---- bảng bổ sung ----
    '''CREATE TABLE IF NOT EXISTS product_images (
      image_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      product_id BIGINT NOT NULL,
      url VARCHAR(500) NOT NULL,
      sort_order INT DEFAULT 0,
      FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS spices (
      spice_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      spice_name VARCHAR(100) NOT NULL,
      extra_price DECIMAL(15,2) DEFAULT 0,
      is_active BOOLEAN DEFAULT TRUE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS product_spices (
      product_id BIGINT NOT NULL,
      spice_id BIGINT NOT NULL,
      PRIMARY KEY (product_id, spice_id),
      FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE,
      FOREIGN KEY (spice_id) REFERENCES spices(spice_id) ON DELETE CASCADE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS item_notes (
      note_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      content VARCHAR(200) NOT NULL
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS sale_screen_layout (
      layout_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      product_id BIGINT NOT NULL,
      page_no INT DEFAULT 1,
      position INT DEFAULT 0,
      color VARCHAR(10),
      UNIQUE (page_no, position),
      FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS happy_hours (
      happy_hour_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      name VARCHAR(100) NOT NULL,
      start_time TIME NOT NULL,
      end_time TIME NOT NULL,
      weekdays VARCHAR(20) DEFAULT '1,2,3,4,5,6,7',
      discount_percent DECIMAL(5,2) DEFAULT 0,
      is_active BOOLEAN DEFAULT TRUE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS happy_hour_products (
      happy_hour_id BIGINT NOT NULL,
      product_id BIGINT NOT NULL,
      PRIMARY KEY (happy_hour_id, product_id),
      FOREIGN KEY (happy_hour_id) REFERENCES happy_hours(happy_hour_id) ON DELETE CASCADE,
      FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS coupons (
      coupon_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      code VARCHAR(30) NOT NULL UNIQUE,
      discount_type ENUM('PERCENT','AMOUNT') NOT NULL,
      discount_value DECIMAL(15,2) NOT NULL,
      min_order DECIMAL(15,2) DEFAULT 0,
      start_date DATE NULL,
      end_date DATE NULL,
      max_uses INT DEFAULT 0,
      used_count INT DEFAULT 0,
      is_active BOOLEAN DEFAULT TRUE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS coupon_usages (
      usage_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      coupon_id BIGINT NOT NULL,
      order_id BIGINT NOT NULL,
      customer_id BIGINT NULL,
      used_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (coupon_id) REFERENCES coupons(coupon_id),
      FOREIGN KEY (order_id) REFERENCES orders(order_id),
      FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS order_item_voids (
      void_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      order_item_id BIGINT NOT NULL,
      reason_id BIGINT NULL,
      quantity DECIMAL(10,2) NOT NULL,
      user_id BIGINT NULL,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (order_item_id) REFERENCES order_items(order_item_id),
      FOREIGN KEY (reason_id) REFERENCES void_reasons(reason_id),
      FOREIGN KEY (user_id) REFERENCES users(user_id)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS refunds (
      refund_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      payment_id BIGINT NOT NULL,
      amount DECIMAL(15,2) NOT NULL,
      reason_id BIGINT NULL,
      user_id BIGINT NULL,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (payment_id) REFERENCES payments(payment_id),
      FOREIGN KEY (reason_id) REFERENCES void_reasons(reason_id),
      FOREIGN KEY (user_id) REFERENCES users(user_id)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS inventory_transactions (
      txn_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      product_id BIGINT NOT NULL,
      change_qty DECIMAL(12,2) NOT NULL,
      txn_type ENUM('IN','OUT','ADJUST','SALE') NOT NULL,
      order_id BIGINT NULL,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (product_id) REFERENCES products(product_id)
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS devices (
      device_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      device_name VARCHAR(100) NOT NULL,
      device_type VARCHAR(30),
      ip_address VARCHAR(50),
      is_active BOOLEAN DEFAULT TRUE
    ) ENGINE=InnoDB''',

    '''CREATE TABLE IF NOT EXISTS backup_logs (
      backup_id BIGINT AUTO_INCREMENT PRIMARY KEY,
      action ENUM('EXPORT','IMPORT') NOT NULL,
      path VARCHAR(300),
      status VARCHAR(20),
      created_by BIGINT NULL,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP
    ) ENGINE=InnoDB''',
  ];

  for (var i = 0; i < tables.length; i++) {
    await db.q(tables[i]);
  }
  print('Đã tạo/kiểm tra ${tables.length} bảng');
}

// ======================= SEED =======================

Future<void> seed(Db db) async {
  for (final r in ['ADMIN', 'MANAGER', 'CASHIER']) {
    await db.exec('INSERT IGNORE INTO roles(role_name) VALUES(?)', [r]);
  }

  const permissionDefs = <List<String>>[
    ['dashboard.read','Xem tổng quan'],
    ['products.read','Xem mặt hàng'], ['products.write','Sửa mặt hàng'],
    ['categories.read','Xem nhóm hàng'], ['categories.write','Sửa nhóm hàng'],
    ['tax-rates.read','Xem thuế'], ['tax-rates.write','Sửa thuế'],
    ['spices.read','Xem gia vị'], ['spices.write','Sửa gia vị'],
    ['layout.read','Xem màn hình bán'], ['layout.write','Sửa màn hình bán'],
    ['happy-hours.read','Xem giờ vàng'], ['happy-hours.write','Sửa giờ vàng'],
    ['item-notes.read','Xem ghi chú món'], ['item-notes.write','Sửa ghi chú món'],
    ['areas.read','Xem khu vực'], ['areas.write','Sửa khu vực'],
    ['tables.read','Xem bàn'], ['tables.write','Sửa bàn'],
    ['void-reasons.read','Xem lý do xóa trả'], ['void-reasons.write','Sửa lý do xóa trả'],
    ['orders.read','Xem đơn bán'], ['range.read','Xem tổng kết khoảng'], ['monthly.read','Xem tổng kết tháng'],
    ['payments.read','Xem thanh toán'], ['devices.read','Xem thiết bị'], ['devices.write','Sửa thiết bị'],
    ['customers.read','Xem khách hàng'], ['customers.write','Sửa khách hàng'],
    ['coupons.read','Xem mã giảm giá'], ['coupons.write','Sửa mã giảm giá'],
  ];
  for(final p in permissionDefs) {
    await db.exec('INSERT IGNORE INTO permissions(permission_code,permission_name) VALUES(?,?)',p);
  }
  await db.exec('''INSERT IGNORE INTO role_permissions(role_id,permission_id)
    SELECT r.role_id,p.permission_id FROM roles r JOIN permissions p
    WHERE r.role_name='CASHIER' AND p.permission_code IN
    ('dashboard.read','products.read','categories.read','spices.read','layout.read',
     'happy-hours.read','item-notes.read','areas.read','tables.read','orders.read')''');

  if ((await db.q('SELECT COUNT(*) c FROM payment_methods')).first['c'] == 0) {
    for (final m in ['Tiền mặt', 'Thẻ', 'Chuyển khoản', 'MoMo']) {
      await db.exec('INSERT INTO payment_methods(method_name) VALUES(?)', [m]);
    }
  }

  if ((await db.q('SELECT COUNT(*) c FROM tax_rates')).first['c'] == 0) {
    for (final t in [
      ['VAT 0%', 0],
      ['VAT 8%', 8],
      ['VAT 10%', 10],
    ]) {
      await db.exec(
          'INSERT INTO tax_rates(tax_name,tax_percent) VALUES(?,?)', t);
    }
  }

  final email = (env['ADMIN_EMAIL'] ?? '').trim().toLowerCase();
  final pw = env['ADMIN_PASSWORD'] ?? '';
  if (email.isEmpty || pw.length < 6) {
    print('Bỏ qua seed Admin (thiếu ADMIN_EMAIL / ADMIN_PASSWORD)');
    return;
  }

  final has = await db.q('''
    SELECT 1 FROM user_roles ur JOIN roles r ON r.role_id = ur.role_id
    WHERE r.role_name = 'ADMIN' LIMIT 1''');
  if (has.isNotEmpty) return;

  final uid = await db.exec(
    'INSERT INTO users(full_name,email,password_hash) VALUES(?,?,?)',
    ['Quản trị viên', email, BCrypt.hashpw(pw, BCrypt.gensalt())],
  );
  await db.exec(
    'INSERT INTO user_roles(user_id,role_id) '
        "SELECT ?, role_id FROM roles WHERE role_name='ADMIN'",
    [uid],
  );
  print('Đã tạo tài khoản Admin: $email');
}

// ======================= AUTH =======================

Middleware auth() => (inner) => (req) {
  final p = req.url.path;
  if (p == 'login' || p == 'register' || req.method == 'OPTIONS') return inner(req);
  Map user;
  try {
    final t =
    (req.headers['authorization'] ?? '').replaceFirst('Bearer ', '');
    user = JWT.verify(t, SecretKey(secret)).payload as Map;
  } catch (_) {
    return js(401, {'error': 'Chưa đăng nhập'});
  }
  return inner(req.change(context: {'user': user}));
};

Future<bool> canWrite(Request r, Db db) async {
  final role = (r.context['user'] as Map)['role']?.toString() ?? '';
  if (role == 'ADMIN' || role == 'MANAGER') return true;
  final segment = r.url.pathSegments.isEmpty ? '' : r.url.pathSegments.first;
  final permission = await db.q('''SELECT 1 FROM role_permissions rp
    JOIN roles ro ON ro.role_id=rp.role_id
    JOIN permissions p ON p.permission_id=rp.permission_id
    WHERE ro.role_name=? AND p.permission_code=? LIMIT 1''',[role,'$segment.write']);
  return permission.isNotEmpty;
}
Future<bool> canRead(Request r, Db db, String code) async {
  final role=(r.context['user'] as Map)['role']?.toString() ?? '';
  if(role=='ADMIN'||role=='MANAGER')return true;
  final rows=await db.q('''SELECT 1 FROM role_permissions rp
    JOIN roles ro ON ro.role_id=rp.role_id
    JOIN permissions p ON p.permission_id=rp.permission_id
    WHERE ro.role_name=? AND p.permission_code=? LIMIT 1''',[role,'$code.read']);
  return rows.isNotEmpty;
}

// ======================= CRUD DÙNG CHUNG =======================

void crud(Router r, Db db, String path, String table, String pk,
    List<String> cols,
    {String? search}) {
  r.get('/$path', (Request req) async {
    if (!await canRead(req, db, path)) return js(403, {'error':'Không đủ quyền xem dữ liệu'});
    final q = req.url.queryParameters['q'] ?? '';
    final rows = (q.isEmpty || search == null)
        ? await db.q(
        'SELECT *, $pk AS id FROM $table ORDER BY $pk DESC LIMIT 500')
        : await db.q(
        'SELECT *, $pk AS id FROM $table WHERE $search LIKE ? '
            'ORDER BY $pk DESC LIMIT 500',
        ['%$q%']);
    return js(200, rows.map(toJson).toList());
  });

  r.post('/$path', (Request req) async {
    if (!await canWrite(req, db)) return js(403, {'error': 'Không đủ quyền'});
    try {
      final b = await readJson(req);
      final use = cols.where(b.containsKey).toList();
      if (use.isEmpty) return js(400, {'error': 'Thiếu dữ liệu'});
      final id = await db.exec(
          'INSERT INTO $table(${use.join(',')}) '
              'VALUES(${use.map((_) => '?').join(',')})',
          use.map((c) => b[c]).toList());
      return js(201, {'id': id});
    } catch (e) {
      return js(400, {'error': 'Không lưu được: $e'});
    }
  });

  r.put('/$path/<id>', (Request req, String id) async {
    if (!await canWrite(req, db)) return js(403, {'error': 'Không đủ quyền'});
    try {
      final b = await readJson(req);
      final use = cols.where(b.containsKey).toList();
      if (use.isEmpty) return js(400, {'error': 'Thiếu dữ liệu'});
      await db.exec(
          'UPDATE $table SET ${use.map((c) => '$c=?').join(',')} WHERE $pk=?',
          [...use.map((c) => b[c]), int.parse(id)]);
      return js(200, {'message': 'Đã cập nhật'});
    } catch (e) {
      return js(400, {'error': 'Không cập nhật được: $e'});
    }
  });

  r.delete('/$path/<id>', (Request req, String id) async {
    if (!await canWrite(req, db)) return js(403, {'error': 'Không đủ quyền'});
    try {
      final body = await readJson(req);
      final reason = (body['reason'] ?? '').toString().trim();
      if (reason.length < 3) return js(400, {'error': 'Vui lòng nhập lý do xóa (ít nhất 3 ký tự)'});
      final entityId = int.parse(id);
      await db.exec('DELETE FROM $table WHERE $pk=?', [entityId]);
      final user = req.context['user'] as Map;
      try {
        await db.exec(
          'INSERT INTO activity_logs(user_id,action,entity_type,entity_id,details) VALUES(?,?,?,?,?)',
          [int.tryParse('${user['id']}'), 'DELETE', path, entityId, jsonEncode({'reason': reason})],
        );
      } catch (e) {
        print('Không ghi được nhật ký xóa: $e');
      }
      return js(200, {'message': 'Đã xóa', 'reason': reason});
    } catch (_) {
      return js(409, {'error': 'Dữ liệu đang được sử dụng hoặc ID không hợp lệ; chưa xóa được'});
    }
  });
}

// ======================= MAIN =======================

Future<void> main() async {
  final db = await connect();
  await initDatabase(db);
  await seed(db);

  final router = Router();

  // ---------- ĐĂNG KÝ / ĐĂNG NHẬP ----------
  router.post('/register', (Request r) async {
    try {
      final b=await readJson(r);
      final name=(b['name']??'').toString().trim();
      final email=(b['email']??'').toString().trim().toLowerCase();
      final password=(b['password']??'').toString();
      if(name.length<2||name.length>150)return js(400,{'error':'Tên phải có từ 2 đến 150 ký tự'});
      if(!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)||email.length>150)return js(400,{'error':'Email không hợp lệ'});
      if(password.length<8)return js(400,{'error':'Mật khẩu cần tối thiểu 8 ký tự'});
      final id=await db.exec('INSERT INTO users(full_name,email,password_hash) VALUES(?,?,?)',
        [name,email,BCrypt.hashpw(password,BCrypt.gensalt())]);
      await db.exec("INSERT INTO user_roles(user_id,role_id) SELECT ?,role_id FROM roles WHERE role_name='CASHIER'",[id]);
      final token=JWT({'id':'$id','role':'CASHIER'}).sign(SecretKey(secret),expiresIn:const Duration(days:7));
      return js(201,{'token':token,'name':name,'role':'CASHIER'});
    } catch(e) {
      final message=e.toString().contains('Duplicate')?'Email này đã được đăng ký':'Không tạo được tài khoản';
      return js(409,{'error':message});
    }
  });

  router.post('/login', (Request r) async {
    try {
      final b = await readJson(r);
      final email = (b['email'] ?? '').toString().trim().toLowerCase();
      final pw = (b['password'] ?? '').toString();

      final res = await db.q('''
        SELECT u.user_id, u.full_name, u.password_hash, u.is_active,
          (SELECT r.role_name FROM user_roles ur
            JOIN roles r ON r.role_id = ur.role_id
            WHERE ur.user_id = u.user_id LIMIT 1) AS role
        FROM users u WHERE u.email = ?''', [email]);

      if (res.isEmpty ||
          res.first['is_active'] == 0 ||
          !BCrypt.checkpw(pw, res.first['password_hash'].toString())) {
        return js(401, {'error': 'Sai email hoặc mật khẩu'});
      }

      final role = (res.first['role'] ?? 'CASHIER').toString();
      final token = JWT({'id': res.first['user_id'].toString(), 'role': role})
          .sign(SecretKey(secret), expiresIn: const Duration(days: 7));

      return js(200, {
        'token': token,
        'name': res.first['full_name'],
        'role': role,
      });
    } catch (e) {
      print('Login error: $e');
      return js(500, {'error': 'Lỗi máy chủ khi đăng nhập'});
    }
  });

  // ---------- THÔNG TIN NGƯỜI DÙNG ----------
  router.get('/me', (Request r) async {
    final u = r.context['user'] as Map;
    final res = await db.q(
        'SELECT full_name, email FROM users WHERE user_id = ?',
        [int.tryParse(u['id'].toString()) ?? 0]);
    if (res.isEmpty) return js(401, {'error': 'Không tồn tại người dùng'});
    return js(200, {
      'name': res.first['full_name'],
      'email': res.first['email'],
      'role': u['role'],
    });
  });

  // ---------- QUẢN LÝ HÀNG ----------
  crud(router, db, 'tax-rates', 'tax_rates', 'tax_rate_id',
      ['tax_name', 'tax_percent', 'is_active']);
  crud(router, db, 'categories', 'categories', 'category_id',
      ['category_name', 'parent_id', 'food_type', 'tax_rate_id', 'description', 'is_active'],
      search: 'category_name');
  crud(router, db, 'products', 'products', 'product_id', [
    'category_id', 'product_name', 'product_code', 'description', 'price',
    'cost_price', 'stock_quantity', 'image_url', 'is_available'
  ], search: 'product_name');
  crud(router, db, 'spices', 'spices', 'spice_id',
      ['spice_name', 'extra_price', 'is_active']);
  crud(router, db, 'item-notes', 'item_notes', 'note_id', ['content']);
  router.put('/layout/reorder', (Request r) async {
    if (!await canWrite(r, db)) return js(403, {'error': 'Không đủ quyền sắp xếp màn hình bán'});
    try {
      final body = await readJson(r);
      final pageNo = int.tryParse('${body['page_no']}');
      final rawIds = body['ids'];
      if (pageNo == null || pageNo < 1 || rawIds is! List) {
        return js(400, {'error': 'Dữ liệu trang hoặc thứ tự không hợp lệ'});
      }
      final ids = rawIds.map((value) => int.tryParse('$value')).toList();
      if (ids.any((id) => id == null) || ids.toSet().length != ids.length) {
        return js(400, {'error': 'Danh sách nút bị trùng hoặc có ID không hợp lệ'});
      }
      final existingRows = await db.q(
          'SELECT layout_id FROM sale_screen_layout WHERE page_no=? ORDER BY position', [pageNo]);
      final existing = existingRows.map((row) => int.parse('${row['layout_id']}')).toSet();
      if (existing.length != ids.length || !existing.containsAll(ids.whereType<int>())) {
        return js(400, {'error': 'Danh sách nút đã thay đổi. Tải lại trang rồi thử lại'});
      }
      for (var i = 0; i < ids.length; i++) {
        await db.exec('UPDATE sale_screen_layout SET position=? WHERE layout_id=?',
            [1000000 + i, ids[i]]);
      }
      for (var i = 0; i < ids.length; i++) {
        await db.exec('UPDATE sale_screen_layout SET position=? WHERE layout_id=?',
            [i + 1, ids[i]]);
      }
      return js(200, {'message': 'Đã lưu thứ tự nút bán hàng'});
    } catch (_) {
      return js(400, {'error': 'Không thể lưu thứ tự nút bán hàng'});
    }
  });
  crud(router, db, 'layout', 'sale_screen_layout', 'layout_id',
      ['product_id', 'page_no', 'position', 'color']);
  crud(router, db, 'happy-hours', 'happy_hours', 'happy_hour_id',
      ['name', 'start_time', 'end_time', 'weekdays', 'discount_percent', 'is_active']);
  crud(router, db, 'areas', 'table_areas', 'area_id',
      ['area_name', 'description']);
  crud(router, db, 'tables', 'dining_tables', 'table_id',
      ['area_id', 'table_name', 'capacity', 'status']);

  // ---------- BÁO CÁO / QUẢN TRỊ ----------
  crud(router, db, 'void-reasons', 'void_reasons', 'reason_id',
      ['reason_name', 'is_active']);
  crud(router, db, 'customers', 'customers', 'customer_id',
      ['full_name', 'phone', 'email'],
      search: 'full_name');
  crud(router, db, 'coupons', 'coupons', 'coupon_id', [
    'code', 'discount_type', 'discount_value', 'min_order', 'start_date',
    'end_date', 'max_uses', 'is_active'
  ]);
  crud(router, db, 'devices', 'devices', 'device_id',
      ['device_name', 'device_type', 'ip_address', 'is_active']);
  crud(router, db, 'roles', 'roles', 'role_id', ['role_name', 'description']);


  // ---------- QUẢN LÝ NHÂN VIÊN ----------
  bool isAdmin(Request r) => (r.context['user'] as Map)['role'] == 'ADMIN';

  router.get('/employees', (Request r) async {
    if (!isAdmin(r)) return js(403, {'error':'Chỉ ADMIN được quản lý nhân viên'});
    final rows = await db.q('''
      SELECT u.user_id AS id,u.full_name,u.email,u.phone,u.is_active,
        COALESCE((SELECT ro.role_name FROM user_roles ur JOIN roles ro ON ro.role_id=ur.role_id
          WHERE ur.user_id=u.user_id LIMIT 1),'CASHIER') AS role
      FROM users u ORDER BY u.user_id DESC''');
    return js(200, rows.map(toJson).toList());
  });

  router.post('/employees', (Request r) async {
    if (!isAdmin(r)) return js(403, {'error':'Chỉ ADMIN được thêm nhân viên'});
    try {
      final b=await readJson(r);
      final name=(b['full_name']??'').toString().trim();
      final email=(b['email']??'').toString().trim().toLowerCase();
      final password=(b['password']??'').toString();
      final role=(b['role']??'CASHIER').toString().toUpperCase();
      final phone=(b['phone']??'').toString().trim();
      if(name.length<2||name.length>150)return js(400,{'error':'Họ tên cần từ 2 đến 150 ký tự'});
      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email) || email.length > 150) {
        return js(400, {'error': 'Email chưa đúng định dạng'});
      }
      if (password.length < 8) return js(400, {'error': 'Mật khẩu cần tối thiểu 8 ký tự'});
      if (!['ADMIN', 'MANAGER', 'CASHIER'].contains(role)) {
        return js(400, {'error': 'Chọn vai trò ADMIN, MANAGER hoặc CASHIER'});
      }
      if (phone.isNotEmpty && !RegExp(r'^\+?[0-9() .-]{8,20}$').hasMatch(phone)) {
        return js(400, {'error': 'Số điện thoại chưa đúng định dạng'});
      }
      final uid=await db.exec('INSERT INTO users(full_name,email,password_hash,phone) VALUES(?,?,?,?)',
        [name,email,BCrypt.hashpw(password,BCrypt.gensalt()),phone.isEmpty?null:phone]);
      await db.exec('INSERT INTO user_roles(user_id,role_id) SELECT ?,role_id FROM roles WHERE role_name=?',[uid,role]);
      return js(201,{'id':uid,'message':'Đã tạo tài khoản nhân viên'});
    } catch(e) {
      final message=e.toString().contains('Duplicate')?'Email này đã được sử dụng':'Không tạo được nhân viên';
      return js(409,{'error':message});
    }
  });

  // ---------- CẤU HÌNH CỬA HÀNG ----------
  router.get('/settings', (Request r) async {
    if(!await canRead(r,db,'settings'))return js(403,{'error':'Không đủ quyền xem cấu hình'});
    final rows = await db.q('SELECT setting_key, setting_value FROM store_settings');
    return js(200, {for (final row in rows) row['setting_key']: row['setting_value']});
  });
  router.put('/settings', (Request r) async {
    if (!await canWrite(r, db)) return js(403, {'error': 'Không đủ quyền'});
    final body = await readJson(r);
    const allowed = ['store_name','address','phone','email','tax_code','currency','receipt_footer'];
    for (final key in allowed) {
      if (body.containsKey(key)) {
        await db.exec('''INSERT INTO store_settings(setting_key,setting_value) VALUES(?,?)
          ON DUPLICATE KEY UPDATE setting_value=VALUES(setting_value)''',
          [key, body[key]?.toString() ?? '']);
      }
    }
    return js(200, {'message':'Đã lưu cấu hình'});
  });

  // ---------- MA TRẬN PHÂN QUYỀN ----------
  router.get('/permissions', (Request r) async {
    if ((r.context['user'] as Map)['role'] != 'ADMIN') return js(403, {'error':'Chỉ ADMIN được quản lý phân quyền'});
    final roles = await db.q('SELECT role_id, role_name FROM roles ORDER BY role_id');
    final permissions = await db.q('''SELECT p.permission_id,p.permission_code,p.permission_name,
      COALESCE(JSON_ARRAYAGG(rp.role_id), JSON_ARRAY()) AS role_ids
      FROM permissions p LEFT JOIN role_permissions rp ON rp.permission_id=p.permission_id
      GROUP BY p.permission_id ORDER BY p.permission_code''');
    final normalized = <Map<String,dynamic>>[];
    for (final p in permissions) {
      final ids = await db.q('SELECT role_id FROM role_permissions WHERE permission_id=?',[p['permission_id']]);
      normalized.add({...p,'roles':ids.map((e)=>e['role_id']).toList()});
    }
    return js(200, {'roles':roles.map(toJson).toList(),'permissions':normalized.map(toJson).toList()});
  });
  router.put('/permissions/<role>/<permission>', (Request r,String role,String permission) async {
    if ((r.context['user'] as Map)['role'] != 'ADMIN') return js(403, {'error':'Chỉ ADMIN được phân quyền'});
    final body=await readJson(r);
    final rid=int.tryParse(role), pid=int.tryParse(permission);
    if(rid==null||pid==null)return js(400,{'error':'ID không hợp lệ'});
    if(body['enabled']==true) {
      await db.exec('INSERT IGNORE INTO role_permissions(role_id,permission_id) VALUES(?,?)',[rid,pid]);
    } else {
      await db.exec('DELETE FROM role_permissions WHERE role_id=? AND permission_id=?',[rid,pid]);
    }
    return js(200,{'message':'Đã cập nhật quyền'});
  });

  // ---------- SAO LƯU / KHÔI PHỤC ----------
  bool adminOnly(Request r) => (r.context['user'] as Map)['role']=='ADMIN';
  Map<String,String> mysqlEnv() => {...env,'MYSQL_PWD':env['DB_PASS'] ?? ''};
  List<String> mysqlArgs() => ['-h',env['DB_HOST'] ?? 'db','-P',env['DB_PORT'] ?? '3306','-u',env['DB_USER'] ?? 'root',dbName];
  router.get('/backups', (Request r) async {
    if(!adminOnly(r))return js(403,{'error':'Chỉ ADMIN được truy cập sao lưu'});
    final dir=Directory('/backups');
    if(!await dir.exists()) await dir.create(recursive:true);
    final items=<Map<String,dynamic>>[];
    await for(final f in dir.list()) {
      if(f is File && f.path.toLowerCase().endsWith('.sql')) {
        final stat=await f.stat();
        items.add({'file':f.uri.pathSegments.last,'size':'${(stat.size/1024).toStringAsFixed(1)} KB','created_at':stat.modified.toIso8601String()});
      }
    }
    items.sort((a,b)=>'${b['created_at']}'.compareTo('${a['created_at']}'));
    return js(200,items);
  });
  router.post('/backups', (Request r) async {
    if(!adminOnly(r))return js(403,{'error':'Chỉ ADMIN được sao lưu'});
    try {
      final dir=Directory('/backups'); await dir.create(recursive:true);
      final name='restaurant_${DateTime.now().toUtc().toIso8601String().replaceAll(':','-').replaceAll('.','-')}.sql';
      final result=await Process.run('mysqldump',mysqlArgs(),environment:mysqlEnv());
      if(result.exitCode!=0)return js(500,{'error':'mysqldump thất bại: ${result.stderr}'});
      await File('${dir.path}/$name').writeAsString(result.stdout as String);
      return js(201,{'file':name});
    } catch(e) { return js(500,{'error':'Không tạo được sao lưu: $e'}); }
  });
  router.post('/backups/restore', (Request r) async {
    if(!adminOnly(r))return js(403,{'error':'Chỉ ADMIN được khôi phục'});
    try {
      final name=(await readJson(r))['file']?.toString() ?? '';
      if(!RegExp(r'^restaurant_[A-Za-z0-9T_-]+\.sql$').hasMatch(name))return js(400,{'error':'Tên tệp không hợp lệ'});
      final file=File('/backups/$name');
      if(!await file.exists())return js(404,{'error':'Không tìm thấy bản sao lưu'});
      final process=await Process.start('mysql',mysqlArgs(),environment:mysqlEnv());
      final stdoutFuture=utf8.decoder.bind(process.stdout).join();
      final stderrFuture=utf8.decoder.bind(process.stderr).join();
      await process.stdin.addStream(file.openRead());
      await process.stdin.close();
      final exitCode=await process.exitCode;
      final stderr=await stderrFuture;
      await stdoutFuture;
      if(exitCode!=0)return js(500,{'error':'Khôi phục thất bại: $stderr'});
      return js(200,{'message':'Đã khôi phục dữ liệu'});
    } catch(e) { return js(500,{'error':'Không khôi phục được: $e'}); }
  });

  // ---------- DASHBOARD ----------
  router.get('/dashboard/summary', (Request r) async {
    if(!await canRead(r,db,'dashboard'))return js(403,{'error':'Không đủ quyền xem tổng quan'});
    final params=r.url.queryParameters;
    final from=params['from'] ?? DateTime.now().toIso8601String().substring(0,10);
    final to=params['to'] ?? from;
    final summary=await db.q('''SELECT COALESCE(SUM(total_amount),0) revenue,COUNT(*) orders,
      COALESCE(AVG(total_amount),0) average_order FROM orders
      WHERE status='COMPLETED' AND DATE(created_at) BETWEEN ? AND ?''',[from,to]);
    final cust=await db.q('SELECT COUNT(*) c FROM customers');
    final daily=await db.q('''SELECT DATE(created_at) day,SUM(total_amount) revenue
      FROM orders WHERE status='COMPLETED' AND DATE(created_at) BETWEEN ? AND ?
      GROUP BY DATE(created_at) ORDER BY day''',[from,to]);
    final top=await db.q('''SELECT oi.product_name name,SUM(oi.quantity) qty
      FROM order_items oi JOIN orders o ON o.order_id=oi.order_id
      WHERE o.status='COMPLETED' AND DATE(o.created_at) BETWEEN ? AND ?
      GROUP BY oi.product_id,oi.product_name ORDER BY qty DESC LIMIT 5''',[from,to]);
    return js(200,{'revenue':summary.first['revenue'].toString(),
      'orders':summary.first['orders'],'average_order':summary.first['average_order'].toString(),
      'customers':cust.first['c'],'daily':daily.map(toJson).toList(),'top':top.map(toJson).toList()});
  });

  // ---------- THỐNG KÊ BÁO CÁO ----------
  router.get('/reports/orders', (Request r) async {
    if(!await canRead(r,db,'orders'))return js(403,{'error':'Không đủ quyền xem đơn bán'});
    final p = r.url.queryParameters;
    final rows = await db.q('''
      SELECT order_id AS id, order_code, total_amount AS total, status, created_at
      FROM orders WHERE DATE(created_at) BETWEEN ? AND ?
      ORDER BY created_at DESC LIMIT 500''',
        [p['from'] ?? '2000-01-01', p['to'] ?? '2999-12-31']);
    return js(200, rows.map(toJson).toList());
  });

  router.get('/reports/range', (Request r) async {
    if(!await canRead(r,db,'range'))return js(403,{'error':'Không đủ quyền xem báo cáo'});
    final p = r.url.queryParameters;
    final rows = await db.q('''
      SELECT DATE(created_at) day, COUNT(*) orders, SUM(total_amount) revenue
      FROM orders WHERE status='COMPLETED' AND DATE(created_at) BETWEEN ? AND ?
      GROUP BY DATE(created_at) ORDER BY day''',
        [p['from'] ?? '2000-01-01', p['to'] ?? '2999-12-31']);
    return js(200, rows.map(toJson).toList());
  });

  router.get('/reports/monthly', (Request r) async {
    if(!await canRead(r,db,'monthly'))return js(403,{'error':'Không đủ quyền xem báo cáo'});
    final y = int.tryParse(r.url.queryParameters['year'] ?? '') ??
        DateTime.now().year;
    final rows = await db.q('''
      SELECT MONTH(created_at) month, COUNT(*) orders, SUM(total_amount) revenue
      FROM orders WHERE status='COMPLETED' AND YEAR(created_at)=?
      GROUP BY MONTH(created_at) ORDER BY month''', [y]);
    return js(200, rows.map(toJson).toList());
  });

  router.get('/reports/payments', (Request r) async {
    if(!await canRead(r,db,'payments'))return js(403,{'error':'Không đủ quyền xem thanh toán'});
    final rows = await db.q('''
      SELECT p.payment_id AS id, p.order_id, m.method_name AS method,
             p.amount, p.status, p.paid_at
      FROM payments p JOIN payment_methods m ON m.method_id = p.method_id
      ORDER BY p.created_at DESC LIMIT 500''');
    return js(200, rows.map(toJson).toList());
  });

  // ---------- CHẠY SERVER ----------
  await io.serve(
    const Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(auth())
        .addHandler(router.call),
    '0.0.0.0',
    8080,
  );

  print('Restaurant POS Backend đang chạy cổng 8080');
}