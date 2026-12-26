import 'package:dentalflow/app/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

class DfColumn<T> {
  const DfColumn({
    required this.label,
    required this.flex,
    required this.cell,
    this.sortKey,
    this.end = false,
  });

  final String label;
  final int flex;
  final Widget Function(BuildContext context, T row) cell;

  /// Set when the column can be sorted.
  final Object? sortKey;

  /// Amounts are aligned at the end.
  final bool end;
}

/// Desktop table. Sorting is done by the owner of the rows, which also gives
/// the pages, so the table never holds more than what is shown.
class DfTable<T> extends StatelessWidget {
  const DfTable({
    super.key,
    required this.columns,
    required this.rows,
    this.onOpen,
    this.sortedBy,
    this.ascending = true,
    this.onSort,
  });

  final List<DfColumn<T>> columns;
  final List<T> rows;
  final ValueChanged<T>? onOpen;
  final Object? sortedBy;
  final bool ascending;
  final ValueChanged<Object>? onSort;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Corner.table),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Corner.table),
        border: Border.all(color: c.line),
      ),
      child: Column(
        children: [
          _line(
            context,
            color: c.page,
            minHeight: 42,
            last: rows.isEmpty,
            cells: [for (final column in columns) _header(context, column)],
          ),
          for (final (index, row) in rows.indexed)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onOpen == null ? null : () => onOpen!(row),
                child: _line(
                  context,
                  minHeight: 54,
                  last: index == rows.length - 1,
                  cells: [
                    for (final column in columns)
                      DefaultTextStyle.merge(
                        style: context.type.bodyMedium!.copyWith(
                          fontSize: 14.5,
                        ),
                        child: column.cell(context, row),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _line(
    BuildContext context, {
    required List<Widget> cells,
    required double minHeight,
    required bool last,
    Color? color,
  }) => Container(
    constraints: BoxConstraints(minHeight: minHeight),
    decoration: BoxDecoration(
      color: color,
      border: last
          ? null
          : Border(bottom: BorderSide(color: context.colors.line)),
    ),
    child: Row(
      children: [
        for (final (index, column) in columns.indexed)
          Expanded(
            flex: column.flex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Align(
                alignment: column.end
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                heightFactor: 1,
                child: cells[index],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _header(BuildContext context, DfColumn<T> column) {
    final sorted = column.sortKey != null && column.sortKey == sortedBy;
    final text = Text(
      sorted ? '${column.label} ${ascending ? '↑' : '↓'}' : column.label,
      style: context.type.labelMedium!.copyWith(
        fontSize: 13,
        color: context.colors.secondary,
      ),
    );
    if (column.sortKey == null || onSort == null) {
      return Semantics(header: true, child: text);
    }
    return Semantics(
      header: true,
      button: true,
      child: InkWell(
        onTap: () => onSort!(column.sortKey!),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.sm),
          child: text,
        ),
      ),
    );
  }
}
