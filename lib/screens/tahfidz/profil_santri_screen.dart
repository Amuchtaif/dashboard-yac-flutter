import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/tahfidz_repository.dart';
import '../../services/tahfidz_service.dart';

class ProfilSantriScreen extends StatefulWidget {
  const ProfilSantriScreen({super.key});

  @override
  State<ProfilSantriScreen> createState() => _ProfilSantriScreenState();
}

class _ProfilSantriScreenState extends State<ProfilSantriScreen> {
  final TahfidzService _tahfidzService = TahfidzService();

  List<dynamic> _students = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchStudents();
  }

  Future<void> _fetchStudents() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final int? teacherId = prefs.getInt('userId');
      final studentsList = await _tahfidzService.getMyStudents(teacherId);

      if (mounted) {
        setState(() {
          _students = studentsList;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat data santri: $e';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Profil Santri',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 60, color: Colors.red.shade400),
                        const SizedBox(height: 16),
                        Text(_errorMessage!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _fetchStudents,
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                          child: const Text('Coba Lagi'),
                        )
                      ],
                    ),
                  ),
                )
              : _students.isEmpty
                  ? Center(
                      child: Text(
                        'Belum ada santri terdaftar',
                        style: GoogleFonts.poppins(color: Colors.grey.shade500),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _students.length,
                      itemBuilder: (context, index) {
                        final student = _students[index];
                        final studentId = int.tryParse(student['id']?.toString() ?? '');
                        final studentName = student['nama_siswa'] ?? student['full_name'] ?? student['name'] ?? 'Santri';
                        final studentClass = student['kelas'] ?? student['nama_kelas'] ?? '-';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade100),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.01),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              )
                            ],
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            leading: CircleAvatar(
                              backgroundColor: Colors.teal.withValues(alpha: 0.1),
                              child: Text(
                                studentName.isNotEmpty ? studentName[0].toUpperCase() : 'S',
                                style: GoogleFonts.poppins(color: Colors.teal, fontWeight: FontWeight.bold),
                              ),
                            ),
                            title: Text(
                              studentName,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: const Color(0xFF111827),
                              ),
                            ),
                            subtitle: Text(
                              'Kelas: $studentClass',
                              style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade500),
                            ),
                            trailing: Icon(Icons.chevron_right, color: Colors.grey.shade400),
                            onTap: () {
                              if (studentId == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('ID santri tidak valid')),
                                );
                                return;
                              }
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => StudentDetailProfileScreen(
                                    studentId: studentId,
                                    studentData: student,
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
    );
  }
}

class StudentDetailProfileScreen extends StatefulWidget {
  final int studentId;
  final Map<String, dynamic> studentData;

  const StudentDetailProfileScreen({
    super.key,
    required this.studentId,
    required this.studentData,
  });

  @override
  State<StudentDetailProfileScreen> createState() => _StudentDetailProfileScreenState();
}

class _StudentDetailProfileScreenState extends State<StudentDetailProfileScreen> with SingleTickerProviderStateMixin {
  final TahfidzRepository _repository = TahfidzRepository();

  late TabController _tabController;
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic> _summary = {};
  List<dynamic> _history = [];
  String _teacherName = '-';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadProfileData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadProfileData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final summaryResult = await _repository.getDashboard(widget.studentId);
      final historyResult = await _repository.getEntries({
        'student_id': widget.studentId,
        'limit': '1000',
      });

      if (mounted) {
        if (summaryResult['success'] == true && historyResult['success'] == true) {
          setState(() {
            _summary = summaryResult['data'] ?? {};
            _history = historyResult['data'] ?? [];
            final rawTeacher = (_summary['teacher_name'] ?? '').toString().trim();
            _teacherName = rawTeacher.isNotEmpty ? rawTeacher : '-';
            _isLoading = false;
          });
        } else {
          setState(() {
            _errorMessage = 'Gagal memuat detail profil santri. Silakan coba lagi.';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('StudentDetailProfileScreen error: $e');
      if (mounted) {
        setState(() {
          _errorMessage =
              'Tidak dapat terhubung ke server. Periksa koneksi internet Anda lalu coba lagi.';
          _isLoading = false;
        });
      }
    }
  }

  List<dynamic> _getFilteredHistory(String type) {
    return _history.where((e) {
      final entryType = e['entry_type'] ?? e['jenis_setoran'] ?? '';
      return entryType.toString().toUpperCase() == type.toUpperCase();
    }).toList();
  }

  String _safeInitial(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return 'S';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg =
        isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF6F9FC);
    final cardBg = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor =
        isDark
            ? theme.colorScheme.outlineVariant
            : const Color(0xFFF1F5F9);
    final primaryText =
        isDark ? theme.colorScheme.onSurface : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? theme.colorScheme.onSurfaceVariant : const Color(0xFF64748B);
    final accentBlue = const Color(0xFF1F3C88);
    final accentBlueSoft =
        isDark
            ? accentBlue.withValues(alpha: 0.22)
            : const Color(0xFFEEF2FF);
    final cardShadow =
        isDark
            ? const <BoxShadow>[]
            : [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.045),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ];

    final rawName =
        (widget.studentData['nama_siswa'] ??
                widget.studentData['full_name'] ??
                widget.studentData['name'] ??
                '')
            .toString()
            .trim();
    final studentName = rawName.isNotEmpty ? rawName : 'Santri';
    final rawClass =
        (widget.studentData['kelas'] ?? widget.studentData['nama_kelas'] ?? '')
            .toString()
            .trim();
    final studentClass = rawClass.isNotEmpty ? rawClass : '-';

    final double baselineJuz =
        double.tryParse(_summary['baseline_juz']?.toString() ?? '0') ?? 0.0;
    final double targetSemester =
        double.tryParse(_summary['target_semester']?.toString() ?? '0') ?? 0.0;
    final int totalHafalanBaru =
        int.tryParse(_summary['total_hafalan_baru']?.toString() ?? '0') ?? 0;
    final double totalHafalan =
        double.tryParse(_summary['total_juz']?.toString() ?? '0') ?? 0.0;
    final double percentage =
        double.tryParse(_summary['progress_semester']?.toString() ?? '0') ??
        0.0;

    final juzFormat = NumberFormat('#,##0.##', 'id_ID');
    final intFormat = NumberFormat.decimalPattern('id_ID');

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: scaffoldBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: BackButton(color: primaryText),
        title: Text(
          'Detail Profil Santri',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: primaryText,
          ),
        ),
        centerTitle: true,
      ),
      body:
          _isLoading
              ? const Center(
                child: CircularProgressIndicator(color: Color(0xFF1F3C88)),
              )
              : _errorMessage != null
              ? _buildErrorState()
              : NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) {
                  return [
                    SliverToBoxAdapter(
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: cardShadow,
                        ),
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: accentBlueSoft,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Text(
                                    _safeInitial(studentName),
                                    style: GoogleFonts.poppins(
                                      color:
                                          isDark
                                              ? const Color(0xFF93C5FD)
                                              : accentBlue,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        studentName,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          fontSize: 17,
                                          fontWeight: FontWeight.bold,
                                          color: primaryText,
                                          height: 1.3,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Kelas $studentClass  •  Pengampu: $_teacherName',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: secondaryText,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Divider(color: borderColor, height: 1),
                            const SizedBox(height: 16),

                            // Primary metric: Total Hafalan & Target Progress
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Total Hafalan',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: secondaryText,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          '${juzFormat.format(totalHafalan)} Juz',
                                          style: GoogleFonts.poppins(
                                            fontSize: 26,
                                            fontWeight: FontWeight.bold,
                                            color: primaryText,
                                            height: 1.15,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'Capaian Target',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: secondaryText,
                                      ),
                                    ),
                                    Text(
                                      '${percentage.clamp(0.0, 999.9).toStringAsFixed(1)}%',
                                      style: GoogleFonts.poppins(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color:
                                            isDark
                                                ? const Color(0xFF93C5FD)
                                                : accentBlue,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Semantics(
                              label:
                                  'Pencapaian target ${percentage.clamp(0.0, 100.0).toStringAsFixed(1)} persen',
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: (percentage / 100.0).clamp(0.0, 1.0),
                                  backgroundColor:
                                      isDark
                                          ? theme.colorScheme
                                              .surfaceContainerHighest
                                          : const Color(0xFFF1F5F9),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    isDark
                                        ? const Color(0xFF60A5FA)
                                        : accentBlue,
                                  ),
                                  minHeight: 8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Secondary metrics strip (flat, no nested cards)
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final isNarrow = constraints.maxWidth < 280;
                                final items = [
                                  _buildSecondaryMetric(
                                    'Baseline',
                                    '${juzFormat.format(baselineJuz)} Juz',
                                    primaryText,
                                    secondaryText,
                                  ),
                                  _buildSecondaryMetric(
                                    'Target Semester',
                                    '${juzFormat.format(targetSemester)} Juz',
                                    primaryText,
                                    secondaryText,
                                  ),
                                  _buildSecondaryMetric(
                                    'Hafalan Baru',
                                    '${intFormat.format(totalHafalanBaru)} Setoran',
                                    primaryText,
                                    secondaryText,
                                  ),
                                ];
                                if (isNarrow) {
                                  return Wrap(
                                    spacing: 20,
                                    runSpacing: 12,
                                    children: items,
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(child: items[0]),
                                    Container(
                                      width: 1,
                                      height: 28,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      color: borderColor,
                                    ),
                                    Expanded(child: items[1]),
                                    Container(
                                      width: 1,
                                      height: 28,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      color: borderColor,
                                    ),
                                    Expanded(child: items[2]),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _StickyTabBarDelegate(
                        backgroundColor: scaffoldBg,
                        cardBg: cardBg,
                        isDark: isDark,
                        textScale: MediaQuery.textScalerOf(
                          context,
                        ).scale(1.0).clamp(1.0, 1.8),
                        tabBar: TabBar(
                          controller: _tabController,
                          isScrollable: false,
                          labelPadding: EdgeInsets.zero,
                          labelColor: Colors.white,
                          unselectedLabelColor: secondaryText,
                          indicatorSize: TabBarIndicatorSize.tab,
                          dividerColor: Colors.transparent,
                          indicator: BoxDecoration(
                            color: accentBlue,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          labelStyle: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          unselectedLabelStyle: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                          tabs: const [
                            Tab(text: 'Setoran'),
                            Tab(text: 'Murojaah'),
                            Tab(text: 'Tasmi\''),
                            Tab(text: 'Ujian'),
                          ],
                        ),
                      ),
                    ),
                  ];
                },
                body: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildHistoryTab('HAFALAN_BARU', 'Setoran'),
                    _buildHistoryTab('MUROJAAH', 'Murojaah'),
                    _buildHistoryTab('TASMI', 'Tasmi\''),
                    _buildHistoryTab('UJIAN', 'Ujian'),
                  ],
                ),
              ),
    );
  }

  Widget _buildSecondaryMetric(
    String label,
    String val,
    Color primaryText,
    Color secondaryText,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: secondaryText,
            fontWeight: FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            val,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: primaryText,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab(String type, String tabLabel) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor =
        isDark ? theme.colorScheme.outlineVariant : const Color(0xFFF1F5F9);
    final primaryText =
        isDark ? theme.colorScheme.onSurface : const Color(0xFF0F172A);
    final secondaryText =
        isDark ? theme.colorScheme.onSurfaceVariant : const Color(0xFF64748B);
    final softShadow =
        isDark
            ? const <BoxShadow>[]
            : [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.035),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ];

    final list = _getFilteredHistory(type);
    if (list.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadProfileData,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: constraints.maxHeight > 180 ? constraints.maxHeight : 180,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.history_toggle_off_rounded,
                            size: 48,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Belum ada riwayat $tabLabel',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              color: secondaryText,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadProfileData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: list.length,
        itemBuilder: (context, index) {
          final item = list[index];
          final parsedDate =
              item['date'] != null
                  ? DateTime.tryParse(item['date'].toString())
                  : null;
          final date =
              parsedDate != null
                  ? DateFormat('dd MMM yyyy').format(parsedDate)
                  : '-';
          final surahStart =
              (item['surah_awal'] ?? item['surah_start'] ?? '').toString().trim();
          final surahEnd =
              (item['surah_akhir'] ?? item['surah_end'] ?? '').toString().trim();
          final ayatStart =
              (item['ayat_awal'] ??
                      item['start_ayah'] ??
                      item['ayat_start'] ??
                      '')
                  .toString()
                  .trim();
          final ayatEnd =
              (item['ayat_akhir'] ?? item['end_ayah'] ?? item['ayat_end'] ?? '')
                  .toString()
                  .trim();
          final score =
              (item['status'] ??
                      item['quality'] ??
                      item['nilai'] ??
                      item['score']?.toString() ??
                      '-')
                  .toString()
                  .trim();
          final notes = (item['notes'] ?? item['catatan'] ?? '').toString().trim();
          final lineCount =
              int.tryParse(
                (item['total_baris'] ?? item['jumlah_baris'] ?? '0').toString(),
              ) ??
              0;

          final metaParts = <String>[date];
          if (lineCount > 0) metaParts.add('$lineCount baris');
          if (notes.isNotEmpty) metaParts.add('Ada catatan');
          final subtitleText = metaParts.join('  •  ');

          final String titleText;
          if (surahStart.isEmpty && surahEnd.isEmpty) {
            titleText = tabLabel;
          } else if (surahStart == surahEnd || surahEnd.isEmpty) {
            titleText =
                (ayatStart.isNotEmpty || ayatEnd.isNotEmpty)
                    ? '$surahStart: ${ayatStart.isEmpty ? '-' : ayatStart} - ${ayatEnd.isEmpty ? '-' : ayatEnd}'
                    : surahStart;
          } else {
            titleText =
                '$surahStart (${ayatStart.isEmpty ? '-' : ayatStart}) s/d $surahEnd (${ayatEnd.isEmpty ? '-' : ayatEnd})';
          }

          Color statusColor = const Color(0xFF94A3B8);
          Color statusBg = const Color(0xFFF1F5F9);
          String statusLabel = score.isNotEmpty ? score : '-';

          if (score.toLowerCase() == 'lancar' ||
              score.toLowerCase() == 'ziyadah') {
            statusColor = const Color(0xFF10B981);
            statusBg = const Color(0xFFECFDF5);
            statusLabel = 'Lancar';
          } else if (score.toLowerCase() == 'kurang' ||
              score.toLowerCase() == 'kurang lancar') {
            statusColor = const Color(0xFFF59E0B);
            statusBg = const Color(0xFFFEF3C7);
            statusLabel = 'Kurang';
          } else if (score.toLowerCase() == 'tidak' ||
              score.toLowerCase() == 'ulang' ||
              score.toLowerCase() == 'tidak lancar') {
            statusColor = const Color(0xFFEF4444);
            statusBg = const Color(0xFFFEF2F2);
            statusLabel = 'Ulang';
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              boxShadow: softShadow,
            ),
            child: Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                title: Text(
                  titleText,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    color: primaryText,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 3.0),
                  child: Text(
                    subtitleText,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: secondaryText,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                trailing: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color:
                          isDark
                              ? statusColor.withValues(alpha: 0.18)
                              : statusBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Divider(color: borderColor, height: 1),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      notes.isNotEmpty
                          ? notes
                          : 'Tidak ada catatan tambahan.',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color:
                            notes.isNotEmpty
                                ? secondaryText
                                : const Color(0xFF94A3B8),
                        fontStyle:
                            notes.isNotEmpty
                                ? FontStyle.normal
                                : FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
      },
    ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off_rounded, size: 60, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'Terjadi kesalahan pemuatan data',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontSize: 14),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadProfileData,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1F3C88),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            )
          ],
        ),
      ),
    );
  }
}

class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final Color backgroundColor;
  final Color cardBg;
  final bool isDark;
  final double textScale;
  final TabBar tabBar;

  const _StickyTabBarDelegate({
    required this.backgroundColor,
    required this.cardBg,
    required this.isDark,
    required this.textScale,
    required this.tabBar,
  });

  double get _height => 62.0 * textScale;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: backgroundColor,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      alignment: Alignment.center,
      child: Container(
        height: 46 * textScale,
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
          boxShadow:
              isDark
                  ? const []
                  : [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.035),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
        ),
        padding: const EdgeInsets.all(4),
        child: tabBar,
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyTabBarDelegate oldDelegate) {
    return oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.cardBg != cardBg ||
        oldDelegate.isDark != isDark ||
        oldDelegate.textScale != textScale ||
        oldDelegate.tabBar != tabBar;
  }
}
