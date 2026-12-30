import 'package:material_ui/material_ui.dart';

import '../../../app/l10n/l10n_extensions.dart';
import '../../../app/theme/leakguard_theme.dart';
import '../../../core/domain/enums.dart';
import '../../../core/widgets/widgets.dart';
import '../../ledger/presentation/ledger_ui_helpers.dart';

/// Opens a compact Material 3 bottom sheet allowing the user to override the
/// [LedgerCategory] of a previewed bill row. Strictly filters options to match
/// [type] so expense and income categories can never be cross-assigned.
Future<LedgerCategory?> showBillCategoryPickerSheet(
  BuildContext context, {
  required LedgerTransactionType type,
  required LedgerCategory currentCategory,
}) {
  return showModalBottomSheet<LedgerCategory>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(
      maxWidth: LeakGuardBreakpoints.tabletSheetMaxWidth,
    ),
    builder: (sheetContext) {
      return _BillCategoryPickerSheet(
        type: type,
        currentCategory: currentCategory,
      );
    },
  );
}

class _BillCategoryPickerSheet extends StatelessWidget {
  const _BillCategoryPickerSheet({
    required this.type,
    required this.currentCategory,
  });

  final LedgerTransactionType type;
  final LedgerCategory currentCategory;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final categories = LedgerCategory.values
        .where((category) => category.transactionType == type)
        .toList(growable: false);

    return GlassSurface(
      variant: GlassSurfaceVariant.sheet,
      borderRadius: LeakGuardRadius.sheetTopBorderRadius,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(
                    top: LeakGuardSpacing.sm,
                    bottom: LeakGuardSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.35,
                    ),
                    borderRadius: LeakGuardRadius.pillBorderRadius,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: LeakGuardSpacing.lg,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l10n.billImportEditCategoryTitle,
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.actionClose,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: Material(
                  type: MaterialType.transparency,
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      vertical: LeakGuardSpacing.xs,
                    ),
                    itemCount: categories.length,
                    separatorBuilder: (_, _) =>
                        const Divider(indent: 68, height: 1),
                    itemBuilder: (itemContext, index) {
                      final category = categories[index];
                      final isSelected = category == currentCategory;
                      return ListTile(
                        key: ValueKey('bill_cat_option_${category.dbValue}'),
                        leading: CategorySquircle.byKey(
                          categoryKey: category.dbValue,
                          size: CategorySquircleSize.standard,
                          selected: isSelected,
                        ),
                        title: Text(
                          ledgerCategoryLabel(l10n, category),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(
                                Icons.check_rounded,
                                color: theme.colorScheme.primary,
                              )
                            : null,
                        onTap: () {
                          LeakGuardHaptics.selection();
                          Navigator.of(context).pop(category);
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
