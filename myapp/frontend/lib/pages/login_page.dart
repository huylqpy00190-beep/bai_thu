import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api.dart';

const _ink = Color(0xFF182238);
const _muted = Color(0xFF718096);
const _primary = Color(0xFF5267E8);
const _canvas = Color(0xFFF5F7FC);

class LoginPage extends StatefulWidget {
  final bool registerMode;
  const LoginPage({super.key, this.registerMode = false});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  bool loading = false;
  bool showPassword = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!(form.currentState?.validate() ?? false)) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final registering = widget.registerMode;
      final data = await Api.post(
        registering ? '/register' : '/login',
        {
          'email': email.text.trim(),
          'password': password.text,
          if (registering) 'name': name.text.trim(),
        },
      ) as Map;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', '${data['token']}');
      await prefs.setString('name', '${data['name']}');
      await prefs.setString('role', '${data['role']}');
      if (mounted) context.go('/');
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  InputDecoration _input(String label, IconData icon, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF8F9FC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE6EAF2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE6EAF2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      );

  Widget _brandPanel() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF273B79), Color(0xFF536BE6), Color(0xFF7488F3)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -90,
              right: -70,
              child: Container(
                width: 310,
                height: 310,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: .1), width: 42),
                ),
              ),
            ),
            Positioned(
              bottom: -130,
              left: -100,
              child: Container(
                width: 370,
                height: 370,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: .055),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(64, 48, 56, 44),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.restaurant_menu, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'BẾP NHÀ',
                      style: TextStyle(color: Colors.white, letterSpacing: 2.1, fontWeight: FontWeight.w800),
                    ),
                  ]),
                  const Spacer(),
                  const Text(
                    'Vận hành cửa hàng\nnhẹ nhàng hơn.',
                    style: TextStyle(color: Colors.white, fontSize: 42, height: 1.18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Bán hàng, quản lý món ăn và theo dõi doanh thu trong cùng một nơi.',
                    style: TextStyle(color: Colors.white.withValues(alpha: .82), fontSize: 16, height: 1.6),
                  ),
                  const SizedBox(height: 36),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _feature(Icons.receipt_long_outlined, 'Đơn hàng rõ ràng'),
                      _feature(Icons.insights_outlined, 'Báo cáo tức thì'),
                      _feature(Icons.table_restaurant_outlined, 'Quản lý bàn dễ dàng'),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    'GIẢI PHÁP QUẢN LÝ NHÀ HÀNG',
                    style: TextStyle(color: Colors.white.withValues(alpha: .65), fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _feature(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: .15)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white, size: 17),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500)),
        ]),
      );

  Widget _authForm(BuildContext context) {
    final registering = widget.registerMode;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (MediaQuery.sizeOf(context).width < 900) ...[
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: const Color(0xFFEBEEFF), borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.restaurant_menu, color: _primary),
                  ),
                  const SizedBox(height: 28),
                ],
                Text(
                  registering ? 'Tạo tài khoản' : 'Chào mừng trở lại',
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: _ink, letterSpacing: -.6),
                ),
                const SizedBox(height: 9),
                Text(
                  registering ? 'Đăng ký tài khoản nhân viên cửa hàng.' : 'Đăng nhập để tiếp tục quản lý cửa hàng.',
                  style: const TextStyle(color: _muted, fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 30),
                if (registering) ...[
                  TextFormField(
                    controller: name,
                    textInputAction: TextInputAction.next,
                    decoration: _input('Họ và tên', Icons.person_outline),
                    validator: (value) => (value == null || value.trim().length < 2)
                        ? 'Nhập họ tên (ít nhất 2 ký tự)'
                        : null,
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: _input('Email', Icons.mail_outline),
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v)
                        ? null
                        : 'Email không hợp lệ';
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: password,
                  obscureText: !showPassword,
                  textInputAction: registering ? TextInputAction.next : TextInputAction.done,
                  onFieldSubmitted: (_) {
                    if (!registering) submit();
                  },
                  decoration: _input(
                    'Mật khẩu',
                    Icons.lock_outline,
                    suffix: IconButton(
                      tooltip: showPassword ? 'Ẩn mật khẩu' : 'Hiện mật khẩu',
                      onPressed: () => setState(() => showPassword = !showPassword),
                      icon: Icon(showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                    ),
                  ),
                  validator: (value) => (value ?? '').length < (registering ? 8 : 1)
                      ? registering ? 'Mật khẩu cần tối thiểu 8 ký tự' : 'Nhập mật khẩu'
                      : null,
                ),
                if (registering) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: confirmPassword,
                    obscureText: !showPassword,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => submit(),
                    decoration: _input('Nhập lại mật khẩu', Icons.lock_reset_outlined),
                    validator: (value) => value != password.text
                        ? 'Mật khẩu nhập lại chưa khớp'
                        : null,
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0F0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(error!, style: const TextStyle(color: Color(0xFFB42318), fontSize: 13)),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: loading ? null : submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    child: loading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(registering ? 'Tạo tài khoản' : 'Đăng nhập', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(height: 22),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(
                    registering ? 'Đã có tài khoản? ' : 'Chưa có tài khoản? ',
                    style: const TextStyle(color: _muted, fontSize: 13),
                  ),
                  TextButton(
                    onPressed: loading ? null : () => context.go(registering ? '/login' : '/register'),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    child: Text(registering ? 'Đăng nhập' : 'Đăng ký', style: const TextStyle(fontWeight: FontWeight.w700, color: _primary)),
                  ),
                ]),
                const SizedBox(height: 26),
                const Center(
                  child: Text('An toàn • Nhanh chóng • Dễ sử dụng', style: TextStyle(color: Color(0xFF9AA4B2), fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _canvas,
        body: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 900) {
              return SafeArea(child: _authForm(context));
            }
            return Row(
              children: [
                Expanded(flex: 11, child: _brandPanel()),
                Expanded(
                  flex: 9,
                  child: Container(
                    color: Colors.white,
                    child: SafeArea(child: _authForm(context)),
                  ),
                ),
              ],
            );
          },
        ),
      );
}
