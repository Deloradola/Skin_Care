import 'package:flutter/material.dart';

import 'package:skin_care/backend/models/product.dart';

const _currency = '\$';
const _relativeDays = 30; // "Expires in N days" up to this far out, then a date
const _soonColor = Color(0xFFB26A00);

/// Whole days from [today] until [date]; negative once it has passed.
int daysUntil(DateTime date, DateTime today) {
  final a = DateTime.utc(date.year, date.month, date.day);
  final b = DateTime.utc(today.year, today.month, today.day);
  return a.difference(b).inDays;
}

Color statusColor(ColorScheme scheme, ProductShelfStatus status) =>
    switch (status) {
      ProductShelfStatus.expired => scheme.error,
      ProductShelfStatus.expiringSoon => _soonColor,
      ProductShelfStatus.lowStock => scheme.tertiary,
      ProductShelfStatus.good => scheme.primary,
    };

/// Label for a status filter. `null` is the "All" option.
String statusLabel(ProductShelfStatus? status) => switch (status) {
      null => 'All',
      ProductShelfStatus.good => 'Good',
      ProductShelfStatus.expiringSoon => 'Expiring soon',
      ProductShelfStatus.expired => 'Expired',
      ProductShelfStatus.lowStock => 'Out of stock',
    };

String expiryLabel(DateTime date, int days) {
  if (days < 0) {
    return days == -1 ? 'Expired yesterday' : 'Expired ${-days} days ago';
  }
  if (days == 0) return 'Expires today';
  if (days == 1) return 'Expires tomorrow';
  if (days <= _relativeDays) return 'Expires in $days days';
  return 'Expires ${formatDate(date)}';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// One product row: status bar, name, brand and type, expiry, stock.
class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.product,
    required this.status,
    required this.daysLeft,
    required this.onTap,
  });

  final Product product;
  final ProductShelfStatus status;
  final int daysLeft;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final outOfStock = product.quantity == 0;
    final expiryColor = switch (status) {
      ProductShelfStatus.expired => scheme.error,
      ProductShelfStatus.expiringSoon => _soonColor,
      _ => scheme.onSurfaceVariant,
    };

    return InkWell(
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: statusColor(scheme, status)),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${product.brand}, '
                      '${product.category.label.toLowerCase()}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (product.location.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.place_outlined,
                            size: 14,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              product.location,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      expiryLabel(product.expirationDate, daysLeft),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: expiryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 8, 14),
              child: Text(
                outOfStock ? 'Out of stock' : '${product.quantity} in stock',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: outOfStock ? scheme.tertiary : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet with everything we know about a product.
void showProductDetails(BuildContext context, Product product, int daysLeft) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ProductDetails(product: product, daysLeft: daysLeft),
  );
}

class _Fact {
  const _Fact(this.label, this.value);

  final String label;
  final String value;
}

class _ProductDetails extends StatelessWidget {
  const _ProductDetails({required this.product, required this.daysLeft});

  final Product product;
  final int daysLeft;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = product;
    final opened = p.openedAt;
    final pao = p.paoMonths;

    final facts = <_Fact>[
      _Fact('Type', p.category.label),
      if (p.location.isNotEmpty) _Fact('Location', p.location),
      _Fact('Expiry', expiryLabel(p.expirationDate, daysLeft)),
      if (opened != null) _Fact('Opened', formatDate(opened)),
      if (pao != null)
        _Fact('Use within', pao == 1 ? '1 month of opening' : '$pao months of opening'),
      _Fact('In stock', p.quantity == 0 ? 'Out of stock' : '${p.quantity}'),
      _Fact('Price', '$_currency${p.price.toStringAsFixed(2)}'),
      if (p.notes.isNotEmpty) _Fact('Notes', p.notes),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.name, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(p.brand, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            for (final fact in facts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 100,
                      child: Text(
                        fact.label,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(child: Text(fact.value)),
                  ],
                ),
              ),
            if (p.routineTags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final t in p.routineTags) Chip(label: Text(t))],
              ),
            ],
          ],
        ),
      ),
    );
  }
}