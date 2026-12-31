import '../models.dart';
import 'fmt.dart' show bn;
import 'kinship.dart';

/// A birthday or a মৃত্যুবার্ষিকী coming up in the পারিবারিক বৃক্ষ.
class FamilyOccasion {
  final Relative person;

  /// true = জন্মদিন, false = মৃত্যুবার্ষিকী.
  final bool birthday;

  /// Days from today: 0 = today.
  final int days;

  /// The age turned (birthday; 0 when the birth year is not known) or which
  /// anniversary it is.
  final int count;

  /// `yyyy-MM-dd` of the day itself.
  final String date;

  const FamilyOccasion({
    required this.person,
    required this.birthday,
    required this.days,
    required this.count,
    required this.date,
  });
}

/// How the wish should speak, from where the viewer sits in the tree.
enum WishTone {
  parent,
  grandparent,
  spouse,
  child,
  grandchild,
  elderSibling,
  youngerSibling,
  elder,
  younger,
  peer,
}

/// The tones spoken to with আপনি.
const _respectful = {
  WishTone.parent,
  WishTone.grandparent,
  WishTone.elder,
  WishTone.peer,
};

bool wishIsRespectful(WishTone t) => _respectful.contains(t);

/// The tone for [person] as [kin]'s viewer sees them. Without a place in the
/// tree (the account never said who it is) every wish is a polite one.
WishTone wishToneFor(Relative person, Kinship? kin) {
  final path = kin?.paths[person.id];
  if (kin == null || path == null || person.id == kin.viewer) {
    return WishTone.peer;
  }
  final code = path.code;
  switch (code) {
    case 'F' || 'M':
      return WishTone.parent;
    case 'H' || 'W':
      return WishTone.spouse;
    case 'S' || 'D':
      return WishTone.child;
    case 'B' || 'Z':
      return kin.older(person.id, kin.viewer) == false
          ? WishTone.youngerSibling
          : WishTone.elderSibling;
  }
  final gen = kin.generation(person.id) ?? 0;
  if (gen >= 2 && code.length == 2) return WishTone.grandparent;
  if (gen <= -2 && code.length == 2) return WishTone.grandchild;
  if (gen > 0) return WishTone.elder;
  if (gen < 0) return WishTone.younger;
  return switch (kin.older(person.id, kin.viewer)) {
    true => WishTone.elder,
    false => WishTone.younger,
    null => WishTone.peer,
  };
}

/// The editable text of a wish card.
class WishText {
  final String title;
  final String message;
  final String signature;
  const WishText(this.title, this.message, this.signature);
}

/// "বড় ভাই" → "ভাই": the age word reads oddly when addressing someone.
String _bare(String relation) =>
    relation.replaceFirst(RegExp(r'^(বড়|ছোট) '), '');

/// How many local templates [wishTemplate] has for this occasion, so the
/// sheet's "আরেকটা" button can cycle through all of them.
int wishTemplateCount(bool birthday, WishTone tone) =>
    birthday ? _birthday(tone, '', '', 0).length : _death('', '', 0).length;

/// The [variant]th ready-made wish for [o]. [relation] is the kinship word
/// ("মা", "চাচা") or empty when unknown; [signer] is the closing line
/// without the dash, or empty.
WishText wishTemplate(
  FamilyOccasion o,
  WishTone tone,
  String relation,
  String signer,
  int variant,
) {
  final p = o.person;
  final name = p.short;
  final rel = relation.trim();
  final sig = signer.trim().isEmpty ? '' : '— ${signer.trim()}';
  if (o.birthday) {
    final list = _birthday(tone, name, _bare(rel), o.count);
    final address = switch (tone) {
      WishTone.parent ||
      WishTone.grandparent ||
      WishTone.elderSibling ||
      WishTone.elder => rel.isEmpty ? name : _bare(rel),
      WishTone.spouse => 'প্রিয় $name',
      _ => name,
    };
    return WishText('শুভ জন্মদিন, $address', list[variant % list.length], sig);
  }
  final full = '${honorOf(p)}${p.name}';
  final list = _death(full, rel, o.count);
  return WishText(
    '${bnOrdinal(o.count)} মৃত্যুবার্ষিকী',
    list[variant % list.length],
    sig,
  );
}

/// The tone's birthday wishes. With [age] 0 (a birthday saved without the
/// year) the age is never said: "এত বছরের" / "নতুন বছরে" stand in for it.
List<String> _birthday(WishTone t, String name, String rel, int age) {
  final aOf = age > 0 ? '${bn(age)} বছরের' : 'এত বছরের';
  final aTo = age > 0 ? '${bn(age)} বছরে' : 'নতুন বছরে';
  return switch (t) {
    WishTone.parent => [
      '${rel.isEmpty ? '' : '$rel, '}আপনার দোয়া আর ভালোবাসাই আমার জীবনের সবচেয়ে বড় সম্পদ। আল্লাহ আপনাকে সুস্থ রাখুন, দীর্ঘ নেক হায়াত দান করুন। জন্মদিনে অনেক অনেক ভালোবাসা।',
      'আপনার হাসিমুখই আমাদের পরিবারের আলো। নতুন বছরটা কাটুক সুস্থতা, শান্তি আর আনন্দে — আল্লাহ আপনাকে আমাদের মাথার ওপর ছায়া হয়ে রাখুন।',
      'জীবনের প্রতিটা ধাপে আপনি পাশে ছিলেন বলেই আজ আমি এখানে। আপনার জন্য রইল অফুরন্ত শ্রদ্ধা, ভালোবাসা আর দোয়া।',
    ],
    WishTone.grandparent => [
      'আপনার গল্প, আদর আর দোয়ায় আমাদের শৈশব ভরা। আল্লাহ আপনাকে সুস্থ ও হাসিখুশি রাখুন, আরও বহু বছর আমাদের মাঝে রাখুন।',
      '$aOf অভিজ্ঞতা আর ভালোবাসায় ভরা আপনার জীবন আমাদের পথ দেখায়। জন্মদিনে আপনার জন্য অনেক দোয়া ও শ্রদ্ধা।',
    ],
    WishTone.spouse => [
      'তোমার সাথে প্রতিটা দিনই আমার কাছে বিশেষ, তবে আজকের দিনটা একটু বেশি। জীবনের পথচলায় তুমি আমার সবচেয়ে বড় ভরসা। ভালোবাসি।',
      'আমাদের সংসারের সব হাসি-আনন্দের পেছনের মানুষটা তুমি। আল্লাহ তোমাকে সুস্থ রাখুন, আমাদের পথচলা আরও সুন্দর হোক।',
      'আরেকটা বছর তোমার পাশে কাটানোর সুযোগ পেলাম — এর চেয়ে বড় উপহার আর কী! নতুন বছরটা তোমার স্বপ্নগুলোর মতোই সুন্দর হোক।',
    ],
    WishTone.child => [
      'আমার আদরের $name, তুমি আমাদের ঘরের আলো। আল্লাহ তোমাকে নেক হায়াত, সুস্থতা আর অনেক বড় মানুষ হওয়ার তৌফিক দিন।',
      '$aTo পা দিলে তুমি! স্বপ্নগুলো বড় হোক, হাসিটা কখনো না ফুরাক। অনেক অনেক দোয়া আর ভালোবাসা রইল।',
      'যেদিন তুমি এলে, সেদিন থেকে আমাদের পৃথিবীটাই বদলে গেছে। ভালো থেকো, ভালো মানুষ হও — এই দোয়া সবসময়।',
    ],
    WishTone.grandchild => [
      'আমাদের সোনামণি $name, তোমার হাসিতেই ঘর ভরে থাকে। আল্লাহ তোমাকে সুস্থ রাখুন, অনেক বড় করুন।',
      '$aTo পা দিলে, দাদু-ভাই! পড়াশোনা আর খেলাধুলায় এগিয়ে যাও, সবার চোখের মণি হয়ে থাকো। অনেক আদর আর দোয়া।',
    ],
    WishTone.elderSibling => [
      '${rel.isEmpty ? '' : '$rel, '}ছোটবেলা থেকে তুমি আমার বন্ধু আর অভিভাবক দুটোই। জন্মদিনে তোমার জন্য অনেক দোয়া — ভালো থেকো সবসময়।',
      'যখনই দরকার হয়েছে, তোমাকে পাশে পেয়েছি। নতুন বছরটা তোমার জন্য বয়ে আনুক সুস্থতা, সাফল্য আর অনেক আনন্দ।',
    ],
    WishTone.youngerSibling => [
      'ঝগড়া-খুনসুটি যতই হোক, তুমি আমার সবচেয়ে কাছের মানুষদের একজন। নতুন বছরটা ভরে উঠুক সাফল্য আর আনন্দে।',
      'আমার প্রিয় $name, বড় হয়ে গেলেও আমার কাছে তুমি সেই ছোট্টটিই রয়ে যাবে। সব স্বপ্ন পূরণ হোক — অনেক ভালোবাসা।',
    ],
    WishTone.elder => [
      'আপনার স্নেহ আর দোয়া সবসময় আমাদের সাথে থাকে। জন্মদিনে আপনার সুস্বাস্থ্য ও দীর্ঘায়ু কামনা করি। ভালো থাকবেন।',
      'পরিবারের প্রতিটা আয়োজনে আপনার উপস্থিতি আমাদের আনন্দ বাড়িয়ে দেয়। আল্লাহ আপনাকে সুস্থ ও হাসিখুশি রাখুন।',
    ],
    WishTone.younger => [
      'জন্মদিনে তোমার জন্য অনেক দোয়া ও ভালোবাসা। জীবনের প্রতিটা দিন কাটুক হাসি-আনন্দে, সব স্বপ্ন পূরণ হোক।',
      '$aOf এই নতুন পথচলা হোক আরও উজ্জ্বল। পড়াশোনা, কাজ — সবকিছুতে এগিয়ে যাও। ভালো থেকো।',
    ],
    WishTone.peer => [
      'নতুন বছরটা আপনার জীবনে বয়ে আনুক সুস্থতা, সাফল্য আর অফুরন্ত আনন্দ। অনেক শুভকামনা রইল।',
      'আপনার মতো মানুষ পরিবারে আছেন বলে আমরা গর্বিত। আল্লাহ আপনাকে ভালো রাখুন, সব চাওয়া পূরণ করুন।',
    ],
  };
}

List<String> _death(String full, String rel, int nth) {
  const pron = 'তাঁর';
  final who = rel.isEmpty ? full : 'আমাদের প্রিয় $rel $full';
  return [
    'আজ ${bnGenitive(who)} ${bnOrdinal(nth)} মৃত্যুবার্ষিকী। আল্লাহ $pron সব গুনাহ মাফ করুন, কবরকে প্রশস্ত ও আলোকিত করুন এবং জান্নাতুল ফেরদৌস নসিব করুন। সবার কাছে $pron জন্য দোয়া চাই।',
    '${bn(nth)} বছর হলো আপনি নেই, তবু প্রতিটা দিন আপনার স্মৃতি আমাদের সাথে। আল্লাহ আপনাকে জান্নাতের উঁচু মাকাম দান করুন — আমিন।',
    'যত দিন যায়, ${bnGenitive(who)} শূন্যতা তত গভীর হয়। $pron রেখে যাওয়া ভালোবাসা আর শিক্ষাই আমাদের পথের আলো। আল্লাহ $pron প্রতি রহম করুন।',
  ];
}
