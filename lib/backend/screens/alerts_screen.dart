import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:skin_care/backend/models/product.dart';
import 'package:skin_care/backend/models/product_alert.dart';
import 'package:skin_care/backend/screens/alerts_backend.dart';
import 'package:skin_care/backend/screens/productWidget.dart';

/// Products that need attention, with a quick action for each alert:
/// remove an expired bottle, use one that's expiring soon, restock an empty one.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({
    super.key,
    required this.backend,
    required this.productsChanged,
  });

  final AlertsBackend backend;

  /// Bumped after any change to the products so every tab reloads.
  final ValueNotifier<int> productsChanged;

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  static const _bgCanvas = Color(0xFFF6F8F7);
  static const _surfaceCard = Color(0xFFFFFFFF);
  static const _borderHairline = Color(0xFFDCE5E1);
  static const _inkPrimary = Color(0xFF13221E);
  static const _inkSecondary = Color(0xFF566863);
  static const _accentEmerald = Color(0xFF1B7A62);
  static const _accentMintSoft = Color(0xFFD8F3EA);
  static const _accentAmber = Color(0xFFD97706);
  static const _accentAmberSoft = Color(0xFFFEF3C7);
  static const _accentCoral = Color(0xFFDC2626);
  static const _accentCoralSoft = Color(0xFFFEE2E2);
  static const _accentPlum = Color(0xFF7C3AED);
  static const _accentPlumSoft = Color(0xFFEDE9FE);

  List<ProductAlert> _alerts = const [];
  ProductAlertFilter _filter = ProductAlertFilter.all;
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.productsChanged.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.productsChanged.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final alerts = await widget.backend.loadAlerts();
      if (!mounted) return;
      setState(() {
        _alerts = [...alerts]..sort(_byUrgency);
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _load();
  }

  // ---- actions --------------------------------------------------------------

  Future<void> _act(ProductAlert alert) {
    final product = alert.product;
    return switch (alert.type) {
      ProductAlertType.expired => _removeBottle(product),
      ProductAlertType.expiringSoon => _useInRoutine(product),
      ProductAlertType.lowStock => _restock(product),
    };
  }

  Future<void> _useInRoutine(Product product) => _run(() async {
        final updated = await widget.backend.useInRoutine(product.id);
        return 'Used ${updated.name}. ${updated.quantity} left.';
      });

  Future<void> _removeBottle(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Remove ${product.name}?',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        content: const Text('This deletes it from your inventory.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _accentCoral,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await widget.backend.removeBottle(product.id);
      return 'Removed ${product.name}.';
    });
  }

  Future<void> _restock(Product product) async {
    final amount = await showDialog<int>(
      context: context,
      builder: (_) => _RestockDialog(product: product),
    );
    if (amount == null || !mounted) return;
    await _run(() async {
      final updated = await widget.backend.restock(product.id, amount: amount);
      return 'Restocked ${updated.name}. ${updated.quantity} in stock.';
    });
  }

  /// Runs a backend call, then tells the user how it went. On success every
  /// tab reloads through [AlertsScreen.productsChanged].
  Future<void> _run(Future<String> Function() action) async {
    setState(() => _busy = true);

    String? message;
    String? error;
    try {
      message = await action();
    } on FormatException catch (e) {
      error = e.message; // e.g. a restock amount of zero
    } on StateError catch (e) {
      error = e.message; // e.g. product no longer exists
    } catch (_) {
      error = 'Something went wrong. Please try again.';
    }

    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error ?? message ?? 'Done.')));
    if (error == null) widget.productsChanged.value++;
  }

  Color _filterAccent(ProductAlertFilter filter) {
    return switch (filter) {
      ProductAlertFilter.all => _accentEmerald,
      ProductAlertFilter.expiringSoon => _accentAmber,
      ProductAlertFilter.expired => _accentCoral,
      ProductAlertFilter.lowStock => _accentPlum,
    };
  }

  Color _filterSoftBg(ProductAlertFilter filter) {
    return switch (filter) {
      ProductAlertFilter.all => _accentMintSoft,
      ProductAlertFilter.expiringSoon => _accentAmberSoft,
      ProductAlertFilter.expired => _accentCoralSoft,
      ProductAlertFilter.lowStock => _accentPlumSoft,
    };
  }

  // ---- build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgCanvas,
      appBar: AppBar(
        backgroundColor: _surfaceCard,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 1.5,
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_accentAmber, _accentCoral],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: _accentAmber.withValues(alpha: 0.24),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.notifications_active_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Alerts',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: _inkPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _surfaceCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderHairline),
            boxShadow: [
              BoxShadow(
                color: _accentEmerald.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const CircularProgressIndicator(
            color: _accentEmerald,
            strokeWidth: 2.8,
          ),
        ),
      );
    }
    if (_failed) {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _accentCoralSoft.withValues(alpha: 0.55),
                _surfaceCard,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _accentCoral.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(
                color: _accentCoral.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _accentCoralSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: _accentCoral,
                  size: 24,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Couldn\'t load your alerts.',
                style: TextStyle(
                  color: _inkPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _retry,
                style: FilledButton.styleFrom(
                  backgroundColor: _accentEmerald,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Try again', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    final showAll = _filter == ProductAlertFilter.all;
    final counts = {
      for (final f in ProductAlertFilter.values)
        f: f == ProductAlertFilter.all
            ? _alerts.length
            : _alerts.where((a) => a.filter == f).length,
    };
    final visible =
        showAll ? _alerts : _alerts.where((a) => a.filter == _filter).toList();

    // A product can have two alerts (expired and out of stock), so count products.
    final products = _alerts.map((a) => a.product.id).toSet().length;
    final summary = _alerts.isEmpty
        ? 'All clear. Every product is in good shape.'
        : '$products ${products == 1 ? 'product needs' : 'products need'} attention.';

    final bannerAccent = _alerts.isEmpty ? _accentEmerald : _accentAmber;
    final bannerSoft = _alerts.isEmpty ? _accentMintSoft : _accentAmberSoft;

    // Section headers only make sense when several types are shown together.
    final rows = <Widget>[];
    ProductAlertType? lastType;
    for (final alert in visible) {
      if (showAll && alert.type != lastType) {
        rows.add(_SectionHeader(label: _typeLabel(alert.type), type: alert.type));
        lastType = alert.type;
      }
      final canAct =
          !_busy && !(alert.type == ProductAlertType.expiringSoon && alert.product.quantity == 0);
      rows.add(
        _AlertTile(
          alert: alert,
          actionLabel: _actionLabel(alert.type),
          onAction: canAct ? () => _act(alert) : null,
          onTap: () => showProductDetails(
            context,
            alert.product,
            daysUntil(alert.product.expirationDate, DateTime.now()),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: _accentEmerald,
      backgroundColor: _surfaceCard,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      bannerSoft.withValues(alpha: 0.72),
                      _surfaceCard,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: bannerAccent.withValues(alpha: 0.25)),
                  boxShadow: [
                    BoxShadow(
                      color: bannerAccent.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: bannerAccent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _alerts.isEmpty
                                    ? Icons.verified_rounded
                                    : Icons.priority_high_rounded,
                                size: 14,
                                color: bannerAccent,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _alerts.isEmpty ? 'All Clear' : '$products Active',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: bannerAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      summary,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: _inkPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in ProductAlertFilter.values)
                          ChoiceChip(
                            label: Text('${_filterLabel(f)} (${counts[f]})'),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                            showCheckmark: false,
                            backgroundColor: _surfaceCard.withValues(alpha: 0.92),
                            selectedColor: _filterSoftBg(f),
                            side: BorderSide(
                              color: _filter == f
                                  ? _filterAccent(f).withValues(alpha: 0.45)
                                  : _borderHairline,
                            ),
                            shape: const StadiumBorder(),
                            labelStyle: TextStyle(
                              color: _filter == f ? _filterAccent(f) : _inkSecondary,
                              fontSize: 12.5,
                              fontWeight: _filter == f ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (visible.isEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
                  decoration: BoxDecoration(
                    color: _surfaceCard,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _borderHairline),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _accentMintSoft.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.check_circle_outline_rounded,
                          color: _accentEmerald,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _alerts.isEmpty
                            ? 'Nothing needs your attention.'
                            : 'No alerts of this type.',
                        style: const TextStyle(
                          color: _inkSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...rows,
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, required this.type});

  final String label;
  final ProductAlertType type;

  Color _accent() => switch (type) {
        ProductAlertType.expired => _AlertsScreenState._accentCoral,
        ProductAlertType.expiringSoon => _AlertsScreenState._accentAmber,
        ProductAlertType.lowStock => _AlertsScreenState._accentPlum,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accent();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({
    required this.alert,
    required this.actionLabel,
    required this.onAction,
    required this.onTap,
  });

  final ProductAlert alert;
  final String actionLabel;
  final VoidCallback? onAction; // null disables the button
  final VoidCallback onTap;

  IconData _actionIcon(ProductAlertType type) => switch (type) {
        ProductAlertType.expired => Icons.delete_outline_rounded,
        ProductAlertType.expiringSoon => Icons.auto_awesome_rounded,
        ProductAlertType.lowStock => Icons.add_shopping_cart_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final product = alert.product;
    final color = statusColor(theme.colorScheme, _statusFor(alert.type));
    final days = alert.daysRemaining ??
        daysUntil(product.expirationDate, DateTime.now());
    final message = alert.type == ProductAlertType.lowStock
        ? 'Out of stock'
        : expiryLabel(product.expirationDate, days);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.06),
            _AlertsScreenState._surfaceCard,
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 5, color: color),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 14, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: _AlertsScreenState._inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${product.brand}, '
                          '${product.category.label.toLowerCase()}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: _AlertsScreenState._inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            message,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          onPressed: onAction,
                          icon: Icon(_actionIcon(alert.type), size: 17),
                          label: Text(
                            actionLabel,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: color.withValues(alpha: 0.14),
                            foregroundColor: color,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            minimumSize: const Size(0, 36),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RestockDialog extends StatefulWidget {
  const _RestockDialog({required this.product});

  final Product product;

  @override
  State<_RestockDialog> createState() => _RestockDialogState();
}

class _RestockDialogState extends State<_RestockDialog> {
  final _controller = TextEditingController(text: '1');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // An empty box becomes 0, so AlertsBackend reports its own validation message.
  void _submit() => Navigator.pop(context, int.tryParse(_controller.text) ?? 0);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _AlertsScreenState._accentPlumSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.add_shopping_cart_rounded,
              size: 20,
              color: _AlertsScreenState._accentPlum,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Restock ${widget.product.name}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: 'How many?',
          filled: true,
          fillColor: _AlertsScreenState._bgCanvas,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _AlertsScreenState._borderHairline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _AlertsScreenState._accentEmerald, width: 1.8),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _AlertsScreenState._accentEmerald,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _submit,
          child: const Text('Restock'),
        ),
      ],
    );
  }
}

// ---- helpers ----------------------------------------------------------------

int _rank(ProductAlertType type) => switch (type) {
      ProductAlertType.expired => 0,
      ProductAlertType.expiringSoon => 1,
      ProductAlertType.lowStock => 2,
    };

/// Expired first (most overdue first), then expiring soon, then out of stock.
int _byUrgency(ProductAlert a, ProductAlert b) {
  final byType = _rank(a.type).compareTo(_rank(b.type));
  if (byType != 0) return byType;
  final byDays = (a.daysRemaining ?? 0).compareTo(b.daysRemaining ?? 0);
  if (byDays != 0) return byDays;
  return a.product.name.toLowerCase().compareTo(b.product.name.toLowerCase());
}

ProductShelfStatus _statusFor(ProductAlertType type) => switch (type) {
      ProductAlertType.expired => ProductShelfStatus.expired,
      ProductAlertType.expiringSoon => ProductShelfStatus.expiringSoon,
      ProductAlertType.lowStock => ProductShelfStatus.lowStock,
    };

String _actionLabel(ProductAlertType type) => switch (type) {
      ProductAlertType.expired => 'Remove bottle',
      ProductAlertType.expiringSoon => 'Use in routine',
      ProductAlertType.lowStock => 'Restock',
    };

String _typeLabel(ProductAlertType type) => switch (type) {
      ProductAlertType.expired => 'Expired',
      ProductAlertType.expiringSoon => 'Expiring soon',
      ProductAlertType.lowStock => 'Out of stock',
    };

String _filterLabel(ProductAlertFilter filter) => switch (filter) {
      ProductAlertFilter.all => 'All',
      ProductAlertFilter.expiringSoon => 'Expiring soon',
      ProductAlertFilter.expired => 'Expired',
      ProductAlertFilter.lowStock => 'Out of stock',
    };