import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../services/prefs_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_press_button.dart';
import '../widgets/app_page_route.dart';
import 'main_shell.dart';

/// Frosted glass Login / Setup screen styled directly after the user's reference:
/// blurred slate background, centered frosted glass card, underlined bold title,
/// minimal bottom-border inputs with crisp white icons, and white pill button.
class UserSetupScreen extends StatefulWidget {
  const UserSetupScreen({super.key});

  @override
  State<UserSetupScreen> createState() => _UserSetupScreenState();
}

class _UserSetupScreenState extends State<UserSetupScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _usernameController = TextEditingController();

  bool _isLoading = false;
  String? _errorMsg;

  int _phoneLength = 0;
  bool _phonePulse = false;

  Timer? _debounce;
  bool _checkingUsername = false;
  bool? _isUsernameAvailable;
  List<String> _suggestions = [];
  bool _usernamePulse = false;

  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _animController.dispose();
    _phoneController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  void _onPhoneChanged(String value) {
    setState(() {
      _phoneLength = value.length;
      _phonePulse = true;
    });
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _phonePulse = false);
    });
  }

  void _onUsernameChanged(String raw) {
    final clean = raw.trim().toLowerCase().replaceAll(' ', '');
    _debounce?.cancel();

    setState(() {
      _usernamePulse = true;
      _errorMsg = null;
      if (clean.length < 3) {
        _checkingUsername = false;
        _isUsernameAvailable = null;
        _suggestions = [];
      } else {
        _checkingUsername = true;
      }
    });

    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _usernamePulse = false);
    });

    if (clean.length < 3) return;

    _debounce = Timer(const Duration(milliseconds: 420), () {
      _checkUsernameAndSuggest(clean);
    });
  }

  Future<void> _checkUsernameAndSuggest(String username) async {
    try {
      final db = FirebaseFirestore.instance;
      final snap = await db
          .collection('users')
          .where('username', isEqualTo: username)
          .limit(1)
          .get();

      if (!mounted ||
          _usernameController.text.trim().toLowerCase() != username) {
        return;
      }

      if (snap.docs.isEmpty) {
        setState(() {
          _checkingUsername = false;
          _isUsernameAvailable = true;
          _suggestions = [];
        });
        return;
      }

      final candidates = [
        '${username}_01',
        '${username}_nox',
        '${username}99',
        'i_$username',
      ];
      final List<String> available = [];
      for (final c in candidates) {
        final check = await db
            .collection('users')
            .where('username', isEqualTo: c)
            .limit(1)
            .get();
        if (check.docs.isEmpty) available.add(c);
      }

      if (!mounted) return;
      setState(() {
        _checkingUsername = false;
        _isUsernameAvailable = false;
        _suggestions = available;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checkingUsername = false;
        _isUsernameAvailable = null;
      });
    }
  }

  void _pickSuggestion(String suggestion) {
    HapticFeedback.selectionClick();
    _usernameController.text = suggestion;
    _usernameController.selection = TextSelection.fromPosition(
      TextPosition(offset: suggestion.length),
    );
    setState(() {
      _isUsernameAvailable = true;
      _suggestions = [];
      _checkingUsername = false;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    final phone = _phoneController.text.trim();
    final username = _usernameController.text.trim().toLowerCase();

    try {
      final db = FirebaseFirestore.instance;
      final existing = await db
          .collection('users')
          .where('username', isEqualTo: username)
          .limit(1)
          .get();

      if (existing.docs.isNotEmpty) {
        await _checkUsernameAndSuggest(username);
        setState(() {
          _errorMsg = 'Ye username taken hai. Neeche se choose karein.';
          _isLoading = false;
        });
        return;
      }

      final myId = const Uuid().v4();
      await db.collection('users').doc(myId).set({
        'phone': phone,
        'username': username,
        'displayName': username,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await PrefsService.saveUserProfile(
        id: myId,
        username: username,
        displayName: username,
        phone: phone,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        AppPageRoute(page: const MainShell()),
      );
    } catch (e) {
      setState(() {
        _errorMsg = 'Setup fail hua: $e';
        _isLoading = false;
      });
    }
  }

  InputDecoration _glassUnderlineDecoration({
    required String hint,
    required Widget suffix,
  }) {
    return InputDecoration(
      filled: false,
      hintText: hint,
      hintStyle: TextStyle(
        color: Colors.white.withValues(alpha: 0.78),
        fontSize: 15,
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.55)),
      ),
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.white, width: 1.6),
      ),
      errorBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Color(0xFFFFB4B4)),
      ),
      focusedErrorBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Color(0xFFFFB4B4), width: 1.6),
      ),
      errorStyle: const TextStyle(color: Color(0xFFFFE0E0)),
      suffixIcon: suffix,
    );
  }

  @override
  Widget build(BuildContext context) {
    final phoneReady = _phoneLength == 10;

    return Scaffold(
      body: GlassBackground(
        loginStyle: true,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: FadeTransition(
                opacity: _fadeAnim,
                child: SlideTransition(
                  position: _slideAnim,
                  child: GlassCard(
                    radius: 30,
                    blur: 18,
                    useBlur: true,
                    borderColor: Colors.white.withValues(alpha: 0.45),
                    padding: const EdgeInsets.fromLTRB(26, 30, 26, 28),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Bold underlined title matching reference login card
                          const Text(
                            'Login',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                          Center(
                            child: Container(
                              margin: const EdgeInsets.only(top: 6, bottom: 4),
                              width: 78,
                              height: 2.5,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Icaller nox',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.82),
                            ),
                          ),
                          const SizedBox(height: 26),

                          // 10-digit Phone Number field (underline style)
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                            cursorColor: Colors.white,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            onChanged: _onPhoneChanged,
                            decoration: _glassUnderlineDecoration(
                              hint: 'Phone Number (10 digits)',
                              suffix: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedScale(
                                    scale: _phonePulse ? 1.15 : 1.0,
                                    duration: const Duration(milliseconds: 120),
                                    child: Text(
                                      '$_phoneLength/10',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: phoneReady
                                            ? const Color(0xFFB7F7C8)
                                            : Colors.white70,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    Icons.phone_rounded,
                                    color: phoneReady
                                        ? const Color(0xFFB7F7C8)
                                        : Colors.white,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                            validator: (val) {
                              if ((val?.trim() ?? '').length != 10) {
                                return 'Exact 10 digits daalein';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 18),

                          // Unique Username field (underline style)
                          TextFormField(
                            controller: _usernameController,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                            cursorColor: Colors.white,
                            onChanged: _onUsernameChanged,
                            inputFormatters: [
                              FilteringTextInputFormatter.deny(RegExp(r'\s')),
                            ],
                            decoration: _glassUnderlineDecoration(
                              hint: 'Unique Username',
                              suffix: _buildUsernameStatusIcon(),
                            ),
                            validator: (val) {
                              final clean = val?.trim() ?? '';
                              if (clean.length < 3) {
                                return 'Kam se kam 3 characters daalein';
                              }
                              return null;
                            },
                          ),

                          // Relative Username Suggestions
                          AnimatedSize(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            child: (_isUsernameAvailable == false &&
                                    _suggestions.isNotEmpty)
                                ? Container(
                                    margin: const EdgeInsets.only(top: 14),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Taken — try an available username:',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white
                                                .withValues(alpha: 0.85),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: _suggestions
                                              .map(
                                                (s) => GestureDetector(
                                                  onTap: () =>
                                                      _pickSuggestion(s),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 12,
                                                        vertical: 6),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.22),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              20),
                                                      border: Border.all(
                                                        color: Colors.white
                                                            .withValues(
                                                                alpha: 0.4),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      '@$s',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                        ),
                                      ],
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),

                          if (_errorMsg != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              _errorMsg!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFFFE0E0),
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                          const SizedBox(height: 30),

                          // Solid white pill button matching reference image
                          AnimatedPressButton(
                            onTap: _isLoading ? null : _submit,
                            isLoading: _isLoading,
                            height: 52,
                            radius: 26,
                            color: Colors.white,
                            borderColor: Colors.white,
                            child: const Text(
                              'Continue',
                              style: TextStyle(
                                color: Color(0xFF475C68),
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Free app-to-app calling • Spark Plan',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUsernameStatusIcon() {
    if (_checkingUsername) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        ),
      );
    }
    if (_isUsernameAvailable == true) {
      return const Icon(Icons.check_circle_rounded, color: Color(0xFFB7F7C8));
    }
    if (_isUsernameAvailable == false) {
      return const Icon(Icons.cancel_rounded, color: Color(0xFFFFB4B4));
    }
    return AnimatedScale(
      scale: _usernamePulse ? 1.18 : 1.0,
      duration: const Duration(milliseconds: 120),
      child: const Icon(Icons.alternate_email_rounded,
          color: Colors.white, size: 20),
    );
  }
}
