import 'package:flutter/material.dart';

// Data model untuk setiap label
class LabelInfo {
  final String name;
  final String description;
  final String ciri;      // ciri-ciri visual
  final String tindakan;  // tindakan yang disarankan
  final Color color;
  final IconData icon;

  const LabelInfo({
    required this.name,
    required this.description,
    required this.ciri,
    required this.tindakan,
    required this.color,
    required this.icon,
  });
}

// Daftar 6 label beserta penjelasannya
// Urutan warna harus sama dengan _colorForClass() di detection_page.dart
const List<LabelInfo> allLabels = [
  LabelInfo(
    name: "Janjang Kosong",
    description:
        "Tandan buah yang sudah dipanen buahnya dan hanya menyisakan janjang (tangkai) kosong tanpa brondolan.",
    ciri:
        "Tangkai berwarna coklat kehitaman, tidak ada buah yang menempel, permukaan berlubang-lubang bekas brondolan.",
    tindakan:
        "Tidak perlu dipanen. Dapat dijadikan kompos atau dikembalikan ke lahan sebagai pupuk organik.",
    color: Color(0xff43e97b),
    icon: Icons.remove_circle_outline_rounded,
  ),
  LabelInfo(
    name: "Kurang Masak",
    description:
        "Tandan buah yang hampir matang namun belum mencapai tingkat kematangan optimal untuk dipanen.",
    ciri:
        "Warna buah oranye muda hingga oranye, sedikit brondolan yang jatuh, tekstur buah masih agak keras.",
    tindakan:
        "Tunda panen 2–4 hari. Pantau perkembangan dan periksa kembali sebelum memutuskan untuk dipanen.",
    color: Color(0xffff6b6b),
    icon: Icons.hourglass_bottom_rounded,
  ),
  LabelInfo(
    name: "TBS Abnormal",
    description:
        "Tandan Buah Segar yang mengalami kelainan bentuk atau pertumbuhan tidak normal akibat faktor genetik, penyakit, atau gangguan lingkungan.",
    ciri:
        "Bentuk tandan tidak simetris, ukuran tidak proporsional, warna tidak merata, atau terdapat tanda-tanda infeksi.",
    tindakan:
        "Pisahkan dari TBS normal. Lakukan pemeriksaan lebih lanjut dan konsultasikan dengan agronomis untuk penanganan tepat.",
    color: Color(0xff4facfe),
    icon: Icons.warning_amber_rounded,
  ),
  LabelInfo(
    name: "TBS Masak",
    description:
        "Tandan Buah Segar yang telah mencapai tingkat kematangan optimal dan siap untuk dipanen.",
    ciri:
        "Warna buah oranye kemerahan, terdapat 5–10 brondolan yang jatuh di sekitar pangkal tandan, tekstur buah kenyal.",
    tindakan:
        "Segera panen dalam waktu 24–48 jam untuk mendapatkan kandungan minyak tertinggi dan kualitas terbaik.",
    color: Color(0xffffd700),
    icon: Icons.check_circle_rounded,
  ),
  LabelInfo(
    name: "TBS Mentah",
    description:
        "Tandan Buah Segar yang masih dalam tahap awal perkembangan dan belum matang sama sekali.",
    ciri:
        "Warna buah hijau hingga hitam keunguan, tidak ada brondolan yang jatuh, buah sangat keras saat ditekan.",
    tindakan:
        "Jangan dipanen. Biarkan hingga mencapai kematangan optimal. Estimasi waktu panen sekitar 1–2 minggu lagi.",
    color: Color(0xffff9f43),
    icon: Icons.eco_rounded,
  ),
  LabelInfo(
    name: "Terlalu Masak",
    description:
        "Tandan Buah Segar yang melewati masa panen optimal sehingga kualitas minyak sudah menurun.",
    ciri:
        "Warna buah merah gelap hingga kehitaman, banyak brondolan jatuh (lebih dari 10), bau fermentasi mulai tercium.",
    tindakan:
        "Panen segera meskipun kualitas menurun. Pisahkan dari TBS masak normal. Kadar ALB (Asam Lemak Bebas) kemungkinan tinggi.",
    color: Color(0xffcd84f1),
    icon: Icons.do_not_disturb_on_rounded,
  ),
];

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  // Controller untuk mengambil teks dari TextField
  final TextEditingController _searchController = TextEditingController();

  // Daftar label yang ditampilkan (berubah saat user mengetik)
  List<LabelInfo> _filteredLabels = allLabels;

  // Label yang sedang dipilih untuk ditampilkan detailnya
  LabelInfo? _selectedLabel;

  @override
  void initState() {
    super.initState();
    // Listener: setiap teks berubah, filter ulang daftar label
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Filter label berdasarkan teks pencarian (case-insensitive)
  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredLabels = allLabels
          .where((label) => label.name.toLowerCase().contains(query) ||
              label.description.toLowerCase().contains(query))
          .toList();
      // Reset pilihan jika tidak ada dalam hasil filter
      if (!_filteredLabels.contains(_selectedLabel)) {
        _selectedLabel = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          "Cari Label",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        // Background gradient sama dengan halaman lain
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xff0f0c29), Color(0xff302b63), Color(0xff24243e)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 12),

              // ── KOTAK PENCARIAN ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withOpacity(0.2)),
                  ),
                  child: TextField(
                    controller: _searchController,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: "Cari label, misal: masak, mentah...",
                      hintStyle: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 14,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: Colors.white.withOpacity(0.5),
                      ),
                      // Tombol X untuk hapus teks pencarian
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.close_rounded,
                                  color: Colors.white.withOpacity(0.5)),
                              onPressed: () {
                                _searchController.clear();
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Jumlah hasil pencarian
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Text(
                      "${_filteredLabels.length} label ditemukan",
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 12,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // ── DAFTAR LABEL + DETAIL ────────────────────────────────────
              Expanded(
                child: _filteredLabels.isEmpty
                    ? _buildEmpty()
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: _filteredLabels.length,
                        itemBuilder: (context, index) {
                          final label = _filteredLabels[index];
                          final isSelected = _selectedLabel == label;
                          return _buildLabelCard(label, isSelected);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Tampilan saat hasil pencarian kosong ─────────────────────────────────
  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded,
              size: 56, color: Colors.white.withOpacity(0.2)),
          const SizedBox(height: 12),
          Text(
            "Label tidak ditemukan",
            style: TextStyle(
              color: Colors.white.withOpacity(0.4),
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "Coba kata kunci lain",
            style: TextStyle(
              color: Colors.white.withOpacity(0.25),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ── Card untuk setiap label ──────────────────────────────────────────────
  Widget _buildLabelCard(LabelInfo label, bool isSelected) {
    return GestureDetector(
      // Tap card → tampilkan atau sembunyikan detail
      onTap: () {
        setState(() {
          _selectedLabel = isSelected ? null : label;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? label.color.withOpacity(0.12)
              : Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? label.color.withOpacity(0.5)
                : Colors.white.withOpacity(0.12),
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            // ── Header card: icon + nama + panah ──
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Icon dalam kotak berwarna
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: label.color.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(label.icon, color: label.color, size: 22),
                  ),
                  const SizedBox(width: 14),
                  // Nama label
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          label.description,
                          maxLines: isSelected ? 10 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.55),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Panah expand/collapse
                  Icon(
                    isSelected
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: Colors.white.withOpacity(0.4),
                  ),
                ],
              ),
            ),

            // ── Detail: muncul saat card dipilih ──
            if (isSelected) ...[
              Divider(
                color: label.color.withOpacity(0.3),
                height: 1,
                indent: 16,
                endIndent: 16,
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Column(
                  children: [
                    _buildDetailRow(
                      icon: Icons.visibility_rounded,
                      title: "Ciri-ciri",
                      content: label.ciri,
                      color: label.color,
                    ),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      icon: Icons.task_alt_rounded,
                      title: "Tindakan",
                      content: label.tindakan,
                      color: label.color,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Baris detail (ciri-ciri / tindakan) ─────────────────────────────────
  Widget _buildDetailRow({
    required IconData icon,
    required String title,
    required String content,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Icon kecil di sebelah kiri
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 14),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                content,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
