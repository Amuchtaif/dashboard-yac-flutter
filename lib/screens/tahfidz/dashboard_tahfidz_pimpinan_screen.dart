import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/tahfidz_dashboard_provider.dart';
import '../../services/permission_service.dart';
import 'detail_halaqah_pimpinan_screen.dart';
import 'profil_santri_screen.dart';

class _YacColors {
  static const Color primary = Color(0xFF1F3C88);
  static const Color primarySoft = Color(0xFFEEF2FF);
  static const Color accentBlue = Color(0xFF2563EB);
  static const Color background = Color(0xFFF6F9FC);
  static const Color surface = Colors.white;
  static const Color ink = Color(0xFF0F172A);
  static const Color inkMuted = Color(0xFF475569);
  static const Color inkSubtle = Color(0xFF64748B);
  static const Color inkLight = Color(0xFF94A3B8);
  static const Color divider = Color(0xFFF1F5F9);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFEF2F2);
  static const Color dangerInk = Color(0xFF991B1B);
  static const Color success = Color(0xFF059669);
  static const Color successSoft = Color(0xFFECFDF5);
  static const Color warning = Color(0xFFD97706);
  static const Color warningSoft = Color(0xFFFFFBEB);
  static const Color orange = Color(0xFFEA580C);
  static const Color orangeSoft = Color(0xFFFFF7ED);

  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: const Color(0xFF0F172A).withValues(alpha: 0.045),
      blurRadius: 18,
      offset: const Offset(0, 6),
    ),
  ];

  static List<BoxShadow> get softShadow => [
    BoxShadow(
      color: const Color(0xFF0F172A).withValues(alpha: 0.035),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ];
}

class TahfidzDashboardScreen extends StatefulWidget {
  const TahfidzDashboardScreen({super.key});

  @override
  State<TahfidzDashboardScreen> createState() => _TahfidzDashboardScreenState();
}

class _TahfidzDashboardScreenState extends State<TahfidzDashboardScreen> {
  int _userId = 0;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadUserAndFetch();

    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (timer) {
      if (mounted && _userId > 0) {
        context.read<TahfidzDashboardProvider>().fetchDashboardData(_userId);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadUserAndFetch() async {
    final prefs = await SharedPreferences.getInstance();
    _userId = prefs.getInt('user_id') ?? prefs.getInt('userId') ?? 0;
    if (mounted && _userId > 0) {
      context.read<TahfidzDashboardProvider>().fetchDashboardData(_userId);
    }
  }

  bool _hasActiveFilters(TahfidzDashboardProvider provider) {
    return (provider.filters['unit'] ?? '').toString().isNotEmpty ||
        (provider.filters['kelas'] ?? '').toString().isNotEmpty ||
        (provider.filters['halaqah_id'] ?? '').toString().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TahfidzDashboardProvider>();
    final hasFilter = _hasActiveFilters(provider);

    return Scaffold(
      backgroundColor: _YacColors.background,
      appBar: AppBar(
        backgroundColor: _YacColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Semantics(
          button: true,
          label: 'Kembali',
          child: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: _YacColors.ink,
              size: 20,
            ),
            tooltip: 'Kembali',
            onPressed: () => Navigator.pop(context),
          ),
        ),
        title: Text(
          'Monitoring Tahfidz',
          style: GoogleFonts.poppins(
            color: _YacColors.ink,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
        actions: [
          Semantics(
            button: true,
            label: 'Filter Tahfidz',
            child: Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.tune_rounded,
                    color: _YacColors.primary,
                  ),
                  tooltip: 'Filter Tahfidz',
                  onPressed: () => _showFilterBottomSheet(context),
                ),
                if (hasFilter)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: _YacColors.danger,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDashboardData(_userId),
        color: _YacColors.primary,
        child:
            provider.errorMessage != null && provider.summary.isEmpty
                ? _buildErrorState(provider.errorMessage!)
                : provider.isLoading && provider.summary.isEmpty
                ? _buildLoadingSkeleton()
                : SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (provider.errorMessage != null) ...[
                        _buildInlineErrorBanner(provider.errorMessage!),
                        const SizedBox(height: 14),
                      ],
                      if (hasFilter) ...[
                        _buildActiveFilterChips(provider),
                        const SizedBox(height: 16),
                      ],
                      _buildSummarySection(provider),
                      const SizedBox(height: 20),
                      _buildQuickNavigation(provider),
                      if (provider.attentionList.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        _buildAttentionSection(provider),
                      ],
                      if (provider.attendance.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        _buildAttendanceSection(provider),
                      ],
                      if (provider.distribution.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        _buildDistributionSection(provider),
                      ],
                      if (provider.rankings.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        _buildRankingSection(provider),
                      ],
                    ],
                  ),
                ),
      ),
    );
  }

  Widget _buildActiveFilterChips(TahfidzDashboardProvider provider) {
    final unit = (provider.filters['unit'] ?? '').toString();
    final kelas = (provider.filters['kelas'] ?? '').toString();
    final halaqahName = (provider.filters['halaqah_name'] ?? '').toString();

    Widget chip(String label, VoidCallback onRemove) {
      return Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        decoration: BoxDecoration(
          color: _YacColors.primarySoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _YacColors.primary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onRemove,
              child: const Icon(
                Icons.close_rounded,
                size: 14,
                color: _YacColors.primary,
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (unit.isNotEmpty)
          chip(unit, () => provider.updateFilter('unit', '', _userId)),
        if (kelas.isNotEmpty)
          chip(kelas, () => provider.updateFilter('kelas', '', _userId)),
        if (halaqahName.isNotEmpty)
          chip(
            halaqahName,
            () => provider.updateFilter('halaqah_id', '', _userId),
          ),
        TextButton(
          onPressed: () => provider.clearFilters(_userId),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          child: Text(
            'Reset',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: _YacColors.danger,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummarySection(TahfidzDashboardProvider provider) {
    final data = provider.summary;
    if (data.isEmpty) return const SizedBox();

    final int belumSetorCount =
        int.tryParse(data['santri_belum_setor']?.toString() ?? '0') ?? 0;
    final bool hasWarning = belumSetorCount > 0;
    final String dateStr = (provider.filters['date'] ?? '').toString();

    return Column(
      children: [
        // Primary Daily KPI Card (Belum Setor)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _YacColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: _YacColors.cardShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color:
                      hasWarning
                          ? _YacColors.dangerSoft
                          : _YacColors.successSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  hasWarning
                      ? Icons.assignment_late_rounded
                      : Icons.check_circle_rounded,
                  color: hasWarning ? _YacColors.danger : _YacColors.success,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Belum Setor',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: _YacColors.inkSubtle,
                      ),
                    ),
                    if (dateStr.isNotEmpty)
                      Text(
                        dateStr,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: _YacColors.inkLight,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                belumSetorCount.toString(),
                style: GoogleFonts.poppins(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: hasWarning ? _YacColors.dangerInk : _YacColors.success,
                  height: 1.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Setoran Baru & Murojaah Hari Ini
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildMetricCard(
                  label: 'Setoran Baru',
                  value: data['total_setoran_hari_ini']?.toString() ?? '0',
                  icon: Icons.menu_book_rounded,
                  iconColor: _YacColors.orange,
                  iconBg: _YacColors.orangeSoft,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricCard(
                  label: 'Murojaah Hari Ini',
                  value: data['total_murajaah_hari_ini']?.toString() ?? '0',
                  icon: Icons.published_with_changes_rounded,
                  iconColor: _YacColors.success,
                  iconBg: _YacColors.successSoft,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Compact Population Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: _YacColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: _YacColors.softShadow,
          ),
          child: Row(
            children: [
              _buildPopulationItem(
                label: 'Santri',
                value: data['total_santri']?.toString() ?? '0',
                icon: Icons.groups_rounded,
                color: _YacColors.primary,
              ),
              _verticalDivider(),
              _buildPopulationItem(
                label: 'Pengampu',
                value: data['total_pengampu']?.toString() ?? '0',
                icon: Icons.record_voice_over_rounded,
                color: _YacColors.accentBlue,
              ),
              _verticalDivider(),
              _buildPopulationItem(
                label: 'Halaqah',
                value: data['total_halaqah']?.toString() ?? '0',
                icon: Icons.hub_rounded,
                color: const Color(0xFF0284C7),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _verticalDivider() {
    return Container(width: 1, height: 34, color: _YacColors.divider);
  }

  Widget _buildMetricCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _YacColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _YacColors.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: _YacColors.ink,
              height: 1.05,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _YacColors.inkSubtle,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildPopulationItem({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _YacColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: _YacColors.inkSubtle,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildQuickNavigation(TahfidzDashboardProvider provider) {
    return Row(
      children: [
        Expanded(
          child: _buildShortcutTile(
            label: 'Cari Santri',
            icon: Icons.person_search_rounded,
            color: _YacColors.primary,
            bgColor: _YacColors.primarySoft,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _SantriSearchScreen(userId: _userId),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildShortcutTile(
            label: 'Halaqah',
            icon: Icons.groups_2_rounded,
            color: _YacColors.accentBlue,
            bgColor: const Color(0xFFEFF6FF),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _HalaqahListScreen(userId: _userId),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildShortcutTile(
            label: 'Log Live',
            icon: Icons.history_rounded,
            color: const Color(0xFF0284C7),
            bgColor: const Color(0xFFE0F2FE),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _LiveLogScreen(userId: _userId),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildShortcutTile({
    required String label,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: _YacColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: _YacColors.softShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _YacColors.ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttentionSection(TahfidzDashboardProvider provider) {
    final list = provider.attentionList;
    if (list.isEmpty) return const SizedBox();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _YacColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _YacColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _YacColors.dangerSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.priority_high_rounded,
                  color: _YacColors.danger,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Santri Perlu Perhatian',
                  style: GoogleFonts.poppins(
                    color: _YacColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (list.length > 3)
                Text(
                  '3 dari ${list.length}',
                  style: GoogleFonts.poppins(
                    color: _YacColors.danger,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < (list.length > 3 ? 3 : list.length); i++) ...[
            if (i > 0) const Divider(color: _YacColors.divider, height: 1),
            _buildAttentionRow(list[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildAttentionRow(dynamic student) {
    final daysText =
        student['days_since_last_setor']?.toString().contains('Belum') == true
            ? 'Belum setor'
            : '${student['days_since_last_setor'] ?? '-'} hari';

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (_) => StudentDetailProfileScreen(
                  studentId: student['id'],
                  studentData: student,
                ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    student['full_name']?.toString() ?? 'Santri',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _YacColors.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${student['halaqah_name'] ?? '-'} • ${student['kelas'] ?? '-'}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: _YacColors.inkSubtle,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _YacColors.dangerSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                daysText,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: _YacColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceSection(TahfidzDashboardProvider provider) {
    final att = provider.attendance;
    final santri = att['santri'] ?? {};
    final pengampu = att['pengampu'] ?? {};

    final int santriTotal = [
      santri['Hadir'],
      santri['Izin'],
      santri['Sakit'],
      santri['Alfa'],
    ].fold(0, (sum, v) => sum + (int.tryParse(v?.toString() ?? '0') ?? 0));

    final int pengampuTotal = [
      pengampu['Hadir'],
      pengampu['Izin'],
      pengampu['Sakit'],
      pengampu['Tidak Hadir'],
      pengampu['Belum Absen'],
    ].fold(0, (sum, v) => sum + (int.tryParse(v?.toString() ?? '0') ?? 0));

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _YacColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _YacColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _YacColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.fact_check_rounded,
                  color: _YacColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Kehadiran Hari Ini',
                style: GoogleFonts.poppins(
                  color: _YacColors.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildAttendanceHeader('Santri', santriTotal),
          const SizedBox(height: 10),
          _buildAttendanceRow([
            {
              'label': 'Hadir',
              'val': santri['Hadir'] ?? 0,
              'color': const Color(0xFF10B981),
            },
            {
              'label': 'Izin',
              'val': santri['Izin'] ?? 0,
              'color': const Color(0xFF3B82F6),
            },
            {
              'label': 'Sakit',
              'val': santri['Sakit'] ?? 0,
              'color': const Color(0xFFF59E0B),
            },
            {
              'label': 'Alfa',
              'val': santri['Alfa'] ?? 0,
              'color': const Color(0xFFEF4444),
            },
          ]),
          const SizedBox(height: 18),
          const Divider(color: _YacColors.divider, height: 1),
          const SizedBox(height: 16),
          _buildAttendanceHeader('Pengampu', pengampuTotal),
          const SizedBox(height: 10),
          _buildAttendanceRow([
            {
              'label': 'Hadir',
              'val': pengampu['Hadir'] ?? 0,
              'color': const Color(0xFF10B981),
            },
            {
              'label': 'Izin',
              'val': pengampu['Izin'] ?? 0,
              'color': const Color(0xFF3B82F6),
            },
            {
              'label': 'Sakit',
              'val': pengampu['Sakit'] ?? 0,
              'color': const Color(0xFFF59E0B),
            },
            {
              'label': 'Tidak Hadir',
              'val': pengampu['Tidak Hadir'] ?? 0,
              'color': const Color(0xFFEF4444),
            },
            {
              'label': 'Belum Absen',
              'val': pengampu['Belum Absen'] ?? 0,
              'color': const Color(0xFF94A3B8),
            },
          ]),
        ],
      ),
    );
  }

  Widget _buildAttendanceHeader(String title, int total) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            color: _YacColors.inkMuted,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          '$total total',
          style: GoogleFonts.poppins(
            color: _YacColors.inkSubtle,
            fontSize: 11,
            fontWeight: FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildAttendanceRow(List<Map<String, dynamic>> items) {
    final parsedItems =
        items.map((item) {
          final int val = int.tryParse(item['val']?.toString() ?? '0') ?? 0;
          return {...item, 'parsedVal': val};
        }).toList();
    final int total = parsedItems.fold(
      0,
      (sum, i) => sum + (i['parsedVal'] as int),
    );

    if (total == 0) {
      return Text(
        'Belum ada absensi hari ini',
        style: GoogleFonts.poppins(
          fontSize: 12,
          color: _YacColors.inkLight,
          fontWeight: FontWeight.w500,
        ),
      );
    }

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 10,
            color: _YacColors.divider,
            child: Row(
              children:
                  parsedItems.map((item) {
                    final int val = item['parsedVal'] as int;
                    if (val <= 0) return const SizedBox();
                    return Expanded(
                      flex: val,
                      child: Container(color: item['color'] as Color),
                    );
                  }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children:
              parsedItems.map((item) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: item['color'] as Color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      "${item['label']}: ${item['parsedVal']}",
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: _YacColors.inkSubtle,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                );
              }).toList(),
        ),
      ],
    );
  }

  Widget _buildDistributionSection(TahfidzDashboardProvider provider) {
    final dist = provider.distribution;
    final num totalDist = dist.values.fold<num>(
      0,
      (sum, v) => sum + (v is num ? v : num.tryParse(v.toString()) ?? 0),
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _YacColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _YacColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: _YacColors.accentBlue,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Distribusi Juz Santri',
                style: GoogleFonts.poppins(
                  color: _YacColors.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...dist.entries.map((entry) {
            final num count =
                entry.value is num
                    ? entry.value as num
                    : num.tryParse(entry.value.toString()) ?? 0;
            final double ratio =
                totalDist > 0 ? (count / totalDist).clamp(0.0, 1.0) : 0.0;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 82,
                    child: Text(
                      entry.key.toString(),
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: _YacColors.inkSubtle,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: ratio,
                        color: _YacColors.primary,
                        backgroundColor: _YacColors.divider,
                        minHeight: 8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 64,
                    child: Text(
                      '$count santri',
                      textAlign: TextAlign.right,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _YacColors.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRankingSection(TahfidzDashboardProvider provider) {
    final rankings = provider.rankings;
    final int count = rankings.length > 5 ? 5 : rankings.length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _YacColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _YacColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _YacColors.warningSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  color: _YacColors.warning,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '5 Besar Capaian Halaqah',
                style: GoogleFonts.poppins(
                  color: _YacColors.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int index = 0; index < count; index++) ...[
            if (index > 0) const Divider(color: _YacColors.divider, height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color:
                          index == 0
                              ? _YacColors.primary
                              : _YacColors.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${index + 1}',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: index == 0 ? Colors.white : _YacColors.primary,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rankings[index]['name']?.toString() ?? '-',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _YacColors.ink,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          rankings[index]['subtitle']?.toString() ?? '-',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: _YacColors.inkSubtle,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    rankings[index]['value']?.toString() ?? '0',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _YacColors.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showFilterBottomSheet(BuildContext context) {
    final provider = context.read<TahfidzDashboardProvider>();
    final allowedUnits = PermissionService().allowedTahfidzUnits;
    final List<String> availableUnits =
        allowedUnits.isNotEmpty
            ? ['Semua', ...allowedUnits]
            : [
              'Semua',
              'SDIT',
              'MTS',
              'MA',
              'MAHAD ALY',
              'TKIT',
              'PLAY GROUP',
              'TPA',
              'IDAD LUGOH',
            ];

    String selectedUnit = (provider.filters['unit'] ?? '').toString();
    String selectedKelas = (provider.filters['kelas'] ?? '').toString();
    String selectedHalaqahId =
        (provider.filters['halaqah_id'] ?? '').toString();
    String selectedHalaqahName =
        (provider.filters['halaqah_name'] ?? '').toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _YacColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Filter Tahfidz',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _YacColors.ink,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetCtx),
                          tooltip: 'Tutup',
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: _YacColors.inkSubtle,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Unit Sekolah',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _YacColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          availableUnits.map((u) {
                            final val = (u == 'Semua') ? '' : u;
                            final isSelected = selectedUnit == val;
                            return ChoiceChip(
                              label: Text(
                                u,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight:
                                      isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                  color:
                                      isSelected
                                          ? Colors.white
                                          : _YacColors.inkMuted,
                                ),
                              ),
                              selected: isSelected,
                              selectedColor: _YacColors.primary,
                              backgroundColor: _YacColors.divider,
                              side: BorderSide.none,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              showCheckmark: false,
                              onSelected: (selected) {
                                setModalState(() {
                                  selectedUnit = selected ? val : '';
                                  selectedKelas = '';
                                  selectedHalaqahId = '';
                                  selectedHalaqahName = '';
                                });
                              },
                            );
                          }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildSheetPickerTile(
                            label: 'Kelas',
                            value:
                                selectedKelas.isEmpty ? 'Semua' : selectedKelas,
                            enabled: selectedUnit.isNotEmpty,
                            onTap: () async {
                              if (selectedUnit.isEmpty) return;
                              final classes = await provider.fetchDrillDown(
                                _userId,
                                'class',
                                parentId: selectedUnit,
                              );
                              if (!sheetCtx.mounted) return;
                              final picked = await _pickOptionSheet(
                                sheetCtx,
                                'Pilih Kelas',
                                classes,
                              );
                              if (picked != null) {
                                setModalState(() {
                                  selectedKelas =
                                      picked['id']?.toString() ?? '';
                                  selectedHalaqahId = '';
                                  selectedHalaqahName = '';
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildSheetPickerTile(
                            label: 'Halaqah',
                            value:
                                selectedHalaqahName.isEmpty
                                    ? 'Semua'
                                    : selectedHalaqahName,
                            enabled: selectedKelas.isNotEmpty,
                            onTap: () async {
                              if (selectedKelas.isEmpty) return;
                              final halaqahs = await provider.fetchDrillDown(
                                _userId,
                                'halaqah',
                                parentId: selectedKelas,
                              );
                              if (!sheetCtx.mounted) return;
                              final picked = await _pickOptionSheet(
                                sheetCtx,
                                'Pilih Halaqah',
                                halaqahs,
                              );
                              if (picked != null) {
                                setModalState(() {
                                  selectedHalaqahId =
                                      picked['id']?.toString() ?? '';
                                  selectedHalaqahName =
                                      picked['name']?.toString() ?? '';
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              provider.clearFilters(_userId);
                              Navigator.pop(sheetCtx);
                            },
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: Color(0xFFE2E8F0),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              'Reset Filter',
                              style: GoogleFonts.poppins(
                                color: _YacColors.danger,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              if (selectedUnit !=
                                  (provider.filters['unit'] ?? '').toString()) {
                                provider.updateFilter(
                                  'unit',
                                  selectedUnit,
                                  _userId,
                                );
                              }
                              if (selectedKelas.isNotEmpty) {
                                provider.updateFilter(
                                  'kelas',
                                  selectedKelas,
                                  _userId,
                                );
                              }
                              if (selectedHalaqahId.isNotEmpty) {
                                provider.updateFilter(
                                  'halaqah_id',
                                  selectedHalaqahId,
                                  _userId,
                                  label: selectedHalaqahName,
                                );
                              }
                              Navigator.pop(sheetCtx);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _YacColors.primary,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              'Terapkan',
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSheetPickerTile({
    required String label,
    required String value,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: enabled ? _YacColors.background : _YacColors.divider,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: _YacColors.inkSubtle,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: enabled ? _YacColors.ink : _YacColors.inkLight,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: enabled ? _YacColors.inkSubtle : _YacColors.inkLight,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<Map<String, dynamic>?> _pickOptionSheet(
    BuildContext context,
    String title,
    List<dynamic> items,
  ) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: _YacColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _YacColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'Data kosong',
                        style: GoogleFonts.poppins(
                          color: _YacColors.inkSubtle,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder:
                          (_, __) =>
                              const Divider(color: _YacColors.divider, height: 1),
                      itemBuilder: (_, index) {
                        final item = Map<String, dynamic>.from(items[index]);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            item['name']?.toString() ?? '-',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: _YacColors.ink,
                            ),
                          ),
                          onTap: () => Navigator.pop(ctx, item),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInlineErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _YacColors.dangerSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded, color: _YacColors.danger, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                color: _YacColors.dangerInk,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              if (_userId > 0) {
                context.read<TahfidzDashboardProvider>().fetchDashboardData(
                  _userId,
                );
              }
            },
            child: Text(
              'Muat Ulang',
              style: GoogleFonts.poppins(
                color: _YacColors.primary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    Widget block({double height = 16, double radius = 20}) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFFE9EFF6),
          borderRadius: BorderRadius.circular(radius),
        ),
      );
    }

    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        children: [
          block(height: 84),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: block(height: 112)),
              const SizedBox(width: 12),
              Expanded(child: block(height: 112)),
            ],
          ),
          const SizedBox(height: 12),
          block(height: 84),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: block(height: 92, radius: 18)),
              const SizedBox(width: 10),
              Expanded(child: block(height: 92, radius: 18)),
              const SizedBox(width: 10),
              Expanded(child: block(height: 92, radius: 18)),
            ],
          ),
          const SizedBox(height: 20),
          block(height: 180),
        ],
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: _YacColors.inkLight,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: GoogleFonts.poppins(
                color: _YacColors.inkSubtle,
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                if (_userId > 0) {
                  context.read<TahfidzDashboardProvider>().fetchDashboardData(
                    _userId,
                  );
                } else {
                  _loadUserAndFetch();
                }
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _YacColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SUB-SCREEN 1: Cari Santri (Search-First)
// =============================================================================
class _SantriSearchScreen extends StatefulWidget {
  final int userId;
  const _SantriSearchScreen({required this.userId});

  @override
  State<_SantriSearchScreen> createState() => _SantriSearchScreenState();
}

class _SantriSearchScreenState extends State<_SantriSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  Future<List<dynamic>>? _future;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _query = '';
        _future = null;
      });
      return;
    }
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted || widget.userId <= 0) return;
      setState(() {
        _query = trimmed;
        _future = context.read<TahfidzDashboardProvider>().fetchMonitoringList(
          widget.userId,
          'santri',
          search: trimmed,
        );
      });
    });
  }

  void _retry() {
    if (_query.isEmpty || widget.userId <= 0) return;
    setState(() {
      _future = context.read<TahfidzDashboardProvider>().fetchMonitoringList(
        widget.userId,
        'santri',
        search: _query,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _YacColors.background,
      appBar: AppBar(
        backgroundColor: _YacColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _YacColors.ink,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Cari Santri',
          style: GoogleFonts.poppins(
            color: _YacColors.ink,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: _YacColors.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: _YacColors.softShadow,
              ),
              child: TextField(
                controller: _controller,
                autofocus: true,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  color: _YacColors.ink,
                ),
                decoration: InputDecoration(
                  hintText: 'Ketik nama santri',
                  hintStyle: GoogleFonts.poppins(
                    fontSize: 13.5,
                    color: _YacColors.inkLight,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: _YacColors.primary,
                    size: 20,
                  ),
                  suffixIcon:
                      _controller.text.isNotEmpty
                          ? IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: _YacColors.inkSubtle,
                              size: 18,
                            ),
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _controller.clear();
                              _onChanged('');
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
            const SizedBox(height: 16),
            Expanded(
              child:
                  _query.isEmpty
                      ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: _YacColors.primarySoft,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Icon(
                                Icons.person_search_rounded,
                                size: 28,
                                color: _YacColors.primary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Ketik nama santri untuk mencari',
                              style: GoogleFonts.poppins(
                                color: _YacColors.inkSubtle,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      )
                      : FutureBuilder<List<dynamic>>(
                        future: _future,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(
                                color: _YacColors.primary,
                              ),
                            );
                          }
                          if (snapshot.hasError) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Gagal mencari santri',
                                    style: GoogleFonts.poppins(
                                      color: _YacColors.inkSubtle,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    onPressed: _retry,
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Coba Lagi'),
                                  ),
                                ],
                              ),
                            );
                          }
                          final list = snapshot.data ?? [];
                          if (list.isEmpty) {
                            return Center(
                              child: Text(
                                'Santri tidak ditemukan',
                                style: GoogleFonts.poppins(
                                  color: _YacColors.inkSubtle,
                                  fontSize: 13,
                                ),
                              ),
                            );
                          }
                          return ListView.builder(
                            itemCount: list.length,
                            itemBuilder: (context, index) {
                              final st = list[index];
                              final rawName =
                                  (st['full_name'] ?? 'Santri')
                                      .toString()
                                      .trim();
                              final studentName =
                                  rawName.isNotEmpty ? rawName : 'Santri';
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  color: _YacColors.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: _YacColors.softShadow,
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  leading: CircleAvatar(
                                    radius: 20,
                                    backgroundColor: _YacColors.primarySoft,
                                    child: Text(
                                      studentName[0].toUpperCase(),
                                      style: GoogleFonts.poppins(
                                        color: _YacColors.primary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    studentName,
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _YacColors.ink,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    '${st['kelas'] ?? '-'} • ${st['halaqah_name'] ?? '-'}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      color: _YacColors.inkSubtle,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${st['total_juz'] ?? 0} Juz',
                                        style: GoogleFonts.poppins(
                                          color: _YacColors.primary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: _YacColors.inkLight,
                                      ),
                                    ],
                                  ),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (_) => StudentDetailProfileScreen(
                                              studentId: st['id'],
                                              studentData: st,
                                            ),
                                      ),
                                    );
                                  },
                                ),
                              );
                            },
                          );
                        },
                      ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// SUB-SCREEN 2: Daftar Halaqah
// =============================================================================
class _HalaqahListScreen extends StatefulWidget {
  final int userId;
  const _HalaqahListScreen({required this.userId});

  @override
  State<_HalaqahListScreen> createState() => _HalaqahListScreenState();
}

class _HalaqahListScreenState extends State<_HalaqahListScreen> {
  Future<List<dynamic>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    if (widget.userId <= 0) return;
    setState(() {
      _future = context.read<TahfidzDashboardProvider>().fetchMonitoringList(
        widget.userId,
        'halaqah',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _YacColors.background,
      appBar: AppBar(
        backgroundColor: _YacColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _YacColors.ink,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Daftar Halaqah',
          style: GoogleFonts.poppins(
            color: _YacColors.ink,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: () async => _load(),
        color: _YacColors.primary,
        child: FutureBuilder<List<dynamic>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: _YacColors.primary),
              );
            }
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Gagal memuat data halaqah',
                      style: GoogleFonts.poppins(color: _YacColors.inkSubtle),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              );
            }
            final list = snapshot.data ?? [];
            if (list.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 120),
                  Center(
                    child: Text(
                      'Tidak ada data halaqah',
                      style: GoogleFonts.poppins(color: _YacColors.inkSubtle),
                    ),
                  ),
                ],
              );
            }
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: list.length,
              itemBuilder: (context, index) {
                final h = list[index];
                final groupName = h['group_name']?.toString() ?? 'Halaqah';
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: _YacColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: _YacColors.softShadow,
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.groups_2_rounded,
                        color: _YacColors.accentBlue,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      groupName,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _YacColors.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${h['teacher_name'] ?? '-'} • ${h['member_count'] ?? 0} santri',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: _YacColors.inkSubtle,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: _YacColors.inkLight,
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => DetailHalaqahPimpinanScreen(
                                halaqahId: h['id'],
                              ),
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// =============================================================================
// SUB-SCREEN 3: Log Aktivitas Live
// =============================================================================
class _LiveLogScreen extends StatelessWidget {
  final int userId;
  const _LiveLogScreen({required this.userId});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TahfidzDashboardProvider>();
    final list = provider.activities;

    return Scaffold(
      backgroundColor: _YacColors.background,
      appBar: AppBar(
        backgroundColor: _YacColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _YacColors.ink,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Log Aktivitas Live',
          style: GoogleFonts.poppins(
            color: _YacColors.ink,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDashboardData(userId),
        color: _YacColors.primary,
        child:
            list.isEmpty
                ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 120),
                    Center(
                      child: Column(
                        children: [
                          const Icon(
                            Icons.history_rounded,
                            size: 40,
                            color: _YacColors.inkLight,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Belum ada aktivitas hari ini',
                            style: GoogleFonts.poppins(
                              color: _YacColors.inkSubtle,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
                : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final act = list[index];
                    final actName = act['activity_name']?.toString() ?? 'Setoran';
                    final studentName =
                        act['student_name']?.toString() ?? 'Santri';
                    final studentClass =
                        act['student_class']?.toString() ?? '';
                    final teacherName =
                        act['teacher_name']?.toString() ?? 'Pengampu';
                    final hafalanDetail = act['hafalan_detail']?.toString();
                    final hafalanMeta = act['hafalan_meta']?.toString();
                    final notes = act['notes']?.toString();

                    Color badgeColor = _YacColors.orange;
                    Color badgeBg = _YacColors.orangeSoft;
                    final actLower = actName.toLowerCase();
                    if (actLower.contains('murojaah')) {
                      badgeColor = _YacColors.accentBlue;
                      badgeBg = const Color(0xFFEFF6FF);
                    } else if (actLower.contains('tasmi') ||
                        actLower.contains('ujian')) {
                      badgeColor = _YacColors.primary;
                      badgeBg = _YacColors.primarySoft;
                    }

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _YacColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: _YacColors.softShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  studentClass.isNotEmpty
                                      ? '$studentName ($studentClass)'
                                      : studentName,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: _YacColors.ink,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                act['date']?.toString() ?? '',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: _YacColors.inkLight,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  actName,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: badgeColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'oleh $teacherName',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: _YacColors.inkSubtle,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (hafalanDetail != null &&
                              hafalanDetail.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: _YacColors.background,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hafalanDetail,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _YacColors.primary,
                                    ),
                                  ),
                                  if (hafalanMeta != null &&
                                      hafalanMeta.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      hafalanMeta,
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: _YacColors.inkSubtle,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                          if (notes != null && notes.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: _YacColors.warningSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                notes,
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: const Color(0xFF92400E),
                                  height: 1.35,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
      ),
    );
  }
}
