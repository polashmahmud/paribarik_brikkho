import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/api.dart';
import '../data/session.dart';
import '../data/store.dart';
import '../platform.dart';
import '../theme.dart';
import '../util/fmt.dart';
import '../widgets/code_field.dart';
import '../widgets/parts.dart';

final _phonePattern = RegExp(r'^(?:\+?88)?01[3-9]\d{8}$');

bool isPhone(String raw) =>
    _phonePattern.hasMatch(bnToEn(raw).replaceAll(RegExp(r'[\s-]'), ''));

bool isPin(String raw) => RegExp(r'^\d{6}$').hasMatch(bnToEn(raw));

/// Sign-in and sign-up on one page: a mobile number and a six-digit PIN.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late final _session = context.read<Session>();
  late final _phone = TextEditingController(text: _session.account?.phone);
  final _pin = TextEditingController();
  final _again = TextEditingController();

  bool _new = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _pin.dispose();
    _again.dispose();
    super.dispose();
  }

  String? _check() {
    if (!isPhone(_phone.text)) return '১১ সংখ্যার মোবাইল নম্বর লিখুন';
    if (!isPin(_pin.text)) return 'পিন ৬ সংখ্যার';
    if (_new && bnToEn(_pin.text) != bnToEn(_again.text)) {
      return 'দুবার লেখা পিন এক নয়';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final problem = _check();
    setState(() => _error = problem);
    if (problem != null) return;
    setState(() => _busy = true);
    final store = context.read<Store>();
    final phone = bnToEn(_phone.text.trim());
    final pin = bnToEn(_pin.text);
    try {
      await (_new ? _session.register(phone, pin) : _session.login(phone, pin));
      TextInput.finishAutofillContext();
      await store.attach();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Leaves an ended sign-in behind; what was never sent is lost with it.
  Future<void> _useAnother() async {
    final store = context.read<Store>();
    final unsent = store.pending + store.refused;
    final ok = await confirm(
      context,
      title: 'অন্য অ্যাকাউন্টে যাবেন?',
      detail: unsent == 0
          ? 'এই $deviceName থেকে আগের অ্যাকাউন্টের তথ্য সরে যাবে। সার্ভারে সব আছে।'
          : '${bn(unsent)}টি তথ্য এখনো সার্ভারে যায়নি, সেগুলো মুছে যাবে।',
      action: 'হ্যাঁ, যাব',
      danger: unsent > 0,
    );
    if (!ok) return;
    await _session.logout();
    await store.detach();
    if (mounted) setState(_phone.clear);
  }

  @override
  Widget build(BuildContext context) {
    final expired = context.select<Session, bool>((s) => s.expired);
    final form = ListView(
      shrinkWrap: isDesktop,
      padding: isDesktop
          ? const EdgeInsets.symmetric(vertical: 32)
          : const EdgeInsets.fromLTRB(24, 48, 24, 32),
      children: [
        const Align(alignment: Alignment.centerLeft, child: AppMark(size: 60)),
        const SizedBox(height: 20),
        const Txt.b('পারিবারিক বৃক্ষ', size: AppText.pageTitle, height: 1.25),
        const SizedBox(height: 4),
        Txt(
          expired
              ? 'আপনার লগইনের মেয়াদ শেষ। পিন দিয়ে আবার ঢুকুন, এখানকার তথ্য আগের মতোই আছে।'
              : _new
              ? 'মোবাইল নম্বর আর একটি পিন, আর কিছু লাগবে না।'
              : 'মোবাইল নম্বর আর পিন দিয়ে ঢুকুন।',
          size: AppText.bodyLg,
          color: AppColors.ink2,
          height: 1.4,
        ),
        const SizedBox(height: 28),
        const Txt.sub(
          'মোবাইল নম্বর',
          size: AppText.label,
          color: AppColors.ink2,
        ),
        const SizedBox(height: 6),
        SoftBox(
          child: TextField(
            key: const ValueKey('phone'),
            controller: _phone,
            enabled: !expired,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9০-৯+ -]')),
              LengthLimitingTextInputFormatter(17),
            ],
            autofillHints: const [AutofillHints.telephoneNumber],
            autofocus: isDesktop && !expired,
            textInputAction: TextInputAction.next,
            style: TextStyle(
              fontSize: AppText.section,
              color: expired ? AppColors.ink3 : AppColors.ink,
            ),
            decoration: bareInput('০১৭১২৩৪৫৬৭৮').copyWith(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 15,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        CodeField(
          _new ? 'নতুন পিন (৬ সংখ্যা)' : 'পিন',
          _pin,
          key: const ValueKey('pin'),
          autofill: _new ? AutofillHints.newPassword : AutofillHints.password,
          // In a window EnterScope sends the form.
          onDone: _new || isDesktop ? null : _submit,
        ),
        if (_new) ...[
          const SizedBox(height: 16),
          CodeField(
            'পিনটি আবার লিখুন',
            _again,
            key: const ValueKey('pin_again'),
            onDone: isDesktop ? null : _submit,
          ),
          const SizedBox(height: 10),
          const Txt.sub(
            'পিনটি মনে রাখুন। এসএমএসে পিন ফেরত পাওয়ার ব্যবস্থা নেই।',
            size: AppText.label,
            height: 1.4,
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Txt(_error!, color: AppColors.red),
          ),
        ],
        const SizedBox(height: 24),
        AppButton(
          _new ? 'অ্যাকাউন্ট খুলুন' : 'লগইন',
          key: const ValueKey('submit'),
          busy: _busy,
          onTap: _submit,
        ),
        const SizedBox(height: 12),
        Center(
          child: expired
              ? LinkText('অন্য অ্যাকাউন্টে যান', onTap: _useAnother)
              : LinkText(
                  _new ? 'অ্যাকাউন্ট আছে? লগইন করুন' : 'নতুন? অ্যাকাউন্ট খুলুন',
                  onTap: () => setState(() {
                    _new = !_new;
                    _error = null;
                  }),
                ),
        ),
      ],
    );
    return Scaffold(
      body: AutofillGroup(
        child: isDesktop
            ? EnterScope(
                child: Center(child: SizedBox(width: 400, child: form)),
              )
            : SafeArea(child: form),
      ),
    );
  }
}
