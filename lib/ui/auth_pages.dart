import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config.dart';
import '../models.dart';
import '../state/providers.dart';
import '../util/files.dart';
import 'common.dart';
import 'legal/legal_pages.dart';
import 'nakes/nakes_ui.dart' as nk;

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Kerangka layar autentikasi v2: logo di atas, judul di tengah, formulir di kartu daun.
class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.title, required this.children, this.subtitle});
  final String title;
  final String? subtitle;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GwColors.page,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s8, GwSpace.screen, GwSpace.s8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const AppLogo(height: 132),
            const SizedBox(height: GwSpace.s6),
            Text(title, textAlign: TextAlign.center, style: GwText.titleL.copyWith(color: GwColors.textPrimary)),
            if (subtitle != null) ...[
              const SizedBox(height: GwSpace.s1),
              Text(subtitle!, textAlign: TextAlign.center, style: GwText.bodyM.copyWith(color: GwColors.textMuted)),
            ],
            const SizedBox(height: GwSpace.s5),
            LeafCard(
              padding: const EdgeInsets.fromLTRB(GwSpace.s5, GwSpace.s2, GwSpace.s5, GwSpace.s5),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: GwSpace.s3, bottom: GwSpace.s2),
        child: Text(text, style: GwText.label.copyWith(color: GwColors.textPrimary)),
      );
}

/// Kolom isian memakai tema global (InputDecorationTheme di app_theme.dart).
InputDecoration _panelInput(String hint, {Widget? suffix}) => InputDecoration(
      hintText: hint,
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: GwSpace.s4, vertical: GwSpace.s4),
    );

class _PanelField extends StatefulWidget {
  const _PanelField({required this.controller, required this.hint, this.password = false, this.validator, this.keyboard});
  final TextEditingController controller;
  final String hint;
  final bool password;
  final String? Function(String?)? validator;
  final TextInputType? keyboard;
  @override
  State<_PanelField> createState() => _PanelFieldState();
}

class _PanelFieldState extends State<_PanelField> {
  bool _hidden = true;
  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: widget.password && _hidden,
        validator: widget.validator,
        keyboardType: widget.keyboard,
        style: GwText.bodyL.copyWith(color: GwColors.textPrimary),
        decoration: _panelInput(
          widget.hint,
          suffix: widget.password
              ? IconButton(
                  tooltip: _hidden ? 'Tampilkan password' : 'Sembunyikan password',
                  icon: Icon(_hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: GwColors.textMuted),
                  onPressed: () => setState(() => _hidden = !_hidden),
                )
              : null,
        ),
      );
}

/// Tombol utama formulir ("Daftar", "Masuk").
class _PanelButton extends StatelessWidget {
  const _PanelButton(this.label, this.onPressed);
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: GwSpace.s5),
        child: SizedBox(
          height: 52,
          child: FilledButton(style: FilledButton.styleFrom(textStyle: GwText.titleS), onPressed: onPressed, child: Text(label)),
        ),
      );
}

class _SwitchLink extends StatelessWidget {
  const _SwitchLink(this.question, this.action, this.onTap);
  final String question;
  final String action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: GwSpace.s3),
        child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('$question ', style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
          TextButton(onPressed: onTap, child: Text(action)),
        ]),
      );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: GwSpace.s3),
        padding: const EdgeInsets.all(GwSpace.s3),
        decoration: BoxDecoration(color: GwTone.kurang.bg, borderRadius: GwRadius.rMd),
        child: Text(text, style: GwText.bodyM.copyWith(color: GwTone.kurang.fg)),
      );
}

// ---------------------------------------------------------------- Login
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _login() async {
    setState(() => _busy = true);
    final err = await ref.read(sessionProvider.notifier).login(_email.text, _pass.text);
    if (mounted) {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _AuthScaffold(
          title: 'Masuk ke Growell',
          subtitle: 'Pantau tumbuh kembang, cegah stunting',
          children: [
            const _Label('Email'),
            _PanelField(controller: _email, hint: 'nama@email.com', keyboard: TextInputType.emailAddress),
            const _Label('Password'),
            _PanelField(controller: _pass, hint: 'Masukkan password', password: true),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => context.push('/forgot'), child: const Text('Lupa password?')),
            ),
            if (_error != null) _ErrorText(_error!),
            _PanelButton(_busy ? 'Memuat data...' : 'Masuk', _busy ? () {} : _login),
            _SwitchLink('Belum punya akun?', 'Daftar', () => context.push('/register')),
          ],
        );
  }
}

// ---------------------------------------------------------------- Registrasi
class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});
  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  final _str = TextEditingController();
  Role _role = Role.parent;
  String _profession = 'Dokter umum';
  PickedBytes? _strFile;
  bool _busy = false;
  bool _agreeDocs = false;
  bool _agreeRole = false;

  Future<void> _pickStr() async {
    try {
      final f = await pickStrDocument();
      if (f != null) setState(() => _strFile = f);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    if (_role == Role.health && _strFile == null) {
      showError(context, ArgumentError('Pilih berkas dokumen STR (PDF/JPG/PNG, maks. 5 MB) terlebih dahulu.'));
      return;
    }
    if (!_agreeDocs || !_agreeRole) {
      showError(context, ArgumentError('Centang persetujuan Kebijakan Privasi, Syarat Penggunaan, dan pernyataan di bawahnya untuk mendaftar.'));
      return;
    }
    setState(() => _busy = true);
    final err = await ref.read(sessionProvider.notifier).register(
          name: '${_first.text.trim()} ${_last.text.trim()}'.trim(),
          email: _email.text,
          password: _pass.text,
          role: _role,
          strNumber: _role == Role.health ? _str.text : null,
          title: _role == Role.health ? _profession : null,
          strFile: _role == Role.health ? _strFile : null,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) return showError(context, ArgumentError(err));
    // Mode lokal: catat persetujuan yang dicentang (mode database: dicatat di register()).
    final me = ref.read(currentUserProvider);
    if (me != null && me.consentVersion != consentVersion) {
      try {
        await ref.read(usersProvider.notifier).acceptConsent(me);
      } catch (_) {
        // Bila gagal, halaman Persetujuan akan meminta ulang.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String? req(String? v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null;
    Widget roleChip(Role r, String label) => ChoiceChip(
          label: Text(label),
          selected: _role == r,
          showCheckmark: false,
          onSelected: (_) => setState(() => _role = r),
        );

    return Form(
      key: _form,
      child: _AuthScaffold(title: 'Daftar ke Growell', children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const _Label('Nama depan'),
              _PanelField(controller: _first, hint: 'Masukkan Nama', validator: req),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const _Label('Nama belakang'),
              _PanelField(controller: _last, hint: 'Masukkan Nama'),
            ]),
          ),
        ]),
        const _Label('Daftar sebagai'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          roleChip(Role.parent, 'Orang Tua'),
          roleChip(Role.teen, 'Remaja'),
          roleChip(Role.health, 'Tenaga Kesehatan'),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            switch (_role) {
              Role.parent => 'Semua fitur: pemantauan anak, gizi harian, edukasi, konsultasi, dan kuis.',
              Role.teen => 'Edukasi (Reels & artikel) dan kuis kesehatan.',
              _ => 'Dashboard monitoring & konsultasi, aktif setelah STR diverifikasi admin.',
            },
            style: GwText.caption.copyWith(color: GwColors.textMuted),
          ),
        ),
        const _Label('Email'),
        _PanelField(
          controller: _email,
          hint: 'Masukkan Email',
          keyboard: TextInputType.emailAddress,
          validator: (v) => _emailRe.hasMatch(v?.trim() ?? '') ? null : 'Format email tidak valid, contoh: nama@email.com',
        ),
        if (_role == Role.health) ...[
          const _Label('Profesi'),
          DropdownButtonFormField<String>(
          isExpanded: true,
            initialValue: _profession,
            decoration: _panelInput(''),
            items: const ['Dokter umum', 'Dokter spesialis anak', 'Ahli gizi (dietisien)', 'Bidan', 'Perawat']
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) => setState(() => _profession = v!),
          ),
          const _Label('Nomor STR'),
          _PanelField(controller: _str, hint: 'Masukkan Nomor STR', validator: req),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: Icon(_strFile != null ? Icons.check_circle : Icons.upload_file),
            label: Text(_strFile?.name ?? 'Pilih Dokumen STR', maxLines: 1, overflow: TextOverflow.ellipsis),
            onPressed: _pickStr,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('PDF/JPG/PNG maks. 5 MB. Dokumen hanya bisa dilihat Anda dan admin. Akun aktif setelah admin memverifikasi STR.',
                style: GwText.caption.copyWith(color: GwColors.textMuted)),
          ),
        ],
        const _Label('Password'),
        _PanelField(
          controller: _pass,
          hint: 'Masukkan Password',
          password: true,
          validator: (v) => (v ?? '').length < 8 ? 'Minimal 8 karakter' : null,
        ),
        const _Label('Konfirmasi password'),
        _PanelField(
          controller: _pass2,
          hint: 'Masukkan Ulang Password',
          password: true,
          validator: (v) => v != _pass.text ? 'Konfirmasi tidak sama dengan password' : null,
        ),
        const SizedBox(height: 8),
        ConsentCheck(
          value: _agreeDocs,
          onChanged: (v) => setState(() => _agreeDocs = v),
          child: const ConsentDocsText(),
        ),
        ConsentCheck(
          value: _agreeRole,
          onChanged: (v) => setState(() => _agreeRole = v),
          child: Text(roleConsentText(_role), style: GwText.bodyM.copyWith(color: GwColors.textPrimary)),
        ),
        _PanelButton(_busy ? 'Mendaftarkan...' : 'Daftar', _submit),
        _SwitchLink('Sudah punya akun?', 'Masuk', () => context.go('/login')),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Lupa password
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});
  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  int _step = 0;
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  String? _error;

  Future<void> _next() async {
    setState(() => _error = null);
    final session = ref.read(sessionProvider.notifier);
    final remote = ref.read(backendProvider) != null;
    switch (_step) {
      case 0:
        final err = await session.requestPasswordReset(_email.text);
        if (!mounted) return;
        if (err != null) return setState(() => _error = err);
        showInfo(
          context,
          !remote
              ? 'Kode OTP terkirim ke email (mode lokal: ${SessionNotifier.demoOtp})'
              : !ref.read(showDemoProvider)
              ? 'Kode OTP dikirim ke email. Periksa kotak masuk (atau folder spam).'
              : RegExp(r'127\.0\.0\.1|localhost').hasMatch(ref.read(backendProvider)!.url)
                  ? 'Kode OTP dikirim ke email. Database lokal: buka Mailpit http://127.0.0.1:54324'
                  : 'Kode OTP dikirim ke email. Periksa kotak masuk (atau folder spam).',
        );
        setState(() => _step = 1);
      case 1:
        final err = await session.verifyResetCode(_email.text, _otp.text);
        if (!mounted) return;
        if (err != null) return setState(() => _error = err);
        setState(() => _step = 2);
      default:
        if (_pass.text.length < 8) {
          setState(() => _error = 'Password baru minimal 8 karakter.');
          return;
        }
        if (_pass.text != _pass2.text) {
          setState(() => _error = 'Konfirmasi tidak sama dengan password baru.');
          return;
        }
        final err = await session.setNewPassword(_email.text, _pass.text);
        if (!mounted) return;
        if (err != null) return setState(() => _error = err);
        showInfo(context, 'Password berhasil diperbarui. Silakan masuk.');
        context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthScaffold(title: _step == 1 ? 'Verifikasi kode' : 'Atur ulang password', children: [
      Text(
        switch (_step) {
          0 => 'Masukkan email untuk menerima kode verifikasi (OTP).',
          1 => 'Masukkan 6 digit kode verifikasi yang dikirim ke ${_email.text}.',
          _ => 'Masukkan password baru dan konfirmasinya.',
        },
        style: GwText.bodyM.copyWith(color: GwColors.textSecondary),
      ),
      if (_step == 0) ...[const _Label('Email'), _PanelField(controller: _email, hint: 'Masukkan Email')],
      if (_step == 1) ...[const _Label('Kode OTP'), _PanelField(controller: _otp, hint: '6 digit kode', keyboard: TextInputType.number)],
      if (_step == 2) ...[
        const _Label('Password baru'),
        _PanelField(controller: _pass, hint: 'Masukkan Password', password: true),
        const _Label('Konfirmasi password'),
        _PanelField(controller: _pass2, hint: 'Masukkan Ulang Password', password: true),
      ],
      if (_error != null) _ErrorText(_error!),
      _PanelButton(_step == 2 ? 'Simpan' : 'Kirim', _next),
      _SwitchLink('Ingat password?', 'Masuk', () => context.go('/login')),
    ]);
  }
}

// ---------------------------------------------------------------- Menunggu verifikasi / perbaikan STR (desain Tenakes)
class PendingVerificationPage extends ConsumerStatefulWidget {
  const PendingVerificationPage({super.key});
  @override
  ConsumerState<PendingVerificationPage> createState() => _PendingVerificationPageState();
}

class _PendingVerificationPageState extends ConsumerState<PendingVerificationPage> {
  bool _busy = false;

  Future<void> _upload() async {
    final me = ref.read(currentUserProvider);
    if (me == null) return;
    try {
      final f = await pickStrDocument();
      if (f == null) return;
      setState(() => _busy = true);
      await ref.read(usersProvider.notifier).uploadStrDocument(me: me, file: f);
      if (mounted) nk.toast(context, 'Dokumen STR terunggah. Admin akan memeriksanya.');
    } catch (e) {
      if (mounted) nk.toast(context, nk.errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(currentUserProvider);
    final revision = u?.strStatus == 'revision';
    final hasDoc = u?.strDocumentPath != null;
    return nk.NakesPage(
      title: revision ? 'Perbaiki dokumen STR' : 'Menunggu verifikasi',
      subtitle: 'Status aktivasi akun',
      children: [
        nk.Panel(
          color: revision ? const Color(0xFFFFF0F0) : nk.NakesColors.brandSoft,
          children: [
            Text(
              revision ? 'Dokumen perlu diperbaiki' : (hasDoc ? 'Dokumen diterima' : 'Dokumen STR belum diunggah'),
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: revision ? nk.NakesColors.red : nk.NakesColors.brand),
            ),
            Text(revision
                ? (u?.strReviewNote ?? '')
                : 'Admin sedang meninjau STR ${u?.strNumber ?? '-'} atas nama ${u?.name ?? ''}. '
                    'Dashboard dan konsultasi tersedia setelah admin menyetujui STR.'),
          ],
        ),
        nk.Panel(children: [
          const nk.Label('Dokumen STR'),
          Text(hasDoc ? u!.strDocumentPath!.split('/').last : 'Belum ada berkas'),
          const Text('PDF/JPG/PNG maksimal 5 MB. Hanya Anda dan admin yang dapat melihat dokumen ini.',
              style: TextStyle(fontSize: 12, color: nk.NakesColors.muted)),
        ]),
        nk.ActionButton(
          _busy ? 'Mengunggah…' : (revision ? 'Perbaiki pengajuan' : (hasDoc ? 'Ganti dokumen STR' : 'Unggah dokumen STR')),
          _busy ? null : _upload,
        ),
        if (ref.watch(showDemoProvider))
          const Text('Demo: keluar lalu masuk sebagai Admin untuk memverifikasi atau meminta perbaikan.',
              style: TextStyle(fontSize: 12, color: nk.NakesColors.muted)),
        nk.ActionButton('Keluar', () => ref.read(sessionProvider.notifier).logout(), secondary: true),
      ],
    );
  }
}
