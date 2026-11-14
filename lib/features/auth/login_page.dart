import 'dart:io';
import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/supabase_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  bool _showPassword = false;
  bool _isLoading = false;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  final TextEditingController _usernameEmailController =
      TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _usernameEmailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    final usernameOrEmail = _usernameEmailController.text.trim();
    final password = _passwordController.text.trim();

    // Validasi input
    if (usernameOrEmail.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Username/Email dan password harus diisi'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    // Cek koneksi internet sebelum mencoba login
    try {
      final result = await InternetAddress.lookup(
        'example.com',
      ).timeout(const Duration(seconds: 2));
      if (result.isEmpty || result[0].rawAddress.isEmpty) {
        throw const SocketException('No internet');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Koneksi internet diperlukan untuk login.'),
            backgroundColor: Colors.orange,
            behavior: SnackBarBehavior.floating,
          ),
        );
        setState(() => _isLoading = false);
      }
      return;
    }

    try {
      final authService = AuthService();
      final user = await authService.login(usernameOrEmail, password);

      if (!mounted) return;

      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Username/Email atau password salah')),
        );
        setState(() => _isLoading = false);
        return;
      }

      // Jika teacher, langsung ke dashboard
      if (user.isTeacher) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Login berhasil! Selamat datang Guru')),
        );
        Navigator.pushReplacementNamed(context, '/teacher-dashboard');
        return;
      }

      // Jika student, cek dulu apakah sudah terdaftar di kelas
      if (user.isStudent) {
        final supabase = SupabaseService();
        final isEnrolled = await supabase.isStudentEnrolled(user.id);

        if (!mounted) return;

        if (isEnrolled) {
          // Sudah punya kelas, langsung masuk dashboard
          final classes = await supabase.getStudentClasses(user.id);
          if (!mounted) return;
          final classId = classes.isNotEmpty ? classes.first.id : null;
          await AuthService().setClassMode(true);
          _navigateToStudentDashboard(user.id, classId);
        } else {
          // Belum punya kelas, minta input kode kelas
          _showClassCodeDialog(user.id);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _showPasswordResetDialog() async {
    final usernameController = TextEditingController(
      text: _usernameEmailController.text.trim(),
    );
    var isSubmitting = false;
    String? errorMessage;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Lupa password?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Masukkan username akun murid. Permintaan reset akan diteruskan ke guru kelas.',
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: usernameController,
                enabled: !isSubmitting,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Username atau email',
                  border: OutlineInputBorder(),
                ),
              ),
              if (errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  errorMessage!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final username = usernameController.text.trim();
                      if (username.isEmpty) {
                        setDialogState(() {
                          errorMessage = 'Username atau email harus diisi.';
                        });
                        return;
                      }

                      setDialogState(() {
                        isSubmitting = true;
                        errorMessage = null;
                      });
                      try {
                        await SupabaseService().requestPasswordReset(username);
                        if (!mounted || !dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Jika akun murid ditemukan dan terdaftar di kelas, guru akan melihat permintaan reset.',
                            ),
                            duration: Duration(seconds: 5),
                          ),
                        );
                      } catch (error) {
                        if (!dialogContext.mounted) return;
                        setDialogState(() {
                          isSubmitting = false;
                          errorMessage =
                              'Permintaan gagal dikirim. Coba lagi nanti.';
                        });
                        debugPrint('Password reset request error: $error');
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Kirim permintaan'),
            ),
          ],
        ),
      ),
    );
    usernameController.dispose();
  }

  void _showClassCodeDialog(String studentId) {
    final TextEditingController classCodeController = TextEditingController();
    bool isLoadingCode = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Text(
                      'Masukkan Kode Kelas',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: const Color.fromARGB(255, 55, 138, 232),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Bergabunglah dengan kelas guru untuk pengawasan',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF697B91), fontSize: 13),
                    ),
                    const SizedBox(height: 24),

                    // Input kode kelas
                    TextFormField(
                      controller: classCodeController,
                      decoration: InputDecoration(
                        hintText: 'Kode Kelas',
                        hintStyle: const TextStyle(
                          color: Color(0xFF697B91),
                          fontSize: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: const BorderSide(
                            color: Color(0xFF65A6F1),
                            width: 1.5,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: const BorderSide(
                            color: Color(0xFF65A6F1),
                            width: 1.5,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: const BorderSide(
                            color: Color(0xFF65A6F1),
                            width: 2,
                          ),
                        ),
                      ),
                      enabled: !isLoadingCode,
                    ),
                    const SizedBox(height: 12),

                    // "Tidak punya kode kelas?" teks biasa + "Next" link
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Tidak punya kode kelas? ',
                          style: TextStyle(
                            color: Color(0xFF697B91),
                            fontSize: 12,
                          ),
                        ),
                        GestureDetector(
                          onTap: isLoadingCode
                              ? null
                              : () async {
                                  classCodeController.clear();
                                  Navigator.pop(context);
                                  await AuthService().setClassMode(false);
                                  // Navigate ke student dashboard tanpa kelas
                                  _navigateToStudentDashboard(studentId, null);
                                },
                          child: Text(
                            'Next',
                            style: TextStyle(
                              color: isLoadingCode
                                  ? const Color(0xFF697B91)
                                  : const Color(0xFF65A6F1),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                              decorationColor: const Color(0xFF65A6F1),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isLoadingCode
                                ? null
                                : () {
                                    Navigator.pop(context);
                                    AuthService().logout();
                                  },
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: const BorderSide(color: Color(0xFF65A6F1)),
                            ),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: isLoadingCode
                                ? null
                                : () async {
                                    final classCode = classCodeController.text
                                        .trim();
                                    if (classCode.isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Masukkan kode kelas terlebih dahulu',
                                          ),
                                        ),
                                      );
                                      return;
                                    }

                                    setDialogState(() => isLoadingCode = true);

                                    final messenger = ScaffoldMessenger.of(
                                      context,
                                    );
                                    final navigator = Navigator.of(context);

                                    try {
                                      final supabase = SupabaseService();
                                      final classData = await supabase
                                          .getClassByCode(classCode);

                                      if (classData == null) {
                                        if (!mounted) return;
                                        messenger.showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Kode kelas tidak ditemukan',
                                            ),
                                          ),
                                        );
                                        setDialogState(
                                          () => isLoadingCode = false,
                                        );
                                        return;
                                      }

                                      // Enroll student ke class
                                      final enrolled = await supabase
                                          .enrollStudentToClass(
                                            studentId,
                                            classData.id,
                                          );

                                      if (!mounted) return;

                                      if (enrolled) {
                                        await AuthService().setClassMode(true);
                                        navigator.pop();
                                        _navigateToStudentDashboard(
                                          studentId,
                                          classData.id,
                                        );
                                      } else {
                                        messenger.showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Gagal bergabung dengan kelas',
                                            ),
                                          ),
                                        );
                                        setDialogState(
                                          () => isLoadingCode = false,
                                        );
                                      }
                                    } catch (e) {
                                      if (!mounted) return;
                                      messenger.showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Error: ${e.toString()}',
                                          ),
                                        ),
                                      );
                                      setDialogState(
                                        () => isLoadingCode = false,
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF65A6F1),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: isLoadingCode
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Color.fromARGB(255, 255, 255, 255),
                                      ),
                                    ),
                                  )
                                : const Text(
                                    'Masuk Kelas',
                                    style: TextStyle(color: Colors.white),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _navigateToStudentDashboard(String studentId, String? classId) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          classId == null
              ? 'Login berhasil! Selamat datang Murid'
              : 'Bergabung dengan kelas berhasil!',
        ),
      ),
    );
    Navigator.pushReplacementNamed(
      context,
      '/student-dashboard',
      arguments: {'classId': classId},
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(color: Colors.white),
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _buildLogoSection(),
                  const SizedBox(height: 40),
                  _buildLoginForm(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoSection() {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: FadeTransition(
        opacity: _opacityAnimation,
        child: Column(
          children: [
            SizedBox(
              width: 100,
              height: 100,
              child: Center(
                child: Image.asset(
                  'assets/images/person.webp',
                  fit: BoxFit.contain,
                  width: 100,
                  height: 100,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Image.asset(
              'assets/images/imrithys_rhymes.webp',
              width: 150,
              height: 60,
              fit: BoxFit.contain,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginForm() {
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            TextFormField(
              controller: _usernameEmailController,
              decoration: InputDecoration(
                hintText: 'Username atau Email',
                hintStyle: const TextStyle(
                  color: Color(0xFF697B91),
                  fontSize: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: const BorderSide(
                    color: Color(0xFF65A6F1),
                    width: 1.5,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: const BorderSide(
                    color: Color(0xFF65A6F1),
                    width: 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: const BorderSide(
                    color: Color(0xFF65A6F1),
                    width: 2,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              obscureText: !_showPassword,
              decoration: InputDecoration(
                hintText: 'Password',
                hintStyle: const TextStyle(
                  color: Color(0xFF697B91),
                  fontSize: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: const BorderSide(
                    color: Color(0xFF65A6F1),
                    width: 1.5,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: const BorderSide(
                    color: Color(0xFF65A6F1),
                    width: 1.5,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: const BorderSide(
                    color: Color(0xFF65A6F1),
                    width: 2,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _showPassword ? Icons.visibility : Icons.visibility_off,
                    color: const Color(0xFF697B91),
                  ),
                  onPressed: () {
                    setState(() {
                      _showPassword = !_showPassword;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isLoading ? null : _showPasswordResetDialog,
                child: const Text(
                  'Lupa password?',
                  style: TextStyle(
                    color: Color(0xFF65A6F1),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF65A6F1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  elevation: 3,
                ),
                onPressed: _isLoading ? null : _handleLogin,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Text(
                        'Login',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  "Belum punya akun? ",
                  style: TextStyle(color: Color(0xFF697B91), fontSize: 13),
                ),
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, '/register'),
                  child: const Text(
                    'Sign up',
                    style: TextStyle(
                      color: Color(0xFF65A6F1),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
