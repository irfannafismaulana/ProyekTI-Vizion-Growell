import 'core/zscore.dart';

/// Peran pengguna sesuai SRS v3.2 (Batasan "Hak akses per peran").
enum Role { parent, teen, health, admin }

extension RoleLabel on Role {
  String get label => switch (this) {
        Role.parent => 'Orang tua',
        Role.teen => 'Remaja',
        Role.health => 'Tenaga kesehatan',
        Role.admin => 'Admin',
      };
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.role,
    this.strNumber,
    this.verified = false,
    this.title,
    this.specialty,
    this.experienceYears,
    this.workplace,
    this.strDocumentPath,
    this.strReviewNote,
    this.avatarPath,
    this.consentVersion,
    this.consentAt,
  });

  /// Versi Kebijakan Privasi & Syarat yang disetujui; null = belum menyetujui.
  final String? consentVersion;
  final DateTime? consentAt;

  /// Jalur foto profil di bucket privat `avatars` (`u/<id>/...`); null = belum ada foto.
  final String? avatarPath;

  /// Catatan admin bila dokumen STR perlu diperbaiki (status "Perlu perbaikan").
  final String? strReviewNote;

  /// Status pengajuan STR nakes: verified / revision / pending.
  String get strStatus => verified ? 'verified' : (strReviewNote != null ? 'revision' : 'pending');

  /// Jalur dokumen STR di bucket privat `str-documents` (PRD F2); null = belum diunggah.
  final String? strDocumentPath;

  final String id;
  final String name;
  final String email;

  /// Prototype lokal: disimpan polos di memori. Versi Supabase memakai hash (ER-6.5).
  final String password;
  final Role role;

  /// Nomor STR tenaga kesehatan; akun aktif setelah diverifikasi admin.
  final String? strNumber;
  final bool verified;
  final String? title;
  final String? specialty;
  final int? experienceYears;
  final String? workplace;

  bool get isVerifiedHealth => role == Role.health && verified;

  AppUser copyWith({
    bool? verified,
    String? password,
    String? name,
    String? strDocumentPath,
    String? strReviewNote,
    bool clearReviewNote = false,
    String? avatarPath,
    bool clearAvatar = false,
    String? workplace,
    String? consentVersion,
    DateTime? consentAt,
  }) =>
      AppUser(
        consentVersion: consentVersion ?? this.consentVersion,
        consentAt: consentAt ?? this.consentAt,
        avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
        strDocumentPath: strDocumentPath ?? this.strDocumentPath,
        strReviewNote: clearReviewNote ? null : (strReviewNote ?? this.strReviewNote),
        id: id,
        name: name ?? this.name,
        email: email,
        password: password ?? this.password,
        role: role,
        strNumber: strNumber,
        verified: verified ?? this.verified,
        title: title,
        specialty: specialty,
        experienceYears: experienceYears,
        workplace: workplace ?? this.workplace,
      );
}

class Child {
  const Child({
    required this.id,
    required this.parentId,
    required this.name,
    required this.sex,
    required this.birthDate,
    required this.posyandu,
    required this.region,
    this.photoPath,
  });

  /// Jalur foto anak di bucket privat `avatars` (`c/<id anak>/...`); null = belum ada foto.
  final String? photoPath;

  Child copyWith({
    String? photoPath,
    bool clearPhoto = false,
    String? name,
    Sex? sex,
    DateTime? birthDate,
    String? posyandu,
    String? region,
  }) =>
      Child(
        id: id,
        parentId: parentId,
        name: name ?? this.name,
        sex: sex ?? this.sex,
        birthDate: birthDate ?? this.birthDate,
        posyandu: posyandu ?? this.posyandu,
        region: region ?? this.region,
        photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
      );

  final String id;
  final String parentId;
  final String name;
  final Sex sex;
  final DateTime birthDate;
  final String posyandu;
  final String region;

  int ageDaysAt(DateTime d) => ageInDays(birthDate, d);
  int get ageDays => ageDaysAt(DateTime.now());
  double get ageMonths => ageDays / 30.4375;
}

class Measurement {
  const Measurement({
    required this.id,
    required this.childId,
    required this.date,
    required this.weightKg,
    required this.heightCm,
    required this.result,
    this.photoPath,
  });

  final String id;
  final String childId;
  final DateTime date;
  final double weightKg;
  final double heightCm;
  final GrowthResult result;

  /// Foto anak di bucket privat `photos` (PRD F3), bila pengukuran disertai foto.
  final String? photoPath;
}

class Food {
  const Food({
    required this.id,
    required this.name,
    required this.group,
    required this.kcal,
    required this.protein,
    required this.carb,
    required this.fat,
    required this.fiber,
    this.animalProtein = false,
  });

  final String id;
  final String name;

  /// Kelompok pangan: Karbohidrat, Protein hewani, Protein nabati, Sayur, Buah, Susu & olahan.
  final String group;

  /// Kandungan per 100 g bagian yang dapat dimakan (perkiraan, perlu diverifikasi dengan TKPI).
  final double kcal;
  final double protein;
  final double carb;
  final double fat;
  final double fiber;
  final bool animalProtein;

  bool get highProtein => protein >= 10;
}

enum Meal { pagi, siang, malam, selingan }

extension MealLabel on Meal {
  String get label => switch (this) {
        Meal.pagi => 'Pagi',
        Meal.siang => 'Siang',
        Meal.malam => 'Malam',
        Meal.selingan => 'Selingan',
      };
}

class FoodEntry {
  const FoodEntry({
    required this.id,
    required this.childId,
    required this.date,
    required this.meal,
    required this.foodId,
    required this.grams,
    this.photoPath,
  });

  final String id;
  final String childId;
  final DateTime date;
  final Meal meal;
  final String foodId;
  final double grams;

  /// Foto makanan di bucket privat `photos` (PRD F3); satu foto bisa dipakai beberapa entri.
  final String? photoPath;
}

class Article {
  const Article({
    required this.id,
    required this.title,
    required this.summary,
    required this.body,
    required this.audience,
    required this.minutes,
    this.isReel = false,
    this.category = 'Edukasi',
    this.cover,
    this.sources = const [],
  });

  final String id;
  final String title;
  final String summary;

  /// Isi artikel. Format sederhana per paragraf (dipisah baris kosong):
  /// `## Subjudul`, baris `• poin`, dan `> catatan penting` (kotak sorotan).
  final String body;

  /// Kategori untuk filter di halaman Artikel (mis. "Stunting", "ASI & MPASI").
  final String category;

  /// Ilustrasi sampul di `assets/edu/` (opsional).
  final String? cover;

  /// Rujukan resmi yang dipakai menyusun artikel.
  final List<ArticleSource> sources;

  /// Peran yang menjadi sasaran konten (personalisasi ER-3.1).
  final Set<Role> audience;
  final int minutes;
  final bool isReel;
}

/// Rujukan artikel edukasi (judul + tautan).
class ArticleSource {
  const ArticleSource(this.title, this.url);
  final String title;
  final String url;
}

class Message {
  const Message({required this.senderId, required this.text, required this.time, this.id = '', this.imagePath, this.deleted = false});
  final String id;

  /// Foto di bucket privat `chat-photos` (v0.9.3), jalur `<percakapan>/<pengirim>/...`.
  final String? imagePath;

  /// Dihapus pengirimnya; [text] berisi keterangan pengganti.
  final bool deleted;
  final String senderId;
  final String text;
  final DateTime time;
}

class ConsultThread {
  const ConsultThread({
    required this.id,
    required this.parentId,
    required this.doctorId,
    required this.messages,
    this.parentReadAt,
    this.doctorReadAt,
  });

  final String id;
  final String parentId;
  final String doctorId;
  final List<Message> messages;

  /// Terakhir kali percakapan dibuka orang tua / nakes (v0.9.3).
  final DateTime? parentReadAt;
  final DateTime? doctorReadAt;

  ConsultThread copyWith({List<Message>? messages, DateTime? parentReadAt, DateTime? doctorReadAt}) => ConsultThread(
        id: id,
        parentId: parentId,
        doctorId: doctorId,
        messages: messages ?? this.messages,
        parentReadAt: parentReadAt ?? this.parentReadAt,
        doctorReadAt: doctorReadAt ?? this.doctorReadAt,
      );

  ConsultThread withMessage(Message m) => copyWith(messages: [...messages, m]);

  /// Jumlah pesan lawan bicara yang belum dibaca [userId].
  int unreadFor(String userId) {
    final readAt = userId == parentId ? parentReadAt : doctorReadAt;
    return messages.where((m) => m.senderId != userId && !m.deleted && (readAt == null || m.time.isAfter(readAt))).length;
  }
}

/// Alasan melaporkan komentar Reels (v0.9.3); nama enum = nilai di database.
enum ReportReason { salah, kasar, spam, privasi }

extension ReportReasonLabel on ReportReason {
  String get label => switch (this) {
        ReportReason.salah => 'Informasi kesehatan yang keliru',
        ReportReason.kasar => 'Kasar atau menyinggung',
        ReportReason.spam => 'Iklan atau spam',
        ReportReason.privasi => 'Membuka data pribadi',
      };
}

/// Komentar yang dilaporkan pengguna, untuk ditinjau admin.
class ReportedComment {
  const ReportedComment({required this.comment, required this.reasons});
  final ReelComment comment;
  final List<ReportReason> reasons;
}

enum Difficulty { mudah, sedang, sulit }

/// Kategori soal/room kuis (ER-7.2). Tenaga kesehatan tidak bermain.
enum QuizCategory { umum, remaja, orangTua, campuran }

extension QuizCategoryLabel on QuizCategory {
  String get label => switch (this) {
        QuizCategory.umum => 'Umum',
        QuizCategory.remaja => 'Remaja',
        QuizCategory.orangTua => 'Orang tua',
        QuizCategory.campuran => 'Campuran',
      };
}

class Question {
  const Question({
    required this.id,
    required this.text,
    required this.options,
    required this.answer,
    required this.explanation,
    required this.difficulty,
    required this.category,
  });

  final String id;
  final String text;
  final List<String> options;
  final int answer;
  final String explanation;
  final Difficulty difficulty;
  final QuizCategory category;
}

/// Ringkasan hasil konsultasi yang ditulis tenaga kesehatan (layar "Detail Konsultasi").
class ConsultNote {
  const ConsultNote({
    required this.id,
    required this.threadId,
    required this.parentId,
    required this.doctorId,
    required this.childId,
    required this.title,
    required this.date,
    required this.keterangan,
    required this.diagnosis,
    required this.anjuran,
    required this.catatan,
  });

  final String id;
  final String threadId;
  final String parentId;
  final String doctorId;
  final String childId;
  final String title;
  final DateTime date;
  final String keterangan;
  final String diagnosis;
  final String anjuran;
  final String catatan;
}

/// Jadwal kontrol dari tenaga kesehatan; ditampilkan sebagai peringatan di Beranda (ER-1.4).
/// Jenis jadwal nakes (desain Tenakes): kontrol tatap muka, atau konsultasi video/telepon.
enum VisitKind { kontrol, video, telepon }

extension VisitKindLabel on VisitKind {
  String get label => switch (this) {
        VisitKind.kontrol => 'Kontrol',
        VisitKind.video => 'Video call',
        VisitKind.telepon => 'Telepon',
      };
  bool get isConsultation => this != VisitKind.kontrol;
}

enum VisitStatus { terjadwal, selesai, dibatalkan }

extension VisitStatusLabel on VisitStatus {
  String get label => switch (this) {
        VisitStatus.terjadwal => 'Terjadwal',
        VisitStatus.selesai => 'Selesai',
        VisitStatus.dibatalkan => 'Dibatalkan',
      };
}

class Appointment {
  const Appointment({
    required this.id,
    required this.childId,
    required this.doctorId,
    required this.date,
    this.kind = VisitKind.kontrol,
    this.location = '',
    this.note = '',
    this.status = VisitStatus.terjadwal,
  });
  final String id;
  final String childId;
  final String doctorId;
  final DateTime date;
  final VisitKind kind;
  final String location;
  final String note;
  final VisitStatus status;

  Appointment copyWith({DateTime? date, String? location, String? note, VisitStatus? status}) => Appointment(
        id: id,
        childId: childId,
        doctorId: doctorId,
        date: date ?? this.date,
        kind: kind,
        location: location ?? this.location,
        note: note ?? this.note,
        status: status ?? this.status,
      );
}

/// Rekomendasi gizi dari tenaga kesehatan untuk orang tua (riwayat; terbaru dipakai).
class Recommendation {
  const Recommendation({required this.id, required this.childId, required this.doctorId, required this.body, required this.date});
  final String id;
  final String childId;
  final String doctorId;
  final String body;
  final DateTime date;
}

/// Resep MPASI/makanan anak. Nilai gizi dihitung dari bahan per porsi
/// memakai tabel pangan, bukan diketik manual.
class Recipe {
  const Recipe({
    required this.id,
    required this.name,
    required this.description,
    required this.minutes,
    required this.servings,
    required this.difficulty,
    required this.minMonths,
    required this.maxMonths,
    required this.ingredients,
    required this.seasonings,
    required this.steps,
    required this.texture,
    required this.vitamins,
    this.image,
  });

  final String id;
  final String name;
  final String description;
  final int minutes;
  final int servings;
  final String difficulty;

  /// Rentang usia anak (bulan) yang sesuai tekstur resep.
  final int minMonths;
  final int maxMonths;

  /// Bahan utama per porsi: (id pangan, gram).
  final List<(String, double)> ingredients;

  /// Bumbu/bahan pelengkap yang kandungan gizinya diabaikan.
  final List<String> seasonings;
  final List<String> steps;
  final String texture;
  final String vitamins;
  final String? image;
}

/// Video pendek edukasi (Reels). Prototype belum memutar video sungguhan.
class Reel {
  const Reel({
    required this.id,
    required this.author,
    required this.title,
    required this.caption,
    required this.headline,
    required this.subline,
    required this.seconds,
    required this.likes,
    required this.comments,
    required this.audience,
    required this.colors,
    this.image,
    this.cover,
    this.videoAsset,
    this.articleId,
    this.videoUrl,
    this.authorId,
    this.storagePath,
    this.createdAt,
  });

  /// Video unggahan tenaga kesehatan (v0.4): diputar dari [videoUrl].
  factory Reel.video({
    required String id,
    required String author,
    required String authorId,
    required String title,
    required String caption,
    required Set<Role> audience,
    required int seconds,
    required String videoUrl,
    required DateTime createdAt,
    String? storagePath,
  }) =>
      Reel(
        id: id,
        author: author,
        title: title,
        caption: caption,
        headline: title,
        subline: '',
        seconds: seconds,
        likes: 0,
        comments: 0,
        audience: audience,
        colors: const [0xFF135F58, 0xFF1A7A72],
        videoUrl: videoUrl,
        authorId: authorId,
        storagePath: storagePath,
        createdAt: createdAt,
      );

  final String id;
  final String author;
  final String title;
  final String caption;
  final String headline;
  final String subline;
  final int seconds;
  final int likes;
  final int comments;
  final Set<Role> audience;
  final List<int> colors;
  /// Foto penuh layar (mis. `assets/reel_mpasi.jpg`).
  final String? image;

  /// Ilustrasi kartu edukasi di `assets/edu/` (ditaruh di tengah kartu).
  final String? cover;

  /// Video edukasi bawaan di `assets/reels/` (diputar tanpa internet).
  final String? videoAsset;

  /// Artikel lanjutan untuk tombol "Selengkapnya".
  final String? articleId;

  final String? videoUrl;
  final String? authorId;
  final String? storagePath;
  final DateTime? createdAt;

  /// Video unggahan nakes (dari Storage).
  bool get isVideo => videoUrl != null;

  /// Punya video yang bisa diputar: unggahan nakes atau video bawaan aplikasi.
  bool get hasVideo => videoUrl != null || videoAsset != null;
}

/// Komentar pada Reels (v0.9). Nama penulis disalin server saat menulis.
class ReelComment {
  const ReelComment({
    required this.id,
    required this.reelId,
    required this.userId,
    required this.authorName,
    required this.body,
    required this.createdAt,
    this.authorRole,
  });
  final String id;
  final String reelId;
  final String userId;
  final String authorName;
  final Role? authorRole;
  final String body;
  final DateTime createdAt;
}
