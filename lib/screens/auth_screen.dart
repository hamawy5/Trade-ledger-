import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/auth_identifier.dart';
import '../core/theme.dart';
import '../state/ledger_controller.dart';
import '../widgets/common_widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _businessCtrl = TextEditingController();
  final _inviteCodeCtrl = TextEditingController();

  bool _isSignUp = false;
  bool _obscurePassword = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _businessCtrl.dispose();
    _inviteCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    final controller = context.read<LedgerController>();
    final err = _isSignUp
        ? await controller.signUpWithIdentifier(
            fullName: _nameCtrl.text,
            businessName: _businessCtrl.text,
            identifier: _identifierCtrl.text,
            password: _passwordCtrl.text,
            inviteCode: _inviteCodeCtrl.text,
          )
        : await controller.signInWithIdentifier(
            identifier: _identifierCtrl.text,
            password: _passwordCtrl.text,
          );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LedgerController>();
    final s = controller.strings;
    final hasJoinCode = _inviteCodeCtrl.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        actions: const [LanguageToggleButton()],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.navy,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.navy.withAlpha(45),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.appName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.authSubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton<bool>(
                            segments: [
                              ButtonSegment(
                                value: false,
                                label: Text(s.authSignIn),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text(s.authSignUp),
                              ),
                            ],
                            selected: {_isSignUp},
                            onSelectionChanged: (v) => setState(() {
                              _isSignUp = v.first;
                              _error = null;
                            }),
                          ),
                          const SizedBox(height: 18),
                          if (_isSignUp) ...[
                            TextFormField(
                              controller: _nameCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: s.authFullNameLabel,
                                prefixIcon:
                                    const Icon(Icons.badge_outlined, size: 20),
                              ),
                              validator: (v) => _isSignUp &&
                                      (v == null || v.trim().isEmpty)
                                  ? s.requiredField
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _inviteCodeCtrl,
                              textCapitalization: TextCapitalization.characters,
                              autocorrect: false,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: s.joinCodeOptional,
                                hintText: 'e.g. TR7K9P',
                                helperText: hasJoinCode
                                    ? s.joiningBusinessHint
                                    : s.joinCodeHint,
                                helperMaxLines: 2,
                                prefixIcon:
                                    const Icon(Icons.group_add_outlined, size: 20),
                              ),
                            ),
                            if (!hasJoinCode) ...[
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _businessCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: InputDecoration(
                                  labelText: s.authBusinessNameLabel,
                                  prefixIcon: const Icon(
                                      Icons.storefront_outlined,
                                      size: 20),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _identifierCtrl,
                            keyboardType: TextInputType.emailAddress,
                            autocorrect: false,
                            decoration: InputDecoration(
                              labelText: s.authIdentifierLabel,
                              hintText: s.authIdentifierHint,
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                                size: 20,
                              ),
                            ),
                            validator: (v) =>
                                AuthIdentifier.isValid(v ?? '')
                                    ? null
                                    : s.authIdentifierInvalid,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: s.authPasswordLabel,
                              prefixIcon:
                                  const Icon(Icons.lock_outline_rounded, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                ),
                                onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                            validator: (v) =>
                                (v == null || v.length < 6)
                                    ? s.authPasswordShort
                                    : null,
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.crimsonSoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.crimson.withAlpha(80),
                                ),
                              ),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.crimson,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _isSignUp ? s.authSignUp : s.authSignIn,
                                  ),
                          ),
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => setState(() {
                                      _isSignUp = !_isSignUp;
                                      _error = null;
                                    }),
                            child: Text(
                              _isSignUp
                                  ? s.alreadyHaveAccount
                                  : s.noAccountYet,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : controller.enterDemoMode,
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    label: Text(s.authTryDemo),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
