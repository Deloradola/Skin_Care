import 'dart:async';

import 'package:flutter/material.dart';

import 'package:skin_care/backend/models/product.dart';
import 'package:skin_care/backend/screens/add_product_backend.dart';
import 'package:skin_care/backend/screens/inventory_backend.dart';
import 'package:skin_care/backend/screens/add_product_screen.dart';
import 'package:skin_care/backend/screens/productWidget.dart';

/// Every product, searchable and filterable by category and shelf status.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({
    super.key,
    required this.backend,
    required this.addProductBackend,
    this.productsChanged,
  });

  final InventoryBackend backend;
  final AddProductBackend addProductBackend;

  /// Bumped when products change so every tab reloads.
  final ValueNotifier<int>? productsChanged;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  static const _bgCanvas = Color(0xFFF6F8F7);
  static const _surfaceCard = Color(0xFFFFFFFF);
  static const _surfaceSubtle = Color(0xFFEEF3F1);
  static const _borderHairline = Color(0xFFDCE5E1);
  static const _inkPrimary = Color(0xFF13221E);
  static const _inkSecondary = Color(0xFF566863);
  static const _accentEmerald = Color(0xFF1B7A62);
  static const _accentMintSoft = Color(0xFFD8F3EA);
  static const _accentSky = Color(0xFF0284C7);
  static const _accentSkySoft = Color(0xFFE0F2FE);
  static const _accentAmber = Color(0xFFD97706);
  static const _accentAmberSoft = Color(0xFFFEF3C7);
  static const _accentCoral = Color(0xFFDC2626);
  static const _accentCoralSoft = Color(0xFFFEE2E2);
  static const _accentPlum = Color(0xFF7C3AED);
  static const _accentPlumSoft = Color(0xFFEDE9FE);

  final _searchController = TextEditingController();
  Timer? _debounce;
  int _requestId = 0; // ignores responses from superseded requests

  List<Product> _products = const [];
  Map<ProductCategory, int> _counts = const {};
  String _query = '';
  ProductCategory? _category; // null shows every category
  ProductShelfStatus? _status; // null shows every status
  bool _loading = true;
  bool _failed = false;

  bool get _hasFilters =>
      _query.trim().isNotEmpty || _category != null || _status != null;

  @override
  void initState() {
    super.initState();
    widget.productsChanged?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.productsChanged?.removeListener(_load);
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    try {
      final products = await widget.backend.loadProducts(
        searchQuery: _query,
        category: _category,
        status: _status,
      );
      final counts = await widget.backend.categoryCounts();
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _products = [...products]..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
        _counts = counts;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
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

  void _onSearchChanged(String value) {
    setState(() => _query = value);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _load);
  }

  void _clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
  }

  void _setCategory(ProductCategory? category) {
    setState(() => _category = category);
    _load();
  }

  void _setStatus(ProductShelfStatus? status) {
    setState(() => _status = status);
    _load();
  }

  void _clearFilters() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {
      _query = '';
      _category = null;
      _status = null;
    });
    _load();
  }

  Future<void> _addProduct() async {
    final added = await Navigator.of(context).push<Product>(
      MaterialPageRoute<Product>(
        builder: (_) => AddProductScreen(backend: widget.addProductBackend),
      ),
    );
    if (added == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Added ${added.name}')));
    final signal = widget.productsChanged;
    if (signal != null) {
      signal.value++; // reloads this tab along with Home and Alerts
    } else {
      _load();
    }
  }

  // ---------------------------------------------------------------------------
  // Mark as used
  // ---------------------------------------------------------------------------

  /// Units still in stock for [product].
  ///
  /// This is the only place the screen reads the stock count. If your Product
  /// model names the field something other than `quantity`, change it here.
  int _stockOf(Product product) => product.quantity;

  /// Asks how many units were used. Returns null if the person cancels.
  Future<int?> _askHowManyUsed(Product product) {
    final stock = _stockOf(product);
    var amount = 1;

    return showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void setAmount(int value) {
            setDialogState(() => amount = value.clamp(1, stock).toInt());
          }

          final left = stock - amount;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text(
              'Mark as used',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How many of "${product.name}" did you use? '
                  'You have $stock in stock.',
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Use fewer',
                      style: IconButton.styleFrom(
                        backgroundColor: _accentSkySoft,
                        foregroundColor: _accentSky,
                      ),
                      onPressed: amount > 1 ? () => setAmount(amount - 1) : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(
                        '$amount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _inkPrimary,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Use more',
                      style: IconButton.styleFrom(
                        backgroundColor: _accentSkySoft,
                        foregroundColor: _accentSky,
                      ),
                      onPressed:
                          amount < stock ? () => setAmount(amount + 1) : null,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    left == 0 ? 'This uses up the last one.' : '$left left after this.',
                    style: TextStyle(
                      color: left == 0 ? _accentAmber : _inkSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (stock > 1)
                  Center(
                    child: TextButton(
                      onPressed: amount == stock ? null : () => setAmount(stock),
                      style: TextButton.styleFrom(foregroundColor: _accentSky),
                      child: Text('Use all $stock'),
                    ),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _accentEmerald,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => Navigator.pop(context, amount),
                child: const Text('Mark as used'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _markUsed(Product product) async {
    final stock = _stockOf(product);
    if (stock <= 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('${product.name} has nothing left in stock.')),
        );
      return;
    }

    final amount = await _askHowManyUsed(product);
    if (amount == null || !mounted) return;

    try {
      await widget.backend.markProductUsed(product.id, amount);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Marked $amount of ${product.name} as used · ${stock - amount} left',
            ),
          ),
        );
      final signal = widget.productsChanged;
      if (signal != null) {
        signal.value++; // reloads this tab along with Home and Alerts
      } else {
        _load();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Couldn\'t update stock.')),
        );
    }
  }

  Widget _buildUsedButton(Product product) {
    final hasStock = _stockOf(product) > 0;
    return IconButton(
      tooltip: hasStock
          ? 'Mark ${product.name} as used'
          : '${product.name} is out of stock',
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      padding: EdgeInsets.zero,
      icon: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: hasStock ? _accentSkySoft.withValues(alpha: 0.8) : _surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          Icons.remove_circle_outline_rounded,
          size: 18,
          color: hasStock ? _accentSky : _inkSecondary.withValues(alpha: 0.45),
        ),
      ),
      onPressed: hasStock ? () => _markUsed(product) : null,
    );
  }

  // ---------------------------------------------------------------------------

  Future<void> _confirmAndDelete(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete product?', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'Remove "${product.name}" from your shelf? This can\'t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _accentCoral,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await widget.backend.deleteProduct(product.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Deleted ${product.name}')));
      final signal = widget.productsChanged;
      if (signal != null) {
        signal.value++;
      } else {
        _load();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Couldn\'t delete product.')),
        );
    }
  }

  Future<void> _confirmClearAll() async {
    if (_products.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear all products?', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'Delete all ${_products.length} ${_products.length == 1 ? 'product' : 'products'} from your shelf? This can\'t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _accentCoral,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      for (final p in List<Product>.from(_products)) {
        await widget.backend.deleteProduct(p.id);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Cleared all products')));
      final signal = widget.productsChanged;
      if (signal != null) {
        signal.value++;
      } else {
        _load();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Couldn\'t clear products.')),
        );
    }
  }

  Color _statusAccent(ProductShelfStatus? status) {
    switch (status) {
      case ProductShelfStatus.expiringSoon:
        return _accentAmber;
      case ProductShelfStatus.expired:
        return _accentCoral;
      case ProductShelfStatus.lowStock:
        return _accentPlum;
      case ProductShelfStatus.good:
        return _accentEmerald;
      case null:
        return _accentSky;
      default:
        return _accentEmerald;
    }
  }

  Color _statusSoftBg(ProductShelfStatus? status) {
    switch (status) {
      case ProductShelfStatus.expiringSoon:
        return _accentAmberSoft;
      case ProductShelfStatus.expired:
        return _accentCoralSoft;
      case ProductShelfStatus.lowStock:
        return _accentPlumSoft;
      case ProductShelfStatus.good:
        return _accentMintSoft;
      case null:
        return _accentSkySoft;
      default:
        return _accentMintSoft;
    }
  }

  Color _rowTint(ProductShelfStatus status) {
    switch (status) {
      case ProductShelfStatus.expiringSoon:
        return _accentAmber.withValues(alpha: 0.045);
      case ProductShelfStatus.expired:
        return _accentCoral.withValues(alpha: 0.05);
      case ProductShelfStatus.lowStock:
        return _accentPlum.withValues(alpha: 0.045);
      case ProductShelfStatus.good:
      default:
        return _surfaceCard;
    }
  }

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
                  colors: [_accentEmerald, _accentSky],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: _accentEmerald.withValues(alpha: 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.inventory_2_rounded,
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
                  'Inventory',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: _inkPrimary,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (_products.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: _accentCoralSoft.withValues(alpha: 0.65),
                shape: BoxShape.circle,
                border: Border.all(color: _accentCoral.withValues(alpha: 0.22)),
              ),
              child: IconButton(
                tooltip: 'Clear all products',
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.delete_sweep_outlined,
                  color: _accentCoral,
                  size: 20,
                ),
                onPressed: _confirmClearAll,
              ),
            ),
        ],
      ),
      body: _buildBody(context),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addProduct,
        elevation: 4,
        backgroundColor: _accentEmerald,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add product',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
      ),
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
                'Couldn\'t load your inventory.',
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
    final now = DateTime.now();
    final totalProducts = _counts.values.fold<int>(0, (a, b) => a + b);
    final shown = _products.length;

    return RefreshIndicator(
      onRefresh: _load,
      color: _accentEmerald,
      backgroundColor: _surfaceCard,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 92), // room for the button
            children: [
              // Search & filters card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _accentMintSoft.withValues(alpha: 0.6),
                      _accentSkySoft.withValues(alpha: 0.45),
                      _surfaceCard,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _accentEmerald.withValues(alpha: 0.22)),
                  boxShadow: [
                    BoxShadow(
                      color: _accentEmerald.withValues(alpha: 0.07),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search by name or brand',
                        hintStyle: const TextStyle(color: _inkSecondary, fontSize: 14),
                        filled: true,
                        fillColor: _surfaceCard,
                        prefixIcon: const Icon(Icons.search_rounded, color: _accentEmerald),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                icon: const Icon(Icons.close_rounded, color: _inkSecondary),
                                onPressed: _clearSearch,
                              ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: _borderHairline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: _borderHairline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: _accentEmerald, width: 1.8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 14,
                          decoration: BoxDecoration(
                            color: _accentEmerald,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'Category',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: _inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text('All ($totalProducts)'),
                          selected: _category == null,
                          onSelected: (_) => _setCategory(null),
                          showCheckmark: false,
                          backgroundColor: _surfaceCard.withValues(alpha: 0.92),
                          selectedColor: _accentMintSoft,
                          side: BorderSide(
                            color: _category == null
                                ? _accentEmerald.withValues(alpha: 0.45)
                                : _borderHairline,
                          ),
                          shape: const StadiumBorder(),
                          labelStyle: TextStyle(
                            color: _category == null ? _accentEmerald : _inkSecondary,
                            fontSize: 12.5,
                            fontWeight: _category == null ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        for (final c in ProductCategory.values)
                          ChoiceChip(
                            label: Text('${c.label} (${_counts[c] ?? 0})'),
                            selected: _category == c,
                            onSelected: (_) => _setCategory(c),
                            showCheckmark: false,
                            backgroundColor: _surfaceCard.withValues(alpha: 0.92),
                            selectedColor: _accentSkySoft,
                            side: BorderSide(
                              color: _category == c
                                  ? _accentSky.withValues(alpha: 0.45)
                                  : _borderHairline,
                            ),
                            shape: const StadiumBorder(),
                            labelStyle: TextStyle(
                              color: _category == c ? _accentSky : _inkSecondary,
                              fontSize: 12.5,
                              fontWeight: _category == c ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          width: 4,
                          height: 14,
                          decoration: BoxDecoration(
                            color: _accentSky,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'Status',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: _inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in <ProductShelfStatus?>[
                          null,
                          ...ProductShelfStatus.values,
                        ])
                          Builder(
                            builder: (context) {
                              final selected = _status == s;
                              final accent = _statusAccent(s);
                              final softBg = _statusSoftBg(s);
                              return ChoiceChip(
                                label: Text(statusLabel(s)),
                                selected: selected,
                                onSelected: (_) => _setStatus(s),
                                showCheckmark: false,
                                backgroundColor: _surfaceCard.withValues(alpha: 0.92),
                                selectedColor: softBg,
                                side: BorderSide(
                                  color: selected
                                      ? accent.withValues(alpha: 0.45)
                                      : _borderHairline,
                                ),
                                shape: const StadiumBorder(),
                                labelStyle: TextStyle(
                                  color: selected ? accent : _inkSecondary,
                                  fontSize: 12.5,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _accentMintSoft.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$shown ${shown == 1 ? 'product' : 'products'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: _accentEmerald,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (_hasFilters)
                    TextButton.icon(
                      onPressed: _clearFilters,
                      icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                      label: const Text('Clear filters'),
                      style: TextButton.styleFrom(
                        foregroundColor: _accentCoral,
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (_products.isEmpty)
                Container(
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
                          Icons.inventory_2_outlined,
                          color: _accentEmerald,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _hasFilters
                            ? 'No products match your search.'
                            : 'No products yet. Tap "Add product" to start your shelf.',
                        textAlign: TextAlign.center,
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
                Container(
                  decoration: BoxDecoration(
                    color: _surfaceCard,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _borderHairline),
                    boxShadow: [
                      BoxShadow(
                        color: _inkPrimary.withValues(alpha: 0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < _products.length; i++) ...[
                        ColoredBox(
                          color: _rowTint(_products[i].shelfStatus(today: now)),
                          child: Row(
                            children: [
                              Expanded(
                                child: ProductTile(
                                  product: _products[i],
                                  status: _products[i].shelfStatus(today: now),
                                  daysLeft: daysUntil(_products[i].expirationDate, now),
                                  onTap: () => showProductDetails(
                                    context,
                                    _products[i],
                                    daysUntil(_products[i].expirationDate, now),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Mark some of the stock as used
                                    _buildUsedButton(_products[i]),
                                    IconButton(
                                      tooltip: 'Delete ${_products[i].name}',
                                      icon: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: _accentCoralSoft.withValues(alpha: 0.65),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: _accentCoral,
                                        ),
                                      ),
                                      onPressed: () => _confirmAndDelete(_products[i]),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (i < _products.length - 1)
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: _borderHairline,
                            indent: 16,
                            endIndent: 16,
                          ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}