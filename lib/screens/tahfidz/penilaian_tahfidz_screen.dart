import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import '../../services/tahfidz_service.dart';
import '../../providers/tahfidz_provider.dart';
import '../../utils/access_control.dart';

class PenilaianTahfidzScreen extends StatefulWidget {
  const PenilaianTahfidzScreen({super.key});

  @override
  State<PenilaianTahfidzScreen> createState() => _PenilaianTahfidzScreenState();
}

class _PenilaianTahfidzScreenState extends State<PenilaianTahfidzScreen> {
  final TahfidzService _service = TahfidzService();

  List<dynamic> _studentsList = [];
  List<dynamic> _assessmentTypes = [];
  bool _isLoadingTypes = true;
  int? _selectedStudentId;
  DateTime _selectedDate = DateTime.now();
  String _category = '';

  final TextEditingController _tajweedController = TextEditingController();
  final TextEditingController _fluencyController = TextEditingController();
  final TextEditingController _makhrajController = TextEditingController();
  final TextEditingController _commentsController = TextEditingController();

  double _averageScore = 0.0;

  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isInputView = false;
  String? _errorMessage;
  String? _typesErrorMessage;

  // Coordinator state
  bool _isKoordinator = false;
  List<dynamic> _coordAssessmentRecords = [];
  List<dynamic> _teacherAssessmentRecords = [];

  @override
  void initState() {
    super.initState();
    _isKoordinator = AccessControl.can('is_koordinator');
    _fetchAssessmentTypes();
    if (_isKoordinator) {
      _fetchCoordinatorData();
    } else {
      _fetchTeacherData();
    }

    // Add listeners for automatic average calculation
    _tajweedController.addListener(_calculateAverage);
    _fluencyController.addListener(_calculateAverage);
    _makhrajController.addListener(_calculateAverage);
  }

  @override
  void dispose() {
    _tajweedController.dispose();
    _fluencyController.dispose();
    _makhrajController.dispose();
    _commentsController.dispose();
    super.dispose();
  }

  void _calculateAverage() {
    final t = double.tryParse(_tajweedController.text.replaceAll(',', '.')) ?? 0;
    final f = double.tryParse(_fluencyController.text.replaceAll(',', '.')) ?? 0;
    final m = double.tryParse(_makhrajController.text.replaceAll(',', '.')) ?? 0;

    if (mounted) {
      setState(() {
        _averageScore = (t + f + m) / 3;
      });
    }
  }

  Future<void> _fetchTeacherData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final int? teacherId = prefs.getInt('userId');
      final String? teacherName = prefs.getString('fullName');

      if (!mounted) return;
      final provider = Provider.of<TahfidzProvider>(context, listen: false);
      if (provider.myStudents.isEmpty) {
        await provider.fetchMyStudents(teacherId, teacherName: teacherName);
      } else {
        provider.setTeacherInfo(teacherId, teacherName);
      }

      final history = await _service.getAssessmentHistory(teacherId: teacherId);

      if (!mounted) return;
      setState(() {
        _studentsList = provider.myStudents;
        _teacherAssessmentRecords = history;
      });
    } catch (e) {
      debugPrint("Error fetching teacher data: $e");
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat data penilaian. Silakan coba lagi.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchCoordinatorData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      // Fetch all assessments for coordinator (no date filter)
      final records = await _service.getAssessmentHistory();
      if (mounted) {
        setState(() => _coordAssessmentRecords = records);
      }
    } catch (e) {
      debugPrint('Error fetching coordinator assessment data: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal memuat data monitoring penilaian. Silakan coba lagi.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchAssessmentTypes() async {
    setState(() {
      _isLoadingTypes = true;
      _typesErrorMessage = null;
    });
    try {
      debugPrint('PenilaianTahfidzScreen: Fetching assessment types...');
      final types = await _service.getAssessmentTypes();
      debugPrint('PenilaianTahfidzScreen: Received ${types.length} types');

      if (mounted) {
        setState(() {
          if (types.isNotEmpty) {
            _assessmentTypes = types;
            // Check if current category is available in new types
            bool exists = types.any((t) {
              final name =
                  (t['name'] ??
                          t['jenis'] ??
                          t['type_name'] ??
                          t['assessment_type'] ??
                          '')
                      .toString();
              return name == _category;
            });

            if (!exists) {
              _category =
                  (types.first['name'] ??
                          types.first['jenis'] ??
                          types.first['type_name'] ??
                          types.first['assessment_type'] ??
                          'Bulanan')
                      .toString();
            }
          }
        });
      }
    } catch (e) {
      debugPrint('PenilaianTahfidzScreen: Error fetching assessment types: $e');
      if (mounted) {
        setState(() {
          _typesErrorMessage = 'Gagal memuat jenis penilaian.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoadingTypes = false);
    }
  }

  Future<void> _submitPenilaian() async {
    if (_selectedStudentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih siswa terlebih dahulu')),
      );
      return;
    }

    final int tajweed =
        int.tryParse(_tajweedController.text.trim().replaceAll(',', '.')) ?? -1;
    final int fluency =
        int.tryParse(_fluencyController.text.trim().replaceAll(',', '.')) ?? -1;
    final int makhraj =
        int.tryParse(_makhrajController.text.trim().replaceAll(',', '.')) ?? -1;

    if (tajweed < 0 ||
        tajweed > 100 ||
        fluency < 0 ||
        fluency > 100 ||
        makhraj < 0 ||
        makhraj > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nilai Tajwid, Kelancaran, dan Makhraj harus 0–100.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final provider = Provider.of<TahfidzProvider>(context, listen: false);
    final int? teacherId = provider.teacherId;

    if (teacherId == null) {
      setState(() => _isSubmitting = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ID Pengampu tidak ditemukan. Silakan login ulang.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final categories = _assessmentTypes
        .map(
          (t) =>
              (t['name'] ??
                      t['jenis'] ??
                      t['type_name'] ??
                      t['assessment_type'] ??
                      '')
                  .toString(),
        )
        .where((name) => name.isNotEmpty)
        .toList();
    final fallbackCategories =
        categories.isEmpty ? ['Bulanan', 'Ujian', 'Harian'] : categories;
    final effectiveCategory =
        fallbackCategories.contains(_category)
            ? _category
            : fallbackCategories.first;

    // Find assessment type ID if available
    dynamic typeId;
    if (_assessmentTypes.isNotEmpty) {
      final selectedType = _assessmentTypes.firstWhere(
        (t) => (t['name'] ?? t['jenis'] ?? '').toString() == effectiveCategory,
        orElse: () => null,
      );
      if (selectedType != null) {
        typeId = selectedType['id'] ??
            selectedType['id_jenis'] ??
            selectedType['id_jenis_penilaian'];
      }
    }

    int total = (tajweed + fluency + makhraj) ~/ 3;

    final data = {
      "student_id": _selectedStudentId,
      "id_santri": _selectedStudentId,
      "assessment_date": DateFormat('yyyy-MM-dd').format(_selectedDate),
      "tgl_penilaian": DateFormat('yyyy-MM-dd').format(_selectedDate),
      "category": effectiveCategory,
      "jenis": effectiveCategory,
      "type_id": typeId,
      "id_jenis": typeId,
      "assessment_type_id": typeId,
      "id_jenis_penilaian": typeId,
      "tajweed_score": tajweed,
      "nilai_tajwid": tajweed,
      "fluency_score": fluency,
      "nilai_kelancaran": fluency,
      "makhraj_score": makhraj,
      "nilai_makhraj": makhraj,
      "total_score": total,
      "nilai_total": total,
      "comments": _commentsController.text,
      "catatan": _commentsController.text,
      "keterangan": _commentsController.text,
      "teacher_id": teacherId,
      "id_pengampu": teacherId,
      "teacher_name": provider.teacherName,
    };

    final result = await _service.submitAssessment(data);

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Penilaian Tersimpan'),
          backgroundColor: Colors.green,
        ),
      );
      setState(() {
        _isInputView = false;
        // Reset form
        _tajweedController.clear();
        _fluencyController.clear();
        _makhrajController.clear();
        _commentsController.clear();
        _selectedStudentId = null;
      });
      _fetchTeacherData(); // Refresh history
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal: ${result['message']}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showEditAssessmentSheet(Map<String, dynamic> record) async {
    final id = int.tryParse(record['id']?.toString() ?? '0') ?? 0;
    final studentId =
        int.tryParse(record['student_id']?.toString() ?? '0') ?? 0;
    if (id <= 0 || studentId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data penilaian tidak valid untuk diedit'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _EditAssessmentSheet(
          record: record,
          assessmentTypes: _assessmentTypes,
          onSubmit: (payload) => _service.submitAssessment(payload),
        );
      },
    );

    if (updated == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Penilaian berhasil diperbarui'),
          backgroundColor: Colors.green,
        ),
      );
      if (_isKoordinator) {
        _fetchCoordinatorData();
      } else {
        _fetchTeacherData();
      }
    }
  }

  Future<void> _deleteAssessment(int id) async {
    final result = await _service.deleteAssessment(id);
    if (!mounted) return;

    if (result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Penilaian berhasil dihapus'),
          backgroundColor: Colors.green,
        ),
      );
      if (_isKoordinator) {
        _fetchCoordinatorData();
      } else {
        _fetchTeacherData();
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus: ${result['message']}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isKoordinator) {
      return _buildCoordinatorView();
    }

    return _isInputView ? _buildInputView() : _buildHistoryListView();
  }

  Widget _buildHistoryListView() {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'Daftar Penilaian',
          style: GoogleFonts.poppins(
            color: const Color(0xFF1E293B),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat Ulang',
            onPressed: _fetchTeacherData,
          ),
        ],
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _errorMessage != null
              ? _buildErrorState(_errorMessage!, _fetchTeacherData)
              : _teacherAssessmentRecords.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: _teacherAssessmentRecords.length,
                itemBuilder: (context, index) {
                  final record = _teacherAssessmentRecords[index];
                  return _buildAssessmentCard(record);
                },
              ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => setState(() => _isInputView = true),
        backgroundColor: const Color(0xFF3B82F6),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(
          "Tambah Penilaian",
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmDeleteAssessment() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            "Konfirmasi Hapus",
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
          content: Text(
            "Apakah Anda yakin ingin menghapus data penilaian ini?",
            style: GoogleFonts.poppins(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                "Batal",
                style: GoogleFonts.poppins(color: Colors.grey),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                "Hapus",
                style: GoogleFonts.poppins(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  Widget _buildErrorState(String message, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: 64, color: Colors.red[300]),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                color: const Color(0xFF475569),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text('Coba Lagi', style: GoogleFonts.poppins()),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.assignment_outlined, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            "Belum ada data penilaian.",
            style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 16),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildAssessmentCard(Map<String, dynamic> record) {
    // Similar to coordinator card but maybe simplified
    final studentName = record['student_name'] ?? record['nama_siswa'] ?? '-';
    final category = record['category'] ?? '-';
    final date = record['assessment_date'] ?? '-';
    final total = record['total_score']?.toString() ?? '-';
    final id = int.tryParse(record['id']?.toString() ?? '0') ?? 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Dismissible(
        key: Key('assessment_$id'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: Colors.redAccent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.delete, color: Colors.white),
        ),
        confirmDismiss: (direction) => _confirmDeleteAssessment(),
        onDismissed: (direction) {
          _deleteAssessment(id);
        },
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _showEditAssessmentSheet(record),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Center(
                      child: Text(
                        studentName.isNotEmpty
                            ? studentName[0].toUpperCase()
                            : '?',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                          color: const Color(0xFF3B82F6),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          studentName,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "$category • $date",
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      total,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: const Color(0xFF10B981),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Semantics(
                    button: true,
                    label: 'Edit penilaian $studentName',
                    child: IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: Color(0xFF3B82F6),
                      ),
                      tooltip: 'Edit Nilai',
                      onPressed: () => _showEditAssessmentSheet(record),
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Hapus penilaian $studentName',
                    child: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: Colors.redAccent,
                      ),
                      tooltip: 'Hapus Nilai',
                      onPressed: () async {
                        final confirmed = await _confirmDeleteAssessment();
                        if (confirmed && mounted) {
                          await _deleteAssessment(id);
                        }
                      },
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputView() {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Kembali',
          onPressed: () => setState(() => _isInputView = false),
        ),
        title: Text(
          'Input Penilaian',
          style: GoogleFonts.poppins(
            color: const Color(0xFF1E293B),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _errorMessage != null
              ? _buildErrorState(_errorMessage!, _fetchTeacherData)
              : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCard([
                      Row(
                        children: [
                          const Icon(
                            Icons.person_pin_rounded,
                            size: 18,
                            color: Color(0xFF3B82F6),
                          ),
                          const SizedBox(width: 8),
                          _buildLabel('Pilih Siswa'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildStudentDropdown(),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_month_rounded,
                            size: 18,
                            color: Color(0xFF3B82F6),
                          ),
                          const SizedBox(width: 8),
                          _buildLabel('Tanggal Penilaian'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildDatePicker(),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Icon(
                            Icons.category_rounded,
                            size: 18,
                            color: Color(0xFF3B82F6),
                          ),
                          const SizedBox(width: 8),
                          _buildLabel('Jenis Penilaian'),
                          const Spacer(),
                          if (!_isLoadingTypes)
                            Semantics(
                              button: true,
                              label: 'Muat ulang jenis penilaian',
                              child: IconButton(
                                icon: const Icon(Icons.refresh, size: 20),
                                onPressed: _fetchAssessmentTypes,
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                tooltip: 'Refresh Jenis Penilaian',
                              ),
                            ),
                        ],
                      ),
                      if (_typesErrorMessage != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _typesErrorMessage!,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Colors.red[700],
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _fetchAssessmentTypes,
                              child: Text(
                                'Coba Lagi',
                                style: GoogleFonts.poppins(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      _buildCategoryDropdown(),
                    ]),
                    const SizedBox(height: 20),
                    _buildCard([
                      Row(
                        children: [
                          const Icon(
                            Icons.stars_rounded,
                            size: 18,
                            color: Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "Input Nilai (0-100)",
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _buildScoreInput(
                        "Tajwid",
                        _tajweedController,
                        Icons.menu_book_rounded,
                      ),
                      const SizedBox(height: 14),
                      _buildScoreInput(
                        "Kelancaran",
                        _fluencyController,
                        Icons.record_voice_over_rounded,
                      ),
                      const SizedBox(height: 14),
                      _buildScoreInput(
                        "Makhraj",
                        _makhrajController,
                        Icons.record_voice_over_rounded,
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Rata-rata Nilai",
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                                Text(
                                  "Otomatis terhitung",
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    color: const Color(0xFF94A3B8),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              _averageScore.toStringAsFixed(1),
                              style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF3B82F6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ]),
                    const SizedBox(height: 20),
                    _buildCard([
                      Row(
                        children: [
                          const Icon(
                            Icons.comment_rounded,
                            size: 18,
                            color: Color(0xFF6366F1),
                          ),
                          const SizedBox(width: 8),
                          _buildLabel("Catatan / Komentar"),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _commentsController,
                        maxLines: 4,
                        style: GoogleFonts.poppins(fontSize: 14),
                        decoration: InputDecoration(
                          hintText: "Tulis catatan perkembangan...",
                          hintStyle: GoogleFonts.poppins(
                            color: const Color(0xFF94A3B8),
                            fontSize: 13,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 30),
                    Container(
                      width: double.infinity,
                      height: 56,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF3B82F6,
                            ).withValues(alpha: 0.3),
                            blurRadius: 15,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _submitPenilaian,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: Text(
                          _isSubmitting
                              ? "Sedang Menyimpan..."
                              : "Simpan Penilaian",
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFE2E8F0).withValues(alpha: 0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF475569),
      ),
    );
  }

  Widget _buildStudentDropdown() {
    if (_studentsList.isEmpty) {
      return Text(
        "Anda belum memiliki daftar santri binaan.",
        style: GoogleFonts.poppins(fontSize: 12, color: Colors.red[400]),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _selectedStudentId,
          isExpanded: true,
          hint: const Text("Pilih Santri"),
          items:
              _studentsList.map((s) {
                int id = int.tryParse(s['id'].toString()) ?? 0;
                return DropdownMenuItem<int>(
                  value: id,
                  child: Text(
                    "${s['nama_siswa'] ?? s['nama_santri'] ?? s['nama_lengkap'] ?? s['full_name'] ?? s['name'] ?? '-'}${s['kelas'] != null
                        ? ' - ${s['kelas']}'
                        : s['nama_kelas'] != null
                        ? ' - ${s['nama_kelas']}'
                        : ''}",
                  ),
                );
              }).toList(),
          onChanged: (val) => setState(() => _selectedStudentId = val),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    List<String> categories = [];
    if (_assessmentTypes.isNotEmpty) {
      categories =
          _assessmentTypes
              .map(
                (t) =>
                    (t['name'] ??
                            t['jenis'] ??
                            t['type_name'] ??
                            t['assessment_type'] ??
                            '')
                        .toString(),
              )
              .where((name) => name.isNotEmpty)
              .toList();
    }

    if (categories.isEmpty) {
      categories = ["Bulanan", "Ujian", "Harian"];
    }

    final String? effectiveCategory =
        categories.contains(_category)
            ? _category
            : (categories.isNotEmpty ? categories.first : null);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: effectiveCategory,
          isExpanded: true,
          hint: Text(
            _isLoadingTypes ? "Memuat..." : "Pilih Jenis Penilaian",
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          icon: _isLoadingTypes
              ? const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
              : const Icon(Icons.keyboard_arrow_down_rounded),
          items:
              categories.map((c) {
                return DropdownMenuItem<String>(
                  value: c,
                  child: Text(c, style: GoogleFonts.poppins(fontSize: 14)),
                );
              }).toList(),
          onChanged: (val) {
            if (val != null) setState(() => _category = val);
          },
        ),
      ),
    );
  }

  Widget _buildDatePicker() {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _selectedDate,
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
        );
        if (picked != null) setState(() => _selectedDate = picked);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(DateFormat('dd MMMM yyyy').format(_selectedDate)),
            const Icon(Icons.calendar_today, size: 18, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreInput(
    String label,
    TextEditingController controller,
    IconData icon,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFF64748B)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E293B),
            ),
          ),
        ),
        SizedBox(
          width: 80,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            onChanged: (_) => _calculateAverage(),
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ====== COORDINATOR VIEW ======
  Widget _buildCoordinatorView() {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'Monitoring Penilaian',
          style: GoogleFonts.poppins(
            color: const Color(0xFF1E293B),
            fontWeight: FontWeight.w600,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchCoordinatorData,
            tooltip: 'Muat Ulang',
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Total Penilaian: ${_coordAssessmentRecords.length}',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange[800],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Records List
          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _errorMessage != null
                    ? _buildErrorState(_errorMessage!, _fetchCoordinatorData)
                    : _coordAssessmentRecords.isEmpty
                    ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.assessment_outlined,
                            size: 64,
                            color: Colors.grey[300],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Belum ada data penilaian yang diinput',
                            style: GoogleFonts.poppins(color: Colors.grey[500]),
                          ),
                        ],
                      ),
                    )
                    : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _coordAssessmentRecords.length,
                      itemBuilder: (context, index) {
                        final record = _coordAssessmentRecords[index];
                        return _buildCoordAssessmentCard(record);
                      },
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoordAssessmentCard(Map<String, dynamic> record) {
    final studentName = record['student_name'] ?? '-';
    final category = record['category'] ?? '-';
    final tajweed = record['tajweed_score']?.toString() ?? '-';
    final fluency = record['fluency_score']?.toString() ?? '-';
    final makhraj = record['makhraj_score']?.toString() ?? '-';
    final teacherName = record['teacher_name'] ?? '-';
    final comments = record['comments'] ?? '';
    final id = int.tryParse(record['id']?.toString() ?? '0') ?? 0;

    // Calculate average
    double avg = 0;
    int count = 0;
    for (var score in [
      record['tajweed_score'],
      record['fluency_score'],
      record['makhraj_score'],
    ]) {
      if (score != null) {
        avg +=
            (score is int
                ? score.toDouble()
                : double.tryParse(score.toString()) ?? 0);
        count++;
      }
    }
    if (count > 0) avg = avg / count;

    Color avgColor;
    if (avg >= 80) {
      avgColor = Colors.green;
    } else if (avg >= 60) {
      avgColor = Colors.orange;
    } else {
      avgColor = Colors.red;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Dismissible(
        key: Key('coord_assessment_$id'),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: Colors.redAccent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.delete, color: Colors.white),
        ),
        confirmDismiss: (direction) => _confirmDeleteAssessment(),
        onDismissed: (direction) {
          _deleteAssessment(id);
        },
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _showEditAssessmentSheet(record),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.orange.withValues(alpha: 0.1),
                          child: Text(
                            studentName.toString().trim().isNotEmpty
                                ? studentName.toString().trim().substring(0, 1).toUpperCase()
                                : '?',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange[800],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                studentName,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Pengampu: $teacherName',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: avgColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            avg.toStringAsFixed(0),
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: avgColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Semantics(
                          button: true,
                          label: 'Edit penilaian $studentName',
                          child: IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 19,
                              color: Color(0xFF3B82F6),
                            ),
                            tooltip: 'Edit Nilai',
                            onPressed: () => _showEditAssessmentSheet(record),
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: 'Hapus penilaian $studentName',
                          child: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 19,
                              color: Colors.redAccent,
                            ),
                            tooltip: 'Hapus Nilai',
                            onPressed: () async {
                              final confirmed = await _confirmDeleteAssessment();
                              if (confirmed && mounted) {
                                await _deleteAssessment(id);
                              }
                            },
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                          ),
                        ),
                      ],
                    ),
                const SizedBox(height: 10),
                const Divider(height: 1),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildCoordScoreChip('Tajwid', tajweed),
                    const SizedBox(width: 8),
                    _buildCoordScoreChip('Kelancaran', fluency),
                    const SizedBox(width: 8),
                    _buildCoordScoreChip('Makhraj', makhraj),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.purple.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Jenis: $category',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: Colors.purple,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (comments.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.note, size: 16, color: Colors.grey[400]),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          comments,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
    ),
    );
  }

  Widget _buildCoordScoreChip(String label, String score) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Column(
          children: [
            Text(
              score,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            Text(
              label,
              style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet modal for editing an existing tahfidz assessment record.
class _EditAssessmentSheet extends StatefulWidget {
  final Map<String, dynamic> record;
  final List<dynamic> assessmentTypes;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic> payload)
  onSubmit;

  const _EditAssessmentSheet({
    required this.record,
    required this.assessmentTypes,
    required this.onSubmit,
  });

  @override
  State<_EditAssessmentSheet> createState() => _EditAssessmentSheetState();
}

class _EditAssessmentSheetState extends State<_EditAssessmentSheet> {
  late final TextEditingController _tajweedController;
  late final TextEditingController _fluencyController;
  late final TextEditingController _makhrajController;
  late final TextEditingController _commentsController;
  late DateTime _selectedDate;
  late String _category;
  double _averageScore = 0.0;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tajweedController = TextEditingController(
      text: (widget.record['tajweed_score'] ?? 0).toString(),
    );
    _fluencyController = TextEditingController(
      text: (widget.record['fluency_score'] ?? 0).toString(),
    );
    _makhrajController = TextEditingController(
      text: (widget.record['makhraj_score'] ?? 0).toString(),
    );
    _commentsController = TextEditingController(
      text: (widget.record['comments'] ?? '').toString(),
    );

    final rawDate = (widget.record['assessment_date'] ?? '').toString();
    _selectedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    _category = (widget.record['category'] ?? 'Bulanan').toString();

    _tajweedController.addListener(_recalculateAverage);
    _fluencyController.addListener(_recalculateAverage);
    _makhrajController.addListener(_recalculateAverage);
    _recalculateAverage();
  }

  @override
  void dispose() {
    _tajweedController.dispose();
    _fluencyController.dispose();
    _makhrajController.dispose();
    _commentsController.dispose();
    super.dispose();
  }

  void _recalculateAverage() {
    final t = double.tryParse(_tajweedController.text.replaceAll(',', '.')) ?? 0;
    final f = double.tryParse(_fluencyController.text.replaceAll(',', '.')) ?? 0;
    final m = double.tryParse(_makhrajController.text.replaceAll(',', '.')) ?? 0;
    if (mounted) {
      setState(() => _averageScore = (t + f + m) / 3);
    }
  }

  List<String> _buildCategories() {
    final categories =
        widget.assessmentTypes
            .map(
              (t) =>
                  (t['name'] ??
                          t['jenis'] ??
                          t['type_name'] ??
                          t['assessment_type'] ??
                          '')
                      .toString(),
            )
            .where((name) => name.isNotEmpty)
            .toList();
    if (categories.isEmpty) {
      categories.addAll(['Bulanan', 'Ujian', 'Harian']);
    }
    if (_category.isNotEmpty && !categories.contains(_category)) {
      categories.insert(0, _category);
    }
    return categories;
  }

  Future<void> _saveChanges() async {
    final tajweed =
        int.tryParse(_tajweedController.text.replaceAll(',', '.')) ?? -1;
    final fluency =
        int.tryParse(_fluencyController.text.replaceAll(',', '.')) ?? -1;
    final makhraj =
        int.tryParse(_makhrajController.text.replaceAll(',', '.')) ?? -1;

    if (tajweed < 0 ||
        tajweed > 100 ||
        fluency < 0 ||
        fluency > 100 ||
        makhraj < 0 ||
        makhraj > 100) {
      setState(() {
        _errorMessage = 'Nilai Tajwid, Kelancaran, dan Makhraj harus 0–100.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    dynamic typeId = widget.record['assessment_type_id'];
    for (final t in widget.assessmentTypes) {
      final name =
          (t['name'] ?? t['jenis'] ?? t['type_name'] ?? t['assessment_type'] ?? '')
              .toString();
      if (name == _category) {
        typeId = t['id'] ?? t['id_jenis'] ?? t['id_jenis_penilaian'];
        break;
      }
    }

    final id = int.tryParse(widget.record['id']?.toString() ?? '0') ?? 0;
    final studentId =
        int.tryParse(widget.record['student_id']?.toString() ?? '0') ?? 0;
    final teacherId = int.tryParse(
      widget.record['teacher_id']?.toString() ?? '',
    );
    final total = (tajweed + fluency + makhraj) ~/ 3;
    final formattedDate = DateFormat('yyyy-MM-dd').format(_selectedDate);

    final payload = {
      'id': id,
      'student_id': studentId,
      'assessment_date': formattedDate,
      'category': _category,
      'assessment_type_id': typeId,
      'tajweed_score': tajweed,
      'fluency_score': fluency,
      'makhraj_score': makhraj,
      'total_score': total,
      'comments': _commentsController.text.trim(),
      if (teacherId != null) 'teacher_id': teacherId,
    };

    final result = await widget.onSubmit(payload);
    if (!mounted) return;

    if (result['success'] == true) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _isSaving = false;
        _errorMessage =
            (result['message'] ?? 'Gagal memperbarui penilaian').toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final studentName =
        (widget.record['student_name'] ?? widget.record['nama_siswa'] ?? '-')
            .toString();
    final categories = _buildCategories();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Edit Nilai Tahfidz',
                        style: GoogleFonts.poppins(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                      Text(
                        studentName,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _isSaving ? null : () => Navigator.pop(context),
                ),
              ],
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Text(
                  _errorMessage!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.red[700],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = picked);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            DateFormat('dd MMM yyyy').format(_selectedDate),
                            style: GoogleFonts.poppins(fontSize: 13),
                          ),
                          const Icon(
                            Icons.calendar_today,
                            size: 16,
                            color: Colors.grey,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value:
                            categories.contains(_category)
                                ? _category
                                : categories.first,
                        isExpanded: true,
                        items:
                            categories
                                .map(
                                  (c) => DropdownMenuItem<String>(
                                    value: c,
                                    child: Text(
                                      c,
                                      style: GoogleFonts.poppins(fontSize: 13),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _category = val);
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _buildScoreField('Tajwid', _tajweedController),
            const SizedBox(height: 12),
            _buildScoreField('Kelancaran', _fluencyController),
            const SizedBox(height: 12),
            _buildScoreField('Makhraj', _makhrajController),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Rata-rata Nilai',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF475569),
                    ),
                  ),
                  Text(
                    _averageScore.toStringAsFixed(1),
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF3B82F6),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _commentsController,
              maxLines: 3,
              style: GoogleFonts.poppins(fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Catatan / Komentar',
                labelStyle: GoogleFonts.poppins(fontSize: 13),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveChanges,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _isSaving ? 'Menyimpan...' : 'Simpan Perubahan',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreField(String label, TextEditingController controller) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E293B),
            ),
          ),
        ),
        SizedBox(
          width: 90,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            onChanged: (_) => _recalculateAverage(),
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
