import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../platform.dart';
import '../services/tree_files.dart';
import '../util/fmt.dart';
import '../util/tree_file.dart';
import '../widgets/parts.dart';
import '../widgets/row_parts.dart';

/// Brings a tree in from a file.
Future<void> openImportSheet(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  // The first page, where this may be opened, goes once there are people.
  final store = context.read<Store>();
  final done = await showAppSheet<(String, VoidCallback)>(
    context,
    (_) => _ImportForm(store),
    locked: true,
  );
  if (done != null) showToast(messenger, done.$1, undo: done.$2);
}

/// Puts the whole tree in a file.
Future<void> openExportSheet(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final store = context.read<Store>();
  final done = await showAppSheet<String>(
    context,
    (_) => _ExportForm(store),
    locked: true,
  );
  if (done != null) showToast(messenger, done);
}

/// The two buttons below a form; the second one closes it.
class _Buttons extends StatelessWidget {
  final Widget main;
  final bool busy;

  const _Buttons({required this.main, required this.busy});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      main,
      const SizedBox(height: 8),
      AppButton(
        'থাক',
        key: const ValueKey('file_cancel'),
        kind: ButtonKind.soft,
        onTap: busy ? null : () => Navigator.pop(context),
      ),
    ],
  );
}

class _ImportForm extends StatefulWidget {
  final Store store;

  const _ImportForm(this.store);

  @override
  State<_ImportForm> createState() => _ImportFormState();
}

class _ImportFormState extends State<_ImportForm> {
  TreeFile? _file;
  TreeMerge? _merge;
  bool _busy = false;
  String? _error;

  /// Photos made ready, out of how many.
  (int, int)? _photos;

  Future<void> _pick() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    TreeFile? file;
    try {
      file = await pickTreeFile();
    } on TreeFileException catch (e) {
      error = e.message;
    } catch (e) {
      debugPrint('import: $e');
      error = 'ফাইলটি খোলা গেল না। আবার চেষ্টা করুন।';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
      if (file != null) {
        _file = file;
        _merge = widget.store.mergeFile(file);
      }
    });
  }

  Future<void> _bring() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    try {
      final (:merge, :lost, :undo) = await widget.store.importTree(
        _file!,
        photo: (base64) => compute(photoFromFile, base64),
        onPhoto: (done, of) {
          if (mounted) setState(() => _photos = (done + 1, of));
        },
      );
      if (!mounted) return;
      nav.pop((
        '${merge.added == 0 ? 'খালি তথ্যগুলো বসানো হয়েছে' : '${bn(merge.added)} জন বৃক্ষে এসেছেন'}'
            '${lost == 0 ? '' : '। ${bn(lost)}টি ছবি পড়া যায়নি'}',
        undo,
      ));
    } catch (e) {
      debugPrint('import: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _photos = null;
        _error = 'বৃক্ষে আনা গেল না। আবার চেষ্টা করুন।';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _merge == null ? _ask() : _show(_merge!),
    ),
  );

  List<Widget> _ask() => [
    const SheetHead(
      'ফাইল থেকে আনুন',
      'ফ্যামিলি অ্যাপের বৃক্ষের সেটিংস থেকে, বা এই অ্যাপের “ফাইলে রাখুন” থেকে নেওয়া ফাইল বাছুন।',
    ),
    FormError(_error),
    _Buttons(
      busy: _busy,
      main: AppButton(
        'ফাইল বাছুন',
        key: const ValueKey('file_pick'),
        icon: LucideIcons.folderOpen,
        busy: _busy,
        onTap: _pick,
      ),
    ),
  ];

  List<Widget> _show(TreeMerge m) {
    final s = widget.store;
    final self = s.me == null ? m.edit[m.self] : null;
    final had = s.graph.real.isNotEmpty;
    final photos = _photos;
    return [
      SheetHead(
        m.isEmpty
            ? 'নতুন কিছু নেই'
            : m.added == 0
            ? 'খালি তথ্য বসাবেন?'
            : '${bn(m.added)} জনকে আনবেন?',
        m.isEmpty
            ? 'এই ফাইলের সবাই আর তাঁদের তথ্য আগেই এই বৃক্ষে আছে।'
            : [
                if (m.photos.isNotEmpty) '${bn(m.photos.length)}টি ছবিও আসবে।',
                if (m.filled > 0)
                  'আগে থেকে থাকা ${bn(m.filled)} জনের খালি তথ্য বসবে, লেখা তথ্য বদলাবে না।',
                if (self != null)
                  'এই বৃক্ষে আপনি হবেন ${self.name}। ভুল হলে সেটিং থেকে বদলাবেন।',
              ].join(' '),
      ),
      if (had && m.added > 0)
        const NoteBox(
          tone: Tone.warn,
          icon: LucideIcons.triangleAlert,
          title: 'কেউ দুবার আসতে পারেন',
          detail: 'কাউকে আগে নিজে হাতে যোগ করে থাকলে ফাইল থেকে তিনি আলাদা মানুষ হয়ে আসবেন।',
        ),
      if (photos != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Txt.sub('ছবি ${bn(photos.$1)}/${bn(photos.$2)}'),
        ),
      FormError(_error),
      if (m.isEmpty)
        AppButton(
          'ঠিক আছে',
          key: const ValueKey('file_cancel'),
          onTap: () => Navigator.pop(context),
        )
      else
        _Buttons(
          busy: _busy,
          main: AppButton(
            'বৃক্ষে আনুন',
            key: const ValueKey('file_import'),
            busy: _busy,
            onTap: _bring,
          ),
        ),
    ];
  }
}

class _ExportForm extends StatefulWidget {
  final Store store;

  const _ExportForm(this.store);

  @override
  State<_ExportForm> createState() => _ExportFormState();
}

class _ExportFormState extends State<_ExportForm> {
  /// The file is made once, for sharing and saving alike.
  Uint8List? _bytes;
  int _lost = 0;

  /// Which button was pressed.
  bool? _sharing;
  String? _error;
  (int, int)? _photos;

  Future<Uint8List> _make() async {
    final (:file, :lost) = await widget.store.exportTree(
      onPhoto: (done, of) {
        if (mounted) setState(() => _photos = (done + 1, of));
      },
    );
    _lost = lost;
    return compute(writeTreeFile, file);
  }

  Future<void> _go({required bool share}) async {
    if (_sharing != null) return;
    setState(() {
      _sharing = share;
      _error = null;
    });
    final nav = Navigator.of(context);
    try {
      final bytes = _bytes ??= await _make();
      final kept = share || await saveTreeFile(bytes);
      if (share) await shareTreeFile(bytes);
      if (!mounted) return;
      final missing = _lost == 0
          ? null
          : '${bn(_lost)}টি ছবি আনা যায়নি, ফাইলে নেই';
      if (kept && (!share || missing != null)) {
        return nav.pop(
          share
              ? missing
              : 'ফাইলটি রাখা হলো${missing == null ? '' : '। $missing'}',
        );
      }
      if (kept) return nav.pop();
      setState(() => _sharing = null);
    } catch (e) {
      debugPrint('export: $e');
      if (!mounted) return;
      setState(() {
        _sharing = null;
        _error = 'ফাইলটি তৈরি করা গেল না। আবার চেষ্টা করুন।';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = _photos;
    final busy = _sharing != null;
    // A computer's own dialog asks where to; a phone's is for sending.
    final phone = !isDesktop && !kIsWeb;
    return PopScope(
      canPop: !busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHead(
            'ফাইলে রাখুন',
            '${bn(widget.store.graph.real.length)} জনের সব তথ্য আর ছবি একটি ফাইলে যাবে। '
                '“ফাইল থেকে আনুন” দিয়ে ফাইলটি আবার বৃক্ষে আনা যায়।',
          ),
          const NoteBox(
            tone: Tone.warn,
            icon: LucideIcons.lockOpen,
            title: 'ফাইলটিতে তালা নেই',
            detail: 'যিনি ফাইলটি পাবেন তিনিই সবার মোবাইল নম্বর, ঠিকানা আর ছবি দেখতে পারবেন।',
          ),
          if (busy && photos != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Txt.sub('ছবি ${bn(photos.$1)}/${bn(photos.$2)}'),
            ),
          FormError(_error),
          if (phone) ...[
            AppButton(
              'পাঠান',
              key: const ValueKey('file_share'),
              icon: LucideIcons.share2,
              kind: ButtonKind.soft,
              busy: _sharing == true,
              onTap: busy ? null : () => _go(share: true),
            ),
            const SizedBox(height: 8),
          ],
          _Buttons(
            busy: busy,
            main: AppButton(
              phone ? 'ফোনে রাখুন' : 'ফাইল রাখুন',
              key: const ValueKey('file_save'),
              icon: LucideIcons.download,
              busy: _sharing == false,
              onTap: busy ? null : () => _go(share: false),
            ),
          ),
        ],
      ),
    );
  }
}
