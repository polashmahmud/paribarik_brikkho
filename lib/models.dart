/// One marriage, kept on both people.
class RelativeSpouse {
  final String id;
  final int? year;

  const RelativeSpouse(this.id, [this.year]);

  Map<String, dynamic> toJson() => {'id': id, 'year': ?year};
}

/// A person in the family tree.
///
/// Only the father, the mother and the spouses are stored. Siblings and
/// children come from shared parents, and every kinship word is worked out
/// for whoever is looking; see `util/kinship.dart`.
class Relative {
  String id;
  String name;
  String nick;

  /// 'm' or 'f'. The kinship words need it (চাচা or ফুফু).
  String gender;
  String? fatherId;
  String? motherId;
  List<RelativeSpouse> spouses;

  /// ধর্ম ভাই-বোন: brothers and sisters by bond, not by parents. Kept on both
  /// people, like [spouses].
  List<String> bonds;

  /// `yyyy-MM-dd`, or null when only the year, the day or nothing is known.
  String? birth;
  int? birthYear;

  /// `MM-dd`, when the year is not given: many would rather not say it.
  String? birthDay;

  /// [birthYear] is a guess.
  bool approx;
  bool dead;
  String? death;
  int? deathYear;
  List<String> phones;
  List<String> emails;

  /// By platform (see `kSocialKinds`): a username, a number or a full link,
  /// as typed.
  Map<String, String> social;
  String place;
  String job;
  String blood;
  String note;

  /// The photo's file; see `FileBox`.
  String? photoId;

  /// An "অজানা বাবা/মা": holds siblings together before their parents' names
  /// are known. It has no name and stays out of the lists.
  bool placeholder;

  Relative({
    required this.id,
    this.name = '',
    this.nick = '',
    this.gender = 'm',
    this.fatherId,
    this.motherId,
    List<RelativeSpouse>? spouses,
    List<String>? bonds,
    this.birth,
    this.birthYear,
    this.birthDay,
    this.approx = false,
    this.dead = false,
    this.death,
    this.deathYear,
    List<String>? phones,
    List<String>? emails,
    Map<String, String>? social,
    this.place = '',
    this.job = '',
    this.blood = '',
    this.note = '',
    this.photoId,
    this.placeholder = false,
  }) : spouses = spouses ?? [],
       bonds = bonds ?? [],
       phones = phones ?? [],
       emails = emails ?? [],
       social = social ?? {};

  bool get isMale => gender == 'm';

  /// The birthday's `MM-dd`, when the day is known.
  String? get birthMd => birth?.substring(5, 10) ?? birthDay;

  /// The age they turn in [year]; null when the day is known without a year.
  int? turnsIn(int year) =>
      birth == null ? null : year - int.parse(birth!.substring(0, 4));

  /// What lists and headings call them.
  String get short => nick.isNotEmpty ? nick : name;

  Relative copy() => Relative.fromJson(id, toJson());

  /// As core-api keeps it, less the id. An empty text is sent as null.
  Map<String, dynamic> toJson() {
    String? text(String s) => s.isEmpty ? null : s;
    return {
      'name': text(name),
      'placeholder': placeholder,
      'nick': text(nick),
      'gender': gender,
      'father_id': fatherId,
      'mother_id': motherId,
      'spouses': [for (final s in spouses) s.toJson()],
      'bonds': [...bonds],
      'birth': birth,
      'birth_year': birthYear,
      'birth_day': birthDay,
      'approx': approx,
      'dead': dead,
      'death': death,
      'death_year': deathYear,
      'phones': [...phones],
      'emails': [...emails],
      'social': {...social},
      'place': text(place),
      'job': text(job),
      'blood': text(blood),
      'note': text(note),
      'photo_id': photoId,
    };
  }

  factory Relative.fromJson(String id, Map<String, dynamic> j) {
    List<T> list<T>(String key) => [...?(j[key] as List?)?.cast<T>()];
    final social = j['social'];
    return Relative(
      id: id,
      name: j['name'] as String? ?? '',
      nick: j['nick'] as String? ?? '',
      gender: j['gender'] as String,
      fatherId: j['father_id'] as String?,
      motherId: j['mother_id'] as String?,
      spouses: [
        for (final s in list<Map<String, dynamic>>('spouses'))
          RelativeSpouse(s['id'] as String, s['year'] as int?),
      ],
      bonds: list('bonds'),
      birth: j['birth'] as String?,
      birthYear: j['birth_year'] as int?,
      birthDay: j['birth_day'] as String?,
      approx: j['approx'] as bool,
      dead: j['dead'] as bool,
      death: j['death'] as String?,
      deathYear: j['death_year'] as int?,
      phones: list('phones'),
      emails: list('emails'),
      social: {
        if (social is Map)
          for (final MapEntry(:key, :value) in social.entries)
            if (value != null) '$key': '$value',
      },
      place: j['place'] as String? ?? '',
      job: j['job'] as String? ?? '',
      blood: j['blood'] as String? ?? '',
      note: j['note'] as String? ?? '',
      photoId: j['photo_id'] as String?,
      placeholder: j['placeholder'] as bool,
    );
  }
}

enum Role { owner, editor, viewer }

/// An account that is in the tree.
class Member {
  /// Null for the owner.
  final int? id;
  final String name;

  /// Null unless the owner is asking, or it is one's own.
  final String? phone;
  final Role role;

  /// Which person in the tree they are.
  final String? selfId;
  final bool me;

  const Member({
    this.id,
    this.name = '',
    this.phone,
    required this.role,
    this.selfId,
    this.me = false,
  });

  factory Member.fromJson(Map<String, dynamic> j) => Member(
    id: j['id'] as int?,
    name: j['name'] as String? ?? '',
    phone: j['phone'] as String?,
    role: Role.values.byName(j['role'] as String),
    selfId: j['self_id'] as String?,
    me: j['me'] as bool,
  );
}
