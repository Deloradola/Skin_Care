import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:skin_care/backend/models/product.dart';
import 'package:skin_care/backend/models/user_profile.dart';
import 'package:skin_care/backend/repositories/firebase_auth_repository.dart';
import 'package:skin_care/backend/repositories/product_repository.dart';
import 'package:skin_care/backend/repositories/profile_repository.dart';
import 'package:skin_care/backend/screens/profile_backend.dart';
import 'package:skin_care/backend/screens/productWidget.dart';
import 'package:skin_care/backend/screens/profile_screen.dart';

/// Builds the profile repository once the signed-in user's profile is known.
typedef ProfileRepositoryFactory = ProfileRepository Function(
  UserProfile profile,
);

/// Filter chips, in order. `null` means "All".
const _filters = <ProductShelfStatus?>[
  null,
  ProductShelfStatus.expiringSoon,
  ProductShelfStatus.expired,
  ProductShelfStatus.lowStock,
];

typedef _Row = ({Product product, ProductShelfStatus status, int days});

/// Signed-in homepage: the user's products, soonest expiry first.
class ProductsHomeScreen extends StatefulWidget {
  const ProductsHomeScreen({
    super.key,
    required this.user,
    required this.authRepository,
    required this.productRepository,
    required this.profileRepositoryFactory,
    this.productsChanged,
  });

  final User user;
  final FirebaseAuthRepository authRepository;
  final ProductRepository productRepository;
  final ProfileRepositoryFactory profileRepositoryFactory;
  final Listenable? productsChanged; // reload when it notifies

  @override
  State<ProductsHomeScreen> createState() => _ProductsHomeScreenState();
}

class _ProductsHomeScreenState extends State<ProductsHomeScreen> {
  // Vibrant botanical & skincare editorial tokens
  static const _bgCanvas = Color(0xFFF6F8F7);
  static const _surfaceCard = Color(0xFFFFFFFF);
  static const _surfaceSubtle = Color(0xFFEEF3F1);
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

  // The user's Firestore profile seeds the profile repository, so the profile
  // page and the greeting both read from the same place.
  late final Future<ProfileRepository> _profileRepository = widget
      .authRepository
      .profileFor(widget.user)
      .then(widget.profileRepositoryFactory);
  late Future<UserProfile> _profile =
      _profileRepository.then((repository) => repository.getProfile());

  List<Product> _products = const [];
  bool _loading = true;
  bool _failed = false;
  ProductShelfStatus? _filter; // null shows every product

  @override
  void initState() {
    super.initState();
    widget.productsChanged?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.productsChanged?.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final products = await widget.productRepository.getAll();
      if (!mounted) return;
      setState(() {
        _products = products;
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

  Future<void> _openProfile() async {
    final repository = await _profileRepository;
    if (!mounted) return;
    final backend = ProfileBackend(
      repository,
      widget.productRepository,
      widget.authRepository,
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProfileScreen(backend: backend)),
    );
    if (!mounted) return;
    // Pick up any name change made on the profile screen.
    setState(() => _profile = repository.getProfile());
  }

  Color _chipAccent(ProductShelfStatus? filter) {
    switch (filter) {
      case ProductShelfStatus.expiringSoon:
        return _accentAmber;
      case ProductShelfStatus.expired:
        return _accentCoral;
      case ProductShelfStatus.lowStock:
        return _accentPlum;
      case null:
        return _accentEmerald;
      default:
        return _accentEmerald;
    }
  }

  Color _chipSoftBg(ProductShelfStatus? filter) {
    switch (filter) {
      case ProductShelfStatus.expiringSoon:
        return _accentAmberSoft;
      case ProductShelfStatus.expired:
        return _accentCoralSoft;
      case ProductShelfStatus.lowStock:
        return _accentPlumSoft;
      case null:
        return _accentMintSoft;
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
                  colors: [_accentEmerald, Color(0xFF0EA5E9)],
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
                Icons.spa_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            const Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'MY PRODUCTS',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: _inkPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: _accentMintSoft.withValues(alpha: 0.65),
              shape: BoxShape.circle,
              border: Border.all(color: _accentEmerald.withValues(alpha: 0.22)),
            ),
            child: IconButton(
              tooltip: 'Profile',
              constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
              padding: EdgeInsets.zero,
              icon: const Icon(
                Icons.account_circle_outlined,
                color: _accentEmerald,
                size: 20,
              ),
              onPressed: _openProfile,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: widget.authRepository.signOut,
              style: TextButton.styleFrom(
                foregroundColor: _inkSecondary,
                backgroundColor: _surfaceSubtle,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: StadiumBorder(
                  side: BorderSide(color: _borderHairline),
                ),
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Sign out', maxLines: 1, softWrap: false),
            ),
          ),
        ],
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
                'Couldn\'t load your products.',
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
    final rows = <_Row>[
      for (final p in _products)
        (
          product: p,
          status: p.shelfStatus(today: now),
          days: daysUntil(p.expirationDate, now),
        ),
    ]..sort((a, b) => a.days.compareTo(b.days));

    final counts = {
      for (final f in _filters) f: rows.where((r) => _matches(f, r)).length,
    };
    final attention =
        rows.where((r) => r.status != ProductShelfStatus.good).length;
    final visible = rows.where((r) => _matches(_filter, r)).toList();

    final total = rows.length;
    final summary = total == 0
        ? 'No products on your shelf yet.'
        : attention == 0
            ? 'All $total ${total == 1 ? 'product is' : 'products are'} in good shape.'
            : '$total ${total == 1 ? 'product' : 'products'}, '
                '$attention ${attention == 1 ? 'needs' : 'need'} attention.';

    final badgeColor = total == 0
        ? _accentEmerald
        : (attention == 0 ? _accentEmerald : _accentAmber);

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
              // Vibrant shelf overview card
              Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _accentMintSoft.withValues(alpha: 0.72),
                      const Color(0xFFE0F2FE).withValues(alpha: 0.55),
                      _surfaceCard,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _accentEmerald.withValues(alpha: 0.22)),
                  boxShadow: [
                    BoxShadow(
                      color: _accentEmerald.withValues(alpha: 0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                total == 0 || attention == 0
                                    ? Icons.check_circle_rounded
                                    : Icons.notifications_active_rounded,
                                size: 14,
                                color: badgeColor,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                total == 0
                                    ? 'Shelf Ready'
                                    : (attention == 0 ? 'All Healthy' : '$attention Attention'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: badgeColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FutureBuilder<UserProfile>(
                      future: _profile,
                      builder: (context, snapshot) {
                        final profile = snapshot.data;
                        final name = profile == null
                            ? ''
                            : (profile.firstName.isEmpty
                                ? profile.email
                                : profile.firstName);
                        return Text(
                          name.isEmpty ? 'Welcome back' : 'Hi, $name',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: _inkPrimary,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      summary,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: _inkSecondary,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in _filters)
                          _buildFilterChip(f, counts[f] ?? 0),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (visible.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 44,
                    horizontal: 20,
                  ),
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
                        _products.isEmpty
                            ? 'No products yet.'
                            : 'No products match this filter.',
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
                      for (var i = 0; i < visible.length; i++) ...[
                        ColoredBox(
                          color: _rowTint(visible[i].status),
                          child: ProductTile(
                            product: visible[i].product,
                            status: visible[i].status,
                            daysLeft: visible[i].days,
                            onTap: () => showProductDetails(
                              context,
                              visible[i].product,
                              visible[i].days,
                            ),
                          ),
                        ),
                        if (i < visible.length - 1)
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

  Widget _buildFilterChip(ProductShelfStatus? filter, int count) {
    final selected = _filter == filter;
    final accent = _chipAccent(filter);
    final softBg = _chipSoftBg(filter);

    return ChoiceChip(
      label: Text('${statusLabel(filter)} ($count)'),
      selected: selected,
      onSelected: (_) => setState(() => _filter = filter),
      showCheckmark: false,
      backgroundColor: _surfaceCard.withValues(alpha: 0.9),
      selectedColor: softBg,
      side: BorderSide(
        color: selected ? accent.withValues(alpha: 0.45) : _borderHairline,
      ),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      labelStyle: TextStyle(
        color: selected ? accent : _inkSecondary,
        fontSize: 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }
}

bool _matches(ProductShelfStatus? filter, _Row row) =>
    filter == null || row.status == filter;