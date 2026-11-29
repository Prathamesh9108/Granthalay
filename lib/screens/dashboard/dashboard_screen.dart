import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/routing/app_routes.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/dashboard_stats.dart';
import '../../repositories/borrowing_repository.dart';
import '../../repositories/book_repository.dart';
import '../../widgets/statistic_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/custom_card.dart';

class DashboardScreen extends StatefulWidget {
  final BorrowingRepository borrowingRepository;
  final BookRepository bookRepository;
  final VoidCallback? onOpenDrawer;

  const DashboardScreen({
    super.key,
    required this.borrowingRepository,
    required this.bookRepository,
    this.onOpenDrawer,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DashboardStats _stats = DashboardStats.empty();
  bool _isStatsLoading = false;
  bool _reloadPending = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadStats();
      if (widget.bookRepository.books.isEmpty) {
        widget.bookRepository.getBooks();
      }
      if (widget.borrowingRepository.records.isEmpty) {
        widget.borrowingRepository.getAllRecords();
      }
    });
    // Listen to changes in borrowing and books repositories
    (widget.borrowingRepository as Listenable).addListener(_loadStats);
    (widget.bookRepository as Listenable).addListener(_loadStats);
  }

  @override
  void dispose() {
    (widget.borrowingRepository as Listenable).removeListener(_loadStats);
    (widget.bookRepository as Listenable).removeListener(_loadStats);
    super.dispose();
  }

  Future<void> _loadStats() async {
    if (!mounted) return;
    if (_isStatsLoading) {
      _reloadPending = true;
      return;
    }
    _isStatsLoading = true;
    try {
      final stats = await widget.borrowingRepository.getDashboardStats();
      if (mounted) {
        setState(() {
          _stats = stats;
        });
      }
    } finally {
      _isStatsLoading = false;
      if (_reloadPending && mounted) {
        _reloadPending = false;
        _loadStats();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final isMarathi = locale.languageCode == 'mr';
    final recentRecords = widget.borrowingRepository.records.take(5).toList();
    final localOverdueCount = widget.borrowingRepository.records.where((r) => r.isCurrentlyOverdue).length;
    final displayOverdue = _stats.overdueBooks > localOverdueCount ? _stats.overdueBooks : localOverdueCount;
    final localReturnedCount = widget.borrowingRepository.records.where((r) => r.isReturned).length;
    final displayReturned = _stats.totalReturned > localReturnedCount ? _stats.totalReturned : localReturnedCount;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          l10n.dashboardTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: widget.onOpenDrawer ?? () => Scaffold.of(context).openDrawer(),
        ),
        actions: [
          IconButton(
            tooltip: l10n.quickSearchPerson,
            icon: const Icon(Icons.person_search_rounded, color: AppColors.primary),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.searchPerson),
          ),
          IconButton(
            tooltip: l10n.quickReports,
            icon: const Icon(Icons.insights_rounded, color: AppColors.primary),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.reports),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await widget.bookRepository.getBooks();
          await widget.borrowingRepository.getAllRecords();
          await _loadStats();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Granthalay Name Banner
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFA2640A), Color(0xFF784107)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF784107).withOpacity(0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        AppConstants.appLogo,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        isMarathi
                            ? AppConstants.fullLibraryNameMr
                            : AppConstants.fullLibraryNameEn,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Summary Cards Grid (Total Books, Available Copies, Issued Books, Total Members, Overdue Books)
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 500;
                  final crossAxisCount = isWide ? 3 : 2;
                  final childAspectRatio = isWide ? 1.35 : 1.15;

                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: childAspectRatio,
                    children: [
                      StatisticCard(
                        title: l10n.totalBooks,
                        value: _stats.totalBooks.toString(),
                        icon: Icons.menu_book_rounded,
                        color: AppColors.primary,
                        onTap: () => Navigator.pushNamed(context, AppRoutes.booksList),
                      ),
                      StatisticCard(
                        title: l10n.availableCopies,
                        value: _stats.availableCopies.toString(),
                        icon: Icons.check_circle_rounded,
                        color: AppColors.primaryLight,
                        onTap: () => Navigator.pushNamed(context, AppRoutes.booksList),
                      ),
                      StatisticCard(
                        title: l10n.issuedBooks,
                        value: _stats.issuedBooks.toString(),
                        icon: Icons.outbox_rounded,
                        color: AppColors.info,
                        onTap: () => Navigator.pushNamed(context, AppRoutes.currentlyIssued),
                      ),
                      StatisticCard(
                        title: l10n.totalMembers,
                        value: _stats.totalMembers.toString(),
                        icon: Icons.group_rounded,
                        color: AppColors.secondary,
                        onTap: () => Navigator.pushNamed(context, AppRoutes.membersList),
                      ),
                      StatisticCard(
                        title: l10n.overdueBooks,
                        value: displayOverdue.toString(),
                        icon: Icons.warning_amber_rounded,
                        color: AppColors.error,
                        backgroundColor: AppColors.errorBg,
                        onTap: () => Navigator.pushNamed(context, AppRoutes.overdueBooks),
                      ),
                      StatisticCard(
                        title: l10n.reportTotalReturns,
                        value: displayReturned.toString(),
                        icon: Icons.assignment_turned_in_rounded,
                        color: const Color(0xFF6366F1),
                        onTap: () => Navigator.pushNamed(context, AppRoutes.returnedBooks),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),

              // Quick Actions Section
              Text(
                l10n.quickActions,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _QuickActionButton(
                      icon: Icons.library_add_rounded,
                      label: l10n.quickAddBook,
                      color: AppColors.primary,
                      onTap: () => Navigator.pushNamed(context, AppRoutes.addEditBook),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickActionButton(
                      icon: Icons.outbox_rounded,
                      label: l10n.quickIssueBook,
                      color: AppColors.info,
                      onTap: () => Navigator.pushNamed(context, AppRoutes.issueBook),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _QuickActionButton(
                      icon: Icons.move_to_inbox_rounded,
                      label: l10n.quickReturnBook,
                      color: AppColors.accentGreen,
                      onTap: () => Navigator.pushNamed(context, AppRoutes.returnBook),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickActionButton(
                      icon: Icons.person_search_rounded,
                      label: l10n.quickSearchPerson,
                      color: AppColors.secondary,
                      onTap: () => Navigator.pushNamed(context, AppRoutes.searchPerson),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _QuickActionButton(
                      icon: Icons.upload_file_rounded,
                      label: locale.languageCode == 'mr' ? 'मोठ्या प्रमाणात आयात' : 'Bulk Import (CSV/Excel)',
                      color: const Color(0xFF0284C7),
                      onTap: () => Navigator.pushNamed(context, AppRoutes.bulkImport),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickActionButton(
                      icon: Icons.person_add_rounded,
                      label: locale.languageCode == 'mr' ? 'नवीन सदस्य' : 'Add Member',
                      color: const Color(0xFF8B5CF6),
                      onTap: () => Navigator.pushNamed(context, AppRoutes.addEditMember),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              // Recent Transactions Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      l10n.recentTransactions,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pushNamed(context, AppRoutes.currentlyIssued),
                    child: Text(l10n.viewAll),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Recent Transactions List
              if (recentRecords.isEmpty)
                CustomCard(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        l10n.noRecentTransactions,
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: recentRecords.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final record = recentRecords[index];
                    return CustomCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () {
                        // Open person search or borrowing history for this member
                        Navigator.pushNamed(
                          context,
                          AppRoutes.borrowingHistory,
                          arguments: {
                            'memberId': record.memberId,
                            'memberName': record.displayMemberName(locale),
                            'memberCode': record.memberCode,
                          },
                        );
                      },
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: record.isReturned
                                  ? AppColors.successBg
                                  : record.isCurrentlyOverdue
                                      ? AppColors.errorBg
                                      : AppColors.infoBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              record.isReturned
                                  ? Icons.check_circle_outline
                                  : record.isCurrentlyOverdue
                                      ? Icons.warning_amber_rounded
                                      : Icons.outbox_rounded,
                              size: 20,
                              color: record.isReturned
                                  ? AppColors.accentGreen
                                  : record.isCurrentlyOverdue
                                      ? AppColors.error
                                      : AppColors.info,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  record.displayBookTitle(locale),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${record.displayMemberName(locale)} (${record.memberCode})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              StatusBadge.borrowStatus(
                                borrowStatus: record.actualStatus,
                                compact: true,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${record.dueDate.day}/${record.dueDate.month}/${record.dueDate.year}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  State<_QuickActionButton> createState() => _QuickActionButtonState();
}

class _QuickActionButtonState extends State<_QuickActionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeInOut,
        transform: Matrix4.translationValues(0, _isHovered ? -2.0 : 0.0, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _isHovered ? widget.color.withOpacity(0.35) : AppColors.border,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered ? Colors.black.withOpacity(0.06) : const Color(0x06000000),
              blurRadius: _isHovered ? 10 : 6,
              offset: Offset(0, _isHovered ? 3 : 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: widget.color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(widget.icon, size: 20, color: widget.color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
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
}
