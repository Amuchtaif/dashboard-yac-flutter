import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/meal_attendance_service.dart';

class MealMonitoringPimpinanScreen extends StatefulWidget {
  final WidgetBuilder? operatorBuilder;

  const MealMonitoringPimpinanScreen({super.key, this.operatorBuilder});

  @override
  State<MealMonitoringPimpinanScreen> createState() =>
      _MealMonitoringPimpinanScreenState();
}

class _MealMonitoringPimpinanScreenState
    extends State<MealMonitoringPimpinanScreen> {
  static const Color _primary = Color(0xFF1F3C88);
  static const Color _primarySoft = Color(0xFFEEF2FF);
  static const Color _bg = Color(0xFFF6F9FC);
  static const Color _ink = Color(0xFF0F172A);
  static const Color _inkMuted = Color(0xFF475569);
  static const Color _inkSubtle = Color(0xFF64748B);
  static const Color _inkLight = Color(0xFF94A3B8);
  static const Color _divider = Color(0xFFF1F5F9);
  static const Color _success = Color(0xFF059669);
  static const Color _successSoft = Color(0xFFECFDF5);
  static const Color _warning = Color(0xFFD97706);

  DateTime _selectedDate = DateTime.now();
  String _selectedMeal = 'Siang';
  String _groupBy = 'kelas';
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic> _summary = {};
  List<dynamic> _groups = [];
  List<dynamic> _recent = [];

  @override
  void initState() {
    super.initState();
    _selectedMeal = _defaultMealType();
    _fetchRecap();
  }

  String _defaultMealType() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour <= 9) return 'Pagi';
    if (hour >= 17 && hour <= 20) return 'Malam';
    return 'Siang';
  }

  Future<void> _fetchRecap() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final rawId = prefs.get('user_id') ?? prefs.get('userId');
      final userId = int.tryParse(rawId?.toString() ?? '') ?? 0;
      final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);

      final data = await MealAttendanceService.getMonitoringRecap(
        userId: userId,
        date: dateStr,
        mealType: _selectedMeal,
        groupBy: _groupBy,
      );

      if (!mounted) return;
      setState(() {
        _summary = Map<String, dynamic>.from(data['summary'] ?? {});
        _groups = List<dynamic>.from(data['groups'] ?? []);
        _recent = List<dynamic>.from(data['recent'] ?? []);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2023),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      _fetchRecap();
    }
  }

  List<BoxShadow> get _cardShadow => [
    BoxShadow(
      color: _ink.withValues(alpha: 0.045),
      blurRadius: 18,
      offset: const Offset(0, 6),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _ink,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Monitoring Makan',
          style: GoogleFonts.poppins(
            color: _ink,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Pilih tanggal',
            icon: const Icon(Icons.calendar_today_rounded, color: _primary, size: 20),
            onPressed: _pickDate,
          ),
          if (widget.operatorBuilder != null)
            IconButton(
              tooltip: 'Mode input operator',
              icon: const Icon(Icons.edit_note_rounded, color: _primary, size: 24),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: widget.operatorBuilder!),
                );
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchRecap,
        color: _primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMealSelector(),
              const SizedBox(height: 16),
              if (_errorMessage != null)
                _buildErrorCard()
              else if (_isLoading && _summary.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(
                    child: CircularProgressIndicator(color: _primary),
                  ),
                )
              else ...[
                _buildSummaryCard(),
                const SizedBox(height: 20),
                _buildGroupHeader(),
                const SizedBox(height: 12),
                _buildGroupsList(),
                const SizedBox(height: 20),
                _buildRecentSection(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMealSelector() {
    const meals = ['Pagi', 'Siang', 'Malam'];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: _cardShadow,
      ),
      child: Row(
        children: meals.map((meal) {
          final isSelected = _selectedMeal == meal;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                if (isSelected) return;
                setState(() => _selectedMeal = meal);
                _fetchRecap();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? _primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  meal,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? Colors.white : _inkSubtle,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryCard() {
    final int served = int.tryParse('${_summary['total_served'] ?? 0}') ?? 0;
    final int quota = int.tryParse('${_summary['total_quota'] ?? 0}') ?? 0;
    final int remaining =
        int.tryParse('${_summary['remaining_quota'] ?? 0}') ?? 0;
    final double pct =
        double.tryParse('${_summary['percentage'] ?? 0}') ?? 0.0;
    final String dateLabel =
        DateFormat('dd MMM yyyy', 'id_ID').format(_selectedDate);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Ringkasan Makan $_selectedMeal',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
              ),
              Text(
                dateLabel,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  color: _inkSubtle,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$served',
                style: GoogleFonts.poppins(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: _primary,
                  height: 1.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  'dari $quota santri',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: _inkSubtle,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${pct.toStringAsFixed(1)}%',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: pct >= 90 ? _success : _primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: quota > 0 ? (served / quota).clamp(0.0, 1.0) : 0.0,
              minHeight: 8,
              backgroundColor: _divider,
              valueColor: AlwaysStoppedAnimation<Color>(
                pct >= 90 ? _success : _primary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildMiniStat('Sudah Makan', '$served', _success),
              ),
              Container(width: 1, height: 28, color: _divider),
              Expanded(
                child: _buildMiniStat('Belum Makan', '$remaining', _warning),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            color: _inkSubtle,
          ),
        ),
      ],
    );
  }

  Widget _buildGroupHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          _groupBy == 'kamar' ? 'Rekap per Kamar' : 'Rekap per Kelas',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            boxShadow: _cardShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _groupChip('Kelas', 'kelas'),
              _groupChip('Kamar', 'kamar'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _groupChip(String label, String value) {
    final active = _groupBy == value;
    return GestureDetector(
      onTap: () {
        if (active) return;
        setState(() => _groupBy = value);
        _fetchRecap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: active ? _primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? _primary : _inkSubtle,
          ),
        ),
      ),
    );
  }

  Widget _buildGroupsList() {
    if (_groups.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: _cardShadow,
        ),
        child: Center(
          child: Text(
            'Belum ada data ${_groupBy == 'kamar' ? 'kamar' : 'kelas'}',
            style: GoogleFonts.poppins(color: _inkSubtle, fontSize: 12.5),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _cardShadow,
      ),
      child: Column(
        children: List.generate(_groups.length, (i) {
          final g = _groups[i];
          final int served = int.tryParse('${g['total_served'] ?? 0}') ?? 0;
          final int quota = int.tryParse('${g['total_quota'] ?? 0}') ?? 0;
          final double pct = double.tryParse('${g['percentage'] ?? 0}') ?? 0.0;
          final bool done = quota > 0 && served >= quota;

          return Column(
            children: [
              if (i > 0) const Divider(color: _divider, height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            g['name']?.toString() ?? '-',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _ink,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$served / $quota',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: done ? _success : _primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            g['subtitle']?.toString() ?? '-',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: _inkSubtle,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${pct.toStringAsFixed(0)}%',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: _inkLight,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: quota > 0 ? (served / quota).clamp(0.0, 1.0) : 0.0,
                        minHeight: 6,
                        backgroundColor: _divider,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          done ? _success : _primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildRecentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Input Terbaru',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
        const SizedBox(height: 12),
        if (_recent.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: _cardShadow,
            ),
            child: Center(
              child: Text(
                'Belum ada input makan pada sesi ini',
                style: GoogleFonts.poppins(color: _inkSubtle, fontSize: 12.5),
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: _cardShadow,
            ),
            child: Column(
              children: List.generate(_recent.length, (i) {
                final item = _recent[i];
                final timeStr = item['check_time']?.toString() ?? '-';
                return Column(
                  children: [
                    if (i > 0) const Divider(color: _divider, height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: _successSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: _success,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item['student_name']?.toString() ?? '-',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: _ink,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  item['kelas']?.toString() ?? '-',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: _inkSubtle,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            timeStr.isNotEmpty ? timeStr : '-',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _inkMuted,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
      ],
    );
  }

  Widget _buildErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _cardShadow,
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 42, color: _inkLight),
          const SizedBox(height: 12),
          Text(
            _errorMessage ?? 'Gagal memuat data',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(color: _inkSubtle, fontSize: 13),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _fetchRecap,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba Lagi'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
