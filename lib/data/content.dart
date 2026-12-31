import '../models.dart';

/// Konten edukasi bawaan Growell (artikel + Reels).
///
/// Disusun tim Growell dari rujukan resmi yang dicantumkan di tiap artikel
/// (Kemenkes RI, WHO). WAJIB ditinjau tenaga kesehatan mitra sebelum
/// dipublikasikan luas (ER-3.1). Format isi artikel: paragraf dipisah baris
/// kosong, `## Subjudul`, baris `• poin`, dan `> sorotan`.

const _ssgi2024 = ArticleSource(
  'Kemenkes RI — SSGI 2024: Prevalensi stunting nasional turun menjadi 19,8%',
  'https://www.badankebijakan.kemkes.go.id/ssgi-2024-prevalensi-stunting-nasional-turun-menjadi-198/',
);
const _whoMalnutrition = ArticleSource(
  'WHO — Malnutrition in children (definisi stunting, wasting, overweight)',
  'https://www.who.int/data/nutrition/nlis/info/malnutrition-in-children',
);
const _whoIycf = ArticleSource(
  'WHO — Infant and young child feeding (fakta kunci)',
  'https://www.who.int/news-room/fact-sheets/detail/infant-and-young-child-feeding',
);
const _whoMpasi = ArticleSource(
  'WHO — Guideline for complementary feeding of infants and young children 6–23 months (2023)',
  'https://www.who.int/publications/i/item/9789240081864',
);
const _whoMealFreq = ArticleSource(
  'WHO — Minimum meal frequency 6–23 months',
  'https://www.who.int/data/gho/data/indicators/indicator-details/GHO/minimum-meal-frequency-6-23-months',
);
const _bumilSehat = ArticleSource(
  'Kemenkes RI — Gerakan Ibu Hamil Sehat untuk turunkan stunting dan AKI',
  'https://www.kemkes.go.id/id/gerakan-ibu-hamil-sehat-untuk-turunkan-stunting-dan-angka-kematian-ibu',
);
const _aksiBergizi = ArticleSource(
  'Kemenkes RI — Aksi Bergizi, gerakan sehat untuk remaja masa kini',
  'https://kemkes.go.id/id/aksi-bergizi--gerakan-sehat-untuk-remaja-masa-kini',
);
const _anemiaRemaja = ArticleSource(
  'Kemenkes RI — Saat remaja menderita anemia, ibu hamil berisiko lahirkan anak stunting',
  'https://kemkes.go.id/id/saat-remaja-menderita-anemia-ibu-hamil-berisiko-lahirkan-anak-stunting',
);
const _imunisasi = ArticleSource(
  'Keputusan Menteri Kesehatan No. HK.01.07/MENKES/1098/2024 tentang Jenis dan Jadwal Imunisasi Program',
  'https://jdih.kemkes.go.id/storage/documents/pdfs/2024kepmenkes1098.pdf',
);
const _ctps = ArticleSource(
  'Kemenkes RI — Biasakan cuci tangan pakai sabun pada 5 waktu kritis',
  'https://www.kemkes.go.id/id/biasakan-cuci-tangan-pakai-sabun-pada-5-waktu-kritis',
);
const _ctpsInfeksi = ArticleSource(
  'Kemenkes RI — Cuci tangan pakai sabun cegah kematian anak akibat infeksi',
  'https://www.kemkes.go.id/id/cuci-tangan-pakai-sabun-cegah-kematian-anak-akibat-infeksi',
);
const _whoGrowth = ArticleSource(
  'WHO — Child growth standards (0–5 tahun)',
  'https://www.who.int/news-room/q-a-detail/child-growth-standards',
);

const articles = <Article>[
  Article(
    id: 'a1',
    title: 'Apa itu stunting? Bukan sekadar pendek',
    summary: 'Stunting adalah gagal tumbuh akibat kurang gizi kronis dan infeksi berulang, terutama di 1.000 hari pertama kehidupan.',
    minutes: 4,
    category: 'Stunting',
    cover: 'assets/edu/a1.png',
    audience: {Role.parent, Role.teen},
    sources: [_ssgi2024, _whoMalnutrition],
    body: 'Stunting adalah kondisi gagal tumbuh pada anak akibat kekurangan gizi dalam waktu lama dan infeksi yang '
        'berulang, terutama pada 1.000 hari pertama kehidupan (HPK). Anak disebut stunting bila panjang atau tinggi '
        'badannya menurut umur berada di bawah −2 standar deviasi (SD) standar pertumbuhan WHO.\n\n'
        '## Bukan cuma soal tinggi badan\n\n'
        'Stunting dapat memengaruhi perkembangan otak, kemampuan belajar, dan produktivitas anak di masa depan. '
        'Karena prosesnya lambat, stunting sering tidak disadari sampai anak terlihat jauh lebih pendek dari '
        'teman sebayanya.\n\n'
        '## Seberapa banyak di Indonesia?\n\n'
        'Menurut Survei Status Gizi Indonesia (SSGI) 2024, prevalensi stunting nasional turun dari 21,5% (2023) '
        'menjadi 19,8%. Artinya, kira-kira 1 dari 5 balita masih mengalami stunting. Pemerintah menargetkan angka '
        'ini turun menjadi 14,2% pada 2029.\n\n'
        '## Cara mencegahnya\n\n'
        '• Gizi cukup dan pemeriksaan rutin sejak masa kehamilan.\n'
        '• ASI eksklusif sampai bayi berusia 6 bulan.\n'
        '• MPASI bergizi dengan protein hewani setiap hari mulai usia 6 bulan.\n'
        '• Imunisasi rutin lengkap sesuai jadwal.\n'
        '• Air bersih, jamban sehat, dan cuci tangan pakai sabun.\n'
        '• Penimbangan dan pengukuran rutin setiap bulan di posyandu.\n\n'
        '> Catat hasil pengukuran anak di Growell. Aplikasi akan menandai bila pertumbuhannya mulai menjauh dari '
        'standar WHO, sehingga Anda bisa segera berkonsultasi dengan tenaga kesehatan.',
  ),
  Article(
    id: 'a2',
    title: 'Mengenal 1.000 Hari Pertama Kehidupan',
    summary: 'Periode emas sejak awal kehamilan hingga anak berusia 2 tahun yang sangat menentukan tumbuh kembangnya.',
    minutes: 3,
    category: 'Stunting',
    cover: 'assets/edu/a2.png',
    audience: {Role.parent, Role.teen},
    sources: [_bumilSehat, _whoIycf],
    body: '1.000 Hari Pertama Kehidupan (HPK) dihitung sejak awal kehamilan (sekitar 270 hari) hingga anak '
        'berusia 2 tahun (730 hari). Pada periode ini otak dan tubuh tumbuh sangat cepat, sehingga kekurangan '
        'gizi pada masa ini dampaknya paling besar dan paling sulit dipulihkan.\n\n'
        '## Saat hamil (±270 hari)\n\n'
        '• Periksa kehamilan minimal 6 kali, 2 di antaranya dengan dokter termasuk USG.\n'
        '• Minum tablet tambah darah atau suplemen yang diberikan tenaga kesehatan setiap hari.\n'
        '• Makan sesuai anjuran gizi seimbang dan pantau kenaikan berat badan.\n'
        '• Ikuti kelas ibu hamil.\n\n'
        '## Usia 0–6 bulan\n\n'
        '• Inisiasi Menyusu Dini dalam 1 jam pertama setelah lahir.\n'
        '• ASI eksklusif: hanya ASI, tanpa makanan atau minuman lain.\n\n'
        '## Usia 6–24 bulan\n\n'
        '• Mulai MPASI bergizi dan aman tepat di usia 6 bulan.\n'
        '• Tetap menyusui hingga 2 tahun atau lebih.\n'
        '• Imunisasi lengkap dan pengukuran rutin di posyandu.\n\n'
        '> Untuk remaja: kondisi gizi calon ibu sebelum hamil ikut menentukan kesehatan bayi kelak. '
        'Menjaga gizi sejak sekarang adalah investasi untuk generasi berikutnya.',
  ),
  Article(
    id: 'a3',
    title: 'ASI eksklusif 6 bulan: kenapa penting?',
    summary: 'Hanya ASI sejak lahir sampai 6 bulan, lalu lanjut menyusui hingga 2 tahun atau lebih bersama MPASI.',
    minutes: 3,
    category: 'ASI & MPASI',
    cover: 'assets/edu/a3.png',
    audience: {Role.parent},
    sources: [_whoIycf],
    body: 'ASI eksklusif berarti bayi hanya diberi ASI sejak lahir hingga usia 6 bulan, tanpa tambahan makanan '
        'atau minuman lain, termasuk air putih, kecuali obat atau vitamin sesuai anjuran tenaga kesehatan.\n\n'
        '## Kenapa ASI?\n\n'
        'ASI mengandung zat gizi dan zat kekebalan yang paling sesuai untuk bayi, serta melindungi dari diare '
        'dan infeksi saluran napas. Infeksi berulang adalah salah satu penyebab stunting, jadi ASI ikut '
        'melindungi pertumbuhan anak.\n\n'
        '## Tips agar lancar menyusui\n\n'
        '• Lakukan Inisiasi Menyusu Dini dalam 1 jam pertama setelah lahir.\n'
        '• Susui sesering bayi mau, siang dan malam.\n'
        '• Perhatikan pelekatan: mulut bayi terbuka lebar dan mencakup sebagian besar area gelap di sekitar puting.\n'
        '• Ibu menyusui tetap makan bergizi dan cukup minum.\n'
        '• Minta dukungan keluarga untuk pekerjaan rumah agar ibu cukup istirahat.\n\n'
        '## Setelah 6 bulan\n\n'
        'ASI tetap dilanjutkan hingga anak berusia 2 tahun atau lebih, bersama MPASI yang bergizi.\n\n'
        '> Puting lecet, ASI terasa sedikit, atau berat badan bayi tidak naik? Jangan berhenti menyusui sendiri. '
        'Konsultasikan ke bidan, dokter, atau konselor laktasi.',
  ),
  Article(
    id: 'a4',
    title: 'MPASI kaya protein hewani',
    summary: 'Mulai usia 6 bulan, sertakan sumber protein hewani setiap hari dan sesuaikan tekstur serta frekuensi dengan usia.',
    minutes: 4,
    category: 'ASI & MPASI',
    cover: 'assets/edu/a4.png',
    audience: {Role.parent},
    sources: [_whoMpasi, _whoMealFreq],
    body: 'MPASI (makanan pendamping ASI) dimulai saat bayi berusia 6 bulan, karena pada usia ini ASI saja tidak '
        'lagi cukup memenuhi kebutuhan gizinya. ASI tetap dilanjutkan.\n\n'
        '## Protein hewani setiap hari\n\n'
        'Telur, ikan, hati ayam, daging ayam, dan daging sapi mengandung protein berkualitas, zat besi, dan '
        'seng yang penting untuk pertumbuhan. WHO menganjurkan makanan sumber hewani diberikan setiap hari.\n\n'
        '## Berapa kali makan sehari?\n\n'
        '• 6–8 bulan: 2–3 kali makan utama, ditambah 1–2 kali selingan bila anak masih lapar.\n'
        '• 9–23 bulan: 3–4 kali makan utama, ditambah 1–2 kali selingan.\n\n'
        '## Tekstur naik bertahap\n\n'
        '• Mulai dari bubur kental atau lumat.\n'
        '• Lanjut ke makanan cincang halus dan yang bisa dipegang anak.\n'
        '• Sekitar usia 1 tahun, anak bisa makan makanan keluarga dengan bumbu ringan.\n\n'
        '## Yang perlu dihindari\n\n'
        '• Minuman manis dan makanan tinggi gula, garam, atau lemak trans.\n'
        '• Madu sebelum anak berusia 1 tahun.\n\n'
        '> Cuci tangan pakai sabun sebelum menyiapkan makanan dan sebelum menyuapi anak. Makanan yang bergizi '
        'juga harus bersih dan aman.',
  ),
  Article(
    id: 'a5',
    title: 'Anemia pada remaja putri dan tablet tambah darah',
    summary: 'Remaja putri dianjurkan minum 1 tablet tambah darah setiap minggu untuk mencegah anemia.',
    minutes: 3,
    category: 'Remaja',
    cover: 'assets/edu/a5.png',
    audience: {Role.teen},
    sources: [_aksiBergizi, _anemiaRemaja],
    body: 'Anemia adalah kondisi kadar hemoglobin (Hb) dalam darah lebih rendah dari normal, sehingga darah '
        'kurang mampu membawa oksigen ke seluruh tubuh. Menurut Kemenkes, sekitar 3 dari 10 remaja di Indonesia '
        'mengalami anemia.\n\n'
        '## Tanda-tandanya\n\n'
        '• Mudah lelah, lesu, dan lemah.\n'
        '• Pusing atau berkunang-kunang.\n'
        '• Sulit berkonsentrasi saat belajar.\n'
        '• Wajah, kelopak mata, atau telapak tangan tampak pucat.\n\n'
        '## Kenapa remaja putri berisiko?\n\n'
        'Remaja putri kehilangan darah setiap bulan saat menstruasi. Pola makan yang sering melewatkan sarapan, '
        'diet ketat, atau kurang makanan sumber zat besi membuat risikonya makin besar.\n\n'
        '## Tablet tambah darah (TTD)\n\n'
        '• Program pemerintah: 1 tablet setiap minggu, sepanjang tahun, untuk remaja putri usia 12–18 tahun.\n'
        '• Minum dengan air putih, bukan dengan teh atau kopi.\n'
        '• Mual ringan atau tinja berwarna hitam itu wajar. Minum setelah makan atau sebelum tidur bisa membantu.\n'
        '• Tetap makan sumber zat besi seperti hati, daging merah, ikan, dan sayuran hijau.\n\n'
        '> Mencegah anemia sejak remaja membantu menyiapkan kehamilan yang sehat kelak dan menurunkan risiko '
        'bayi lahir stunting.',
  ),
  Article(
    id: 'a6',
    title: 'Isi Piringku: gizi seimbang untuk remaja',
    summary: 'Panduan praktis membagi piring makan dan kebiasaan sehat di sela jadwal yang padat.',
    minutes: 3,
    category: 'Remaja',
    audience: {Role.teen, Role.parent},
    sources: [_aksiBergizi],
    body: 'Jadwal padat sering membuat kita melewatkan makan atau memilih makanan instan. Panduan "Isi Piringku" '
        'dari Kemenkes membantu mengatur porsi dalam sekali makan.\n\n'
        '## Bagi piringmu\n\n'
        '• Setengah piring: sayur dan buah, dengan porsi sayur lebih banyak dari buah.\n'
        '• Setengah piring lagi: makanan pokok dan lauk pauk, dengan porsi makanan pokok lebih banyak dari lauk.\n'
        '• Lauk pauk bisa hewani (telur, ikan, ayam) atau nabati (tempe, tahu, kacang-kacangan).\n\n'
        '## Kebiasaan pendukung\n\n'
        '• Jangan lewatkan sarapan; pilih yang mengandung protein.\n'
        '• Bawa bekal atau camilan sehat seperti buah dan kacang.\n'
        '• Cukupi minum air putih dan batasi minuman manis.\n'
        '• Aktif bergerak: WHO menganjurkan rata-rata 60 menit aktivitas fisik sedang hingga berat setiap hari '
        'untuk usia 5–17 tahun.\n'
        '• Cuci tangan pakai sabun sebelum makan.\n\n'
        '> Coba catat menu makanmu selama seminggu, lalu lihat: sudahkah setengah piringmu berisi sayur dan buah?',
  ),
  Article(
    id: 'a7',
    title: 'Kenapa harus rutin ke posyandu tiap bulan?',
    summary: 'Penimbangan dan pengukuran rutin membantu mendeteksi gangguan pertumbuhan sejak dini.',
    minutes: 3,
    category: 'Pemantauan',
    audience: {Role.parent},
    sources: [_whoGrowth, _imunisasi],
    body: 'Di posyandu, berat badan dan panjang atau tinggi badan anak diukur setiap bulan lalu dibandingkan dengan '
        'standar pertumbuhan. Dari pengukuran rutin, gangguan pertumbuhan dapat terlihat sebelum terlambat.\n\n'
        '## Yang didapat di posyandu\n\n'
        '• Penimbangan berat badan dan pengukuran panjang atau tinggi badan.\n'
        '• Pencatatan di Buku KIA (Kesehatan Ibu dan Anak).\n'
        '• Imunisasi sesuai jadwal.\n'
        '• Penyuluhan gizi dan konseling menyusui atau MPASI.\n\n'
        '## Cara ukur yang benar\n\n'
        '• Anak di bawah 2 tahun diukur panjang badannya dalam posisi berbaring.\n'
        '• Anak 2 tahun ke atas diukur tinggi badannya dalam posisi berdiri.\n'
        '• Lepas topi, ikat rambut, sepatu, dan pakaian tebal agar hasilnya tepat.\n\n'
        '## Lalu apa?\n\n'
        'Masukkan hasil pengukuran ke Growell agar grafik pertumbuhan anak terlihat dari waktu ke waktu. Bila '
        'berat badan tidak naik atau muncul peringatan risiko, segera konsultasikan dengan tenaga kesehatan.\n\n'
        '> Satu kali pengukuran belum cukup. Yang paling penting adalah arah garis pertumbuhan dari bulan ke bulan.',
  ),
  Article(
    id: 'a8',
    title: 'Stunting, gizi kurang, dan gizi buruk itu berbeda',
    summary: 'Banyak yang menyamakan ketiganya, padahal indikator dan artinya berbeda.',
    minutes: 3,
    category: 'Pemantauan',
    audience: {Role.parent, Role.teen},
    sources: [_whoMalnutrition],
    body: 'Status gizi anak dinilai dengan membandingkan ukuran tubuhnya dengan standar pertumbuhan WHO. '
        'Hasilnya dinyatakan dalam z-score atau standar deviasi (SD).\n\n'
        '## Stunting (pendek)\n\n'
        'Dilihat dari panjang atau tinggi badan menurut umur (PB/U atau TB/U) di bawah −2 SD. Stunting '
        'menggambarkan kekurangan gizi jangka panjang.\n\n'
        '## Gizi kurang dan gizi buruk (wasting)\n\n'
        'Dilihat dari berat badan menurut panjang atau tinggi badan (BB/PB atau BB/TB).\n\n'
        '• Gizi kurang: −3 SD sampai di bawah −2 SD.\n'
        '• Gizi buruk: di bawah −3 SD.\n\n'
        'Kondisi ini menggambarkan kekurangan gizi akut, misalnya setelah sakit, dan perlu segera ditangani.\n\n'
        '## Gizi lebih dan obesitas\n\n'
        'Juga dari BB/PB atau BB/TB: di atas +2 SD disebut gizi lebih, dan di atas +3 SD disebut obesitas.\n\n'
        '> Anak yang terlihat tidak kurus pun bisa stunting. Karena itu panjang atau tinggi badan perlu diukur, '
        'bukan hanya berat badan.',
  ),
  Article(
    id: 'a9',
    title: 'Imunisasi rutin lengkap: jadwal 0–18 bulan',
    summary: 'Imunisasi gratis di posyandu dan puskesmas melindungi anak dari penyakit yang bisa mengganggu pertumbuhan.',
    minutes: 4,
    category: 'Imunisasi',
    audience: {Role.parent},
    sources: [_imunisasi],
    body: 'Imunisasi melindungi anak dari penyakit berbahaya seperti campak, difteri, pneumonia, dan diare berat. '
        'Anak yang sering sakit lebih berisiko mengalami gangguan pertumbuhan, jadi imunisasi ikut mencegah '
        'stunting.\n\n'
        '## Jadwal imunisasi program (Kemenkes 2024)\n\n'
        '• Kurang dari 24 jam: Hepatitis B (HB-0).\n'
        '• 1 bulan: BCG dan polio tetes (bOPV) 1.\n'
        '• 2 bulan: DPT-HB-Hib 1, polio tetes 2, PCV 1, rotavirus 1.\n'
        '• 3 bulan: DPT-HB-Hib 2, polio tetes 3, PCV 2, rotavirus 2.\n'
        '• 4 bulan: DPT-HB-Hib 3, polio tetes 4, polio suntik (IPV) 1, rotavirus 3.\n'
        '• 9 bulan: Campak-Rubela (MR) dan polio suntik (IPV) 2.\n'
        '• 10 bulan: Japanese Encephalitis (JE), khusus daerah tertentu.\n'
        '• 12 bulan: PCV lanjutan.\n'
        '• 18 bulan: DPT-HB-Hib lanjutan dan Campak-Rubela lanjutan.\n\n'
        '## Setelah imunisasi\n\n'
        'Demam ringan, rewel, atau bengkak kemerahan di bekas suntikan adalah reaksi yang wajar dan biasanya '
        'hilang dalam 1–2 hari. Segera ke fasilitas kesehatan bila anak demam tinggi, kejang, atau tampak lemas.\n\n'
        '> Terlewat jadwal? Tidak perlu mengulang dari awal. Datang ke posyandu atau puskesmas untuk imunisasi '
        'kejar. Ikuti selalu jadwal di Buku KIA anak Anda.',
  ),
  Article(
    id: 'a10',
    title: 'Cuci tangan pakai sabun: 5 waktu penting',
    summary: 'Kebiasaan sederhana yang mencegah diare dan infeksi, salah satu penyebab stunting.',
    minutes: 3,
    category: 'Kebersihan',
    audience: {Role.parent, Role.teen},
    sources: [_ctps, _ctpsInfeksi],
    body: 'Tangan adalah jalan masuk utama kuman ke mulut. Diare dan infeksi yang berulang membuat zat gizi tidak '
        'terserap dengan baik, sehingga anak berisiko gagal tumbuh. Cuci tangan pakai sabun (CTPS) dengan air '
        'mengalir adalah cara paling murah untuk mencegahnya.\n\n'
        '## 5 waktu penting\n\n'
        '• Sebelum makan.\n'
        '• Sesudah buang air besar.\n'
        '• Sebelum menyusui atau memegang bayi.\n'
        '• Sebelum menyiapkan makanan.\n'
        '• Sesudah menceboki anak.\n\n'
        'Juga setelah memegang hewan, membuang sampah, atau batuk dan bersin.\n\n'
        '## 6 langkah cuci tangan\n\n'
        '• Basahi tangan dengan air mengalir, gosokkan sabun ke telapak tangan.\n'
        '• Gosok punggung tangan bergantian.\n'
        '• Gosok sela-sela jari.\n'
        '• Gosok punggung jari dengan posisi jari saling mengunci.\n'
        '• Gosok ibu jari secara berputar, bergantian.\n'
        '• Gosok ujung jari ke telapak tangan secara berputar, lalu bilas dan keringkan.\n\n'
        '## Lingkungan juga penting\n\n'
        'Gunakan jamban sehat, minum air yang sudah dimasak, dan buang sampah pada tempatnya. Ini termasuk '
        'dalam 5 pilar Sanitasi Total Berbasis Masyarakat (STBM).\n\n'
        '> Proses menggosok tangan cukup 40–60 detik, kira-kira selama menyanyikan lagu "Selamat Ulang Tahun" dua kali.',
  ),
  Article(
    id: 'a11',
    title: 'Membaca grafik pertumbuhan anak di Growell',
    summary: 'Arti garis, warna, dan z-score pada grafik, serta kapan perlu berkonsultasi.',
    minutes: 4,
    category: 'Pemantauan',
    audience: {Role.parent},
    sources: [_whoGrowth, _whoMalnutrition],
    body: 'Growell memakai standar pertumbuhan anak WHO (0–5 tahun), yaitu acuan bagaimana anak tumbuh optimal '
        'bila kebutuhannya terpenuhi. Setiap kali Anda memasukkan hasil ukur, posisinya dibandingkan dengan anak '
        'seusia dan sejenis kelamin.\n\n'
        '## Apa itu z-score?\n\n'
        'Z-score menunjukkan seberapa jauh ukuran anak dari nilai tengah (median) standar WHO. Angka 0 berarti '
        'tepat di tengah. Angka negatif berarti di bawah, positif berarti di atas.\n\n'
        '## Tiga grafik yang dipantau\n\n'
        '• Panjang/tinggi badan menurut umur: untuk melihat risiko stunting (di bawah −2 SD).\n'
        '• Berat badan menurut umur: gambaran umum, berguna untuk pemantauan bulanan.\n'
        '• Berat badan menurut panjang/tinggi badan: untuk melihat gizi kurang, gizi buruk, atau gizi lebih.\n\n'
        '## Membaca warna\n\n'
        '• Hijau: dalam rentang normal.\n'
        '• Kuning: perlu perhatian, mendekati batas.\n'
        '• Merah: di luar batas normal, segera konsultasikan.\n\n'
        '## Lihat arah garisnya\n\n'
        'Garis pertumbuhan yang sehat naik sejajar dengan kurva standar. Waspadai bila garis anak mendatar '
        'atau menurun menjauhi kurva selama beberapa bulan, meskipun masih di zona hijau.\n\n'
        '> Hasil di aplikasi bergantung pada ketepatan pengukuran. Ukur anak di posyandu atau fasilitas kesehatan '
        'agar hasilnya akurat.',
  ),
  Article(
    id: 'a12',
    title: 'Gizi dan pemeriksaan selama kehamilan',
    summary: 'Pencegahan stunting dimulai sejak janin: periksa rutin, cegah anemia, dan makan bergizi seimbang.',
    minutes: 4,
    category: 'Kesehatan Ibu',
    audience: {Role.parent, Role.teen},
    sources: [_bumilSehat],
    body: 'Sepertiga awal dari 1.000 HPK terjadi di dalam kandungan. Ibu yang kurang gizi atau anemia saat hamil '
        'lebih berisiko melahirkan bayi dengan berat lahir rendah, yang kemudian berisiko stunting.\n\n'
        '## Periksa kehamilan minimal 6 kali\n\n'
        '• Termasuk 2 kali dengan dokter dan pemeriksaan USG.\n'
        '• Ikuti kelas ibu hamil minimal 4 kali.\n'
        '• Bawa dan isi Buku KIA setiap kunjungan.\n\n'
        '## Cegah anemia\n\n'
        '• Minum tablet tambah darah atau suplemen gizi yang diberikan tenaga kesehatan setiap hari selama kehamilan.\n'
        '• Makan sumber zat besi: hati, daging merah, ikan, telur, dan sayuran hijau.\n\n'
        '## Makan bergizi seimbang\n\n'
        '• Ikuti panduan Isi Piringku dengan lauk hewani setiap kali makan.\n'
        '• Pantau kenaikan berat badan bersama bidan atau dokter.\n'
        '• Ibu hamil dengan kekurangan gizi bisa mendapat makanan tambahan dari puskesmas.\n\n'
        '## Tanda bahaya: segera ke fasilitas kesehatan\n\n'
        '• Perdarahan dari jalan lahir.\n'
        '• Bengkak di kaki, tangan, atau wajah disertai sakit kepala atau pandangan kabur.\n'
        '• Demam tinggi.\n'
        '• Gerakan janin berkurang atau tidak terasa.\n'
        '• Air ketuban keluar sebelum waktunya.\n\n'
        '> Dukungan suami dan keluarga, seperti mengingatkan minum tablet tambah darah dan menemani periksa, '
        'membantu ibu hamil tetap sehat.',
  ),
];

/// Reels bawaan: video edukasi singkat (diputar dari aset aplikasi, tanpa internet)
/// dan kartu bergambar. Angka suka/komentar dihitung dari database (reelStatsProvider).
const reels = <Reel>[
  Reel(
    id: 'r_mitos',
    author: 'dr. Sarah Wijaya, Sp.A',
    title: 'Mitos vs fakta stunting',
    caption: 'Pendek karena keturunan? Tidak kurus berarti aman? Simak 3 mitos stunting yang paling sering terdengar di posyandu.',
    headline: 'MITOS vs FAKTA',
    subline: 'Seputar stunting',
    seconds: 26,
    likes: 0,
    comments: 0,
    audience: {Role.parent, Role.teen},
    colors: [0xFF1A7A72, 0xFF135F58],
    videoAsset: 'assets/reels/reel_mitos.mp4',
    articleId: 'a1',
  ),
  Reel(
    id: 'r_ctps',
    author: 'Bd. Dewi Lestari, A.Md.Keb',
    title: '6 langkah cuci tangan pakai sabun',
    caption: 'Cara paling murah mencegah diare dan infeksi berulang pada anak. Praktikkan di 5 waktu penting setiap hari.',
    headline: 'CUCI TANGAN PAKAI SABUN',
    subline: '6 langkah, 40–60 detik',
    seconds: 32,
    likes: 0,
    comments: 0,
    audience: {Role.parent, Role.teen},
    colors: [0xFF1A7A72, 0xFF135F58],
    videoAsset: 'assets/reels/reel_ctps.mp4',
    articleId: 'a10',
  ),
  Reel(
    id: 'r_piring',
    author: 'Rina Kartika, S.Gz.',
    title: 'Isi Piringku dalam 30 detik',
    caption: 'Setengah piring sayur dan buah, setengahnya lagi makanan pokok dan lauk. Gizi remaja hari ini, generasi sehat nanti.',
    headline: 'ISI PIRINGKU',
    subline: 'Gizi seimbang tiap makan',
    seconds: 20,
    likes: 0,
    comments: 0,
    audience: {Role.teen, Role.parent},
    colors: [0xFF1A7A72, 0xFF135F58],
    videoAsset: 'assets/reels/reel_piring.mp4',
    articleId: 'a6',
  ),
  Reel(
    id: 'r_mpasi',
    author: 'Dr. Irfan Nufis M, Sp.A',
    title: 'MPASI 6 bulan bergizi',
    caption: 'Mulai dari tekstur lumat, selalu ada protein hewani, dan tanpa gula/garam tambahan. ASI tetap dilanjutkan.',
    headline: 'MPASI PERTAMA',
    subline: 'Protein hewani tiap hari',
    seconds: 60,
    likes: 0,
    comments: 0,
    audience: {Role.parent},
    colors: [0xFFF5C6A5, 0xFFE8A27C],
    image: 'assets/reel_mpasi.jpg',
    articleId: 'a4',
  ),
  Reel(
    id: 'r_asi',
    author: 'Bd. Dewi Lestari, A.Md.Keb',
    title: 'ASI eksklusif 6 bulan',
    caption: 'Hanya ASI tanpa air putih atau makanan lain sampai 6 bulan. Kesulitan menyusui? Konsultasikan, jangan berhenti sendiri.',
    headline: 'ASI EKSKLUSIF',
    subline: 'Hanya ASI sampai 6 bulan',
    seconds: 30,
    likes: 0,
    comments: 0,
    audience: {Role.parent},
    colors: [0xFFD5EBE6, 0xFF1A7A72],
    cover: 'assets/edu/a3.png',
    articleId: 'a3',
  ),
  Reel(
    id: 'r_ukur',
    author: 'dr. Sarah Wijaya, Sp.A',
    title: 'Cara mengukur panjang badan bayi',
    caption: 'Anak di bawah 2 tahun diukur berbaring (panjang badan), bukan berdiri. Minta bantuan kader posyandu agar hasilnya tepat.',
    headline: 'UKUR PANJANG BAYI',
    subline: 'Di bawah 2 tahun: berbaring',
    seconds: 45,
    likes: 0,
    comments: 0,
    audience: {Role.parent},
    colors: [0xFFEEF1EC, 0xFF1A7A72],
    articleId: 'a7',
  ),
  Reel(
    id: 'r_1000hpk',
    author: 'Rina Kartika, S.Gz.',
    title: '1.000 hari pertama kehidupan',
    caption: 'Sejak awal kehamilan sampai anak berusia 2 tahun: periode emas yang paling menentukan, termasuk bagi kalian calon orang tua.',
    headline: '1.000 HARI PERTAMA',
    subline: 'Periode emas tumbuh kembang',
    seconds: 35,
    likes: 0,
    comments: 0,
    audience: {Role.parent, Role.teen},
    colors: [0xFFFEF3C7, 0xFF135F58],
    cover: 'assets/edu/a2.png',
    articleId: 'a2',
  ),
  Reel(
    id: 'r_ttd',
    author: 'dr. Sarah Wijaya, Sp.A',
    title: 'Tablet tambah darah untuk remaja putri',
    caption: 'Remaja putri dianjurkan minum 1 tablet tambah darah setiap minggu untuk mencegah anemia. Minum dengan air putih, bukan teh.',
    headline: 'TABLET TAMBAH DARAH',
    subline: '1 tablet tiap minggu',
    seconds: 35,
    likes: 0,
    comments: 0,
    audience: {Role.teen},
    colors: [0xFFFEE2E2, 0xFFB91C1C],
    cover: 'assets/edu/a5.png',
    articleId: 'a5',
  ),
];
