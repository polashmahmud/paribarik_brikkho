import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../platform.dart';
import '../theme.dart';
import '../widgets/guide_parts.dart';
import '../widgets/parts.dart';
import '../widgets/row_parts.dart';

/// How to do each everyday job, one card a job.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  static const _jobs = [
    (
      LucideIcons.userPlus,
      'আত্মীয় যোগ করা',
      [
        '“বৃক্ষ” পাতায় যাঁর আত্মীয় যোগ করবেন তাঁর কার্ডে চাপুন, তিনি মাঝে আসবেন।',
        'চারপাশের খালি ঘরে চাপুন: বাবা, মা, ভাই, বোন, ছেলে, মেয়ে বা জীবনসঙ্গী।',
        'নাম দিলেই হবে। ছবি, জন্মদিন আর নম্বর চাইলে তখনই দিন, নইলে পরে।',
      ],
    ),
    (
      LucideIcons.treeDeciduous,
      'বৃক্ষে ঘোরা',
      [
        'যে কার্ডে চাপবেন তিনি মাঝে আসবেন, তাঁর বাবা-মা ওপরে আর সন্তান নিচে।',
        'মাঝের কার্ডে আবার চাপলে তাঁর সব তথ্য খুলবে।',
        '“আমার কাছে” চাপলে নিজের জায়গায় ফিরবেন।',
      ],
    ),
    (
      LucideIcons.eye,
      'কে কার কী হন',
      [
        'সম্পর্কের নাম আপনার জায়গা থেকে বসে: চাচা, মামা, ভাগ্নে, বেয়াই।',
        'বৃক্ষের ওপরে “চোখে দেখছেন” চেপে অন্য কাউকে বাছলে তাঁর জায়গা থেকে দেখবেন।',
      ],
    ),
    (
      LucideIcons.keyRound,
      'আত্মীয়দের বৃক্ষ দেখানো',
      [
        'সেটিং থেকে “কারা আছেন” খুলে কোড তৈরি করুন আর আত্মীয়কে পাঠান।',
        'তিনি নিজের মোবাইল নম্বরে অ্যাকাউন্ট খুলে কোডটি দিলে এই বৃক্ষ দেখবেন।',
        'শুরুতে সবাই শুধু দেখতে পারেন। তাঁর নামে চেপে বদলানোর অনুমতি দিতে পারবেন।',
      ],
    ),
    (
      LucideIcons.cake,
      'জন্মদিন ও স্মরণ',
      [
        '“দিন” পাতায় সামনের জন্মদিন আর মৃত্যুবার্ষিকী আছে।',
        'কারও পাশে কার্ডের চিহ্নে চেপে শুভেচ্ছা কার্ড বানিয়ে পাঠান।',
      ],
    ),
    (
      LucideIcons.baby,
      'বাবা বা মা বদলানো',
      [
        'মানুষটির পাতা থেকে এডিটে গিয়ে বাবা বা মা বেছে নিন।',
        'বাবা এক, মা আলাদা হলে সৎ ভাই-বোন হিসেবে দেখাবে।',
      ],
    ),
    (
      LucideIcons.fileInput,
      'ফাইলে রাখা ও আনা',
      [
        'সেটিং থেকে “ফাইলে রাখুন” চাপলে পুরো বৃক্ষ ছবিসহ একটি ফাইলে যায়।',
        '“ফাইল থেকে আনুন” চেপে সেই ফাইল, বা ফ্যামিলি অ্যাপের বৃক্ষের সেটিংস থেকে নেওয়া ফাইল বাছুন।',
        'আগে থেকে যা লেখা আছে তা বদলায় না, নতুন মানুষ আর খালি তথ্যগুলো যোগ হয়।',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'কীভাবে ব্যবহার করবেন',
    children: [
      for (final (icon, title, steps) in _jobs)
        _Job(icon, title, NumberedSteps(steps)),
      if (isDesktop)
        const _Job(LucideIcons.keyboard, 'কিবোর্ড ও মাউস', _Keys()),
    ],
  );
}

class _Job extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget body;

  const _Job(this.icon, this.title, this.body);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 36),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconTile(icon),
            const SizedBox(width: 12),
            Expanded(child: Txt.b(title, size: AppText.section)),
          ],
        ),
        const SizedBox(height: 14),
        body,
      ],
    ),
  );
}

class _Keys extends StatelessWidget {
  const _Keys();

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      // A browser keeps these for itself.
      if (!kIsWeb) ...[
        Fact('Ctrl + 1, 2, 3, 4', 'বৃক্ষ, তালিকা, দিন, সেটিং'),
        Fact('Ctrl + N', 'মাঝের জনের নতুন আত্মীয়'),
        Fact('F5', 'সার্ভারের সাথে মিলিয়ে নিন'),
      ],
      Fact('Ctrl + F', 'তালিকায় খুঁজুন'),
      Fact('Enter', 'ফর্মের মূল বাটন'),
      Fact('Esc', 'বন্ধ করুন বা ফিরুন'),
    ],
  );
}
