import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/app_routes.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/borrow_record.dart';
import '../../repositories/borrowing_repository.dart';
import '../../widgets/search_field.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/custom_card.dart';

class ReturnedBooksScreen extends StatefulWidget {
  final BorrowingRepository borrowingRepository;

  const ReturnedBooksScreen({
    super.key,
    required this.borrowingRepository,
  });

  @override
  State<ReturnedBooksScreen> createState() => _ReturnedBooksScreenState();
}

class _ReturnedBooksScreenState extends State<ReturnedBooksScreen> {
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.borrowingRepository.getAllRecords();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.returnedBooks),
      ),
      body: ListenableBuilder(
        listenable: widget.borrowingRepository as Listenable,
        builder: (context, _) {
          final returnedRecords =
              widget.borrowingRepository.records.where((r) => r.isReturned).toList();
          final q = _searchQuery.trim().toLowerCase();

          final filtered = returnedRecords.where((r) {
            if (q.isEmpty) return true;
            return r.bookTitleMr.toLowerCase().contains(q) ||
                r.bookTitleEn.toLowerCase().contains(q) ||
                r.memberNameMr.toLowerCase().contains(q) ||
                r.memberNameEn.toLowerCase().contains(q) ||
                r.bookCode.toLowerCase().contains(q) ||
                r.memberCode.toLowerCase().contains(q);
          }).toList();

          return Column(
            children: [
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SearchField(
                  hintText: l10n.searchIssuedRecordPlaceholder,
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    await widget.borrowingRepository.getAllRecords();
                  },
                  child: filtered.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            EmptyState(
                              icon: Icons.assignment_turned_in_outlined,
                              title: l10n.noRecentTransactions,
                              subtitle: locale.languageCode == 'mr'
                                  ? 'कोणतेही पुस्तक परत जमा केलेले नाही.'
                                  : 'No returned book records found.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final rec = filtered[i];
                            final retDate = rec.returnDate;

                            return CustomCard(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceVariant,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          rec.bookCode,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      StatusBadge.borrowStatus(
                                        borrowStatus: BorrowStatus.returned,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    rec.displayBookTitle(locale),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  InkWell(
                                    onTap: () {
                                      Navigator.pushNamed(
                                        context,
                                        AppRoutes.borrowingHistory,
                                        arguments: {
                                          'memberId': rec.memberId,
                                          'memberName':
                                              rec.displayMemberName(locale),
                                          'memberCode': rec.memberCode,
                                        },
                                      );
                                    },
                                    child: Row(
                                      children: [
                                        const Icon(Icons.person_rounded,
                                            size: 15,
                                            color: AppColors.textSecondary),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${rec.displayMemberName(locale)} (${rec.memberCode})',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textSecondary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Divider(height: 20),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${l10n.issueDate}: ${rec.issueDate.day}/${rec.issueDate.month}/${rec.issueDate.year}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                          Text(
                                            '${l10n.dueDate}: ${rec.dueDate.day}/${rec.dueDate.month}/${rec.dueDate.year}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (retDate != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppColors.accentGreen
                                                .withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.check_circle_outline,
                                                size: 14,
                                                color: AppColors.accentGreen,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${l10n.returnDate}: ${retDate.day}/${retDate.month}/${retDate.year}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.accentGreen,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
