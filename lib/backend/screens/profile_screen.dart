import 'package:flutter/material.dart';

import 'package:skin_care/backend/models/user_profile.dart';
import 'package:skin_care/backend/screens/profile_backend.dart';

/// Profile page: who the user is, how much they track, editable name, sign out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.backend});

  final ProfileBackend backend;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _bgCanvas = Color(0xFFF6F8F7);
  static const _surfaceCard = Color(0xFFFFFFFF);
  static const _borderHairline = Color(0xFFDCE5E1);
  static const _inkPrimary = Color(0xFF13221E);
  static const _inkSecondary = Color(0xFF566863);
  static const _accentEmerald = Color(0xFF1B7A62);
  static const _accentMintSoft = Color(0xFFD8F3EA);
  static const _accentSky = Color(0xFF0284C7);
  static const _accentSkySoft = Color(0xFFE0F2FE);
  static const _accentCoral = Color(0xFFDC2626);
  static const _accentCoralSoft = Color(0xFFFEE2E2);

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();

  ProfileSummary? _summary;
  bool _loading = true;
  bool _failed = false;
  bool _editing = false;
  bool _saving = false;
  bool _signingOut = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final summary = await widget.backend.loadSummary();
      if (!mounted) return;
      setState(() {
        _summary = summary;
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

  void _startEditing(UserProfile profile) {
    _firstNameController.text = profile.firstName;
    _lastNameController.text = profile.lastName;
    setState(() {
      _editing = true;
      _error = null;
    });
  }

  void _cancelEditing() => setState(() {
        _editing = false;
        _error = null;
      });

  Future<void> _save(ProfileSummary summary) async {
    setState(() {
      _saving = true;
      _error = null;
    });

    String? error;
    ProfileSummary? updated;
    try {
      // Email is left as is: it's the sign-in email, see the note in the form.
      final profile = await widget.backend.updateProfile(
        summary.profile.copyWith(
          firstName: _firstNameController.text,
          lastName: _lastNameController.text,
        ),
      );
      updated = ProfileSummary(
        profile: profile,
        productCount: summary.productCount,
        activeCategoryCount: summary.activeCategoryCount,
      );
    } on FormatException catch (e) {
      error = e.message; // validation message from ProfileBackend
    } catch (_) {
      error = 'Couldn\'t save your changes. Please try again.';
    }

    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
      if (updated != null) {
        _summary = updated;
        _editing = false;
      }
    });
    if (updated != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved')));
    }
  }

  Future<void> _logout() async {
    setState(() => _signingOut = true);
    try {
      await widget.backend.logout();
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Couldn\'t sign out. Please try again.')),
      );
      return;
    }
    if (!mounted) return;
    // The auth gate swaps to the login screen underneath; close this page too.
    Navigator.of(context).popUntil((route) => route.isFirst);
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
        titleSpacing: 8,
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
                Icons.person_rounded,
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
                  'Profile',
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
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final summary = _summary;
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
    if (_failed || summary == null) {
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
                'Couldn\'t load your profile.',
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
                child: const Text(
                  'Try again',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final theme = Theme.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
          children: [
            _ProfileHeader(profile: summary.profile),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    value: summary.productCount,
                    label: summary.productCount == 1 ? 'Product' : 'Products',
                    accent: _accentEmerald,
                    softBg: _accentMintSoft,
                    icon: Icons.inventory_2_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Stat(
                    value: summary.activeCategoryCount,
                    label: summary.activeCategoryCount == 1
                        ? 'Category in use'
                        : 'Categories in use',
                    accent: _accentSky,
                    softBg: _accentSkySoft,
                    icon: Icons.category_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(20),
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
              child: _buildDetails(theme, summary),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _signingOut ? null : _logout,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sign out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _accentCoral,
                backgroundColor: _accentCoralSoft.withValues(alpha: 0.35),
                side: BorderSide(color: _accentCoral.withValues(alpha: 0.35)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetails(ThemeData theme, ProfileSummary summary) {
    final profile = summary.profile;
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: _accentEmerald,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Details',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: _inkPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (!_editing)
              TextButton.icon(
                onPressed: () => _startEditing(profile),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text('Edit'),
                style: TextButton.styleFrom(
                  foregroundColor: _accentEmerald,
                  backgroundColor: _accentMintSoft.withValues(alpha: 0.65),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_editing) ...[
          TextField(
            controller: _firstNameController,
            enabled: !_saving,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'First name',
              filled: true,
              fillColor: _bgCanvas,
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
          const SizedBox(height: 14),
          TextField(
            controller: _lastNameController,
            enabled: !_saving,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Last name',
              filled: true,
              fillColor: _bgCanvas,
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
          const SizedBox(height: 14),
          _DetailRow(label: 'Email', value: profile.email),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _accentSkySoft.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _accentSky.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, size: 16, color: _accentSky),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Your email is used to sign in, so it can\'t be changed here.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: _inkSecondary, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _accentCoralSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _error!,
                style: TextStyle(
                  color: _accentCoral.isNotEmpty ? _accentCoral : scheme.error,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : () => _save(summary),
            style: FilledButton.styleFrom(
              backgroundColor: _accentEmerald,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Save changes'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _saving ? null : _cancelEditing,
            style: TextButton.styleFrom(foregroundColor: _inkSecondary),
            child: const Text('Cancel'),
          ),
        ] else ...[
          _DetailRow(label: 'First name', value: profile.firstName),
          const Divider(height: 1, color: _borderHairline),
          _DetailRow(label: 'Last name', value: profile.lastName),
          const Divider(height: 1, color: _borderHairline),
          _DetailRow(label: 'Email', value: profile.email),
        ],
      ],
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasName = profile.fullName.isNotEmpty;
    final since = profile.memberSince;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _ProfileScreenState._accentMintSoft.withValues(alpha: 0.75),
            _ProfileScreenState._accentSkySoft.withValues(alpha: 0.55),
            _ProfileScreenState._surfaceCard,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _ProfileScreenState._accentEmerald.withValues(alpha: 0.24),
        ),
        boxShadow: [
          BoxShadow(
            color: _ProfileScreenState._accentEmerald.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  _ProfileScreenState._accentEmerald,
                  _ProfileScreenState._accentSky,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: CircleAvatar(
              radius: 40,
              backgroundColor: _ProfileScreenState._surfaceCard,
              child: CircleAvatar(
                radius: 37,
                backgroundColor: _ProfileScreenState._accentMintSoft,
                child: Text(
                  _initials(profile),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: _ProfileScreenState._accentEmerald,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            hasName ? profile.fullName : profile.email,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: _ProfileScreenState._inkPrimary,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          if (hasName) ...[
            const SizedBox(height: 4),
            Text(
              profile.email,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: _ProfileScreenState._inkSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          if (since != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: _ProfileScreenState._surfaceCard.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: _ProfileScreenState._accentEmerald.withValues(alpha: 0.2),
                ),
              ),
              child: Text(
                'Member since ${_months[since.month - 1]} ${since.year}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _ProfileScreenState._accentEmerald,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    required this.accent,
    required this.softBg,
    required this.icon,
  });

  final int value;
  final String label;
  final Color accent;
  final Color softBg;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            softBg.withValues(alpha: 0.65),
            _ProfileScreenState._surfaceCard,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(height: 10),
          Text(
            '$value',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: _ProfileScreenState._inkSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: _ProfileScreenState._inkSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? 'Not set' : value,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: value.isEmpty
                    ? _ProfileScreenState._inkSecondary
                    : _ProfileScreenState._inkPrimary,
                fontWeight: value.isEmpty ? FontWeight.w400 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension on Color {
  bool get isNotEmpty => true;
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _initials(UserProfile profile) {
  final letters = [profile.firstName, profile.lastName]
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .map((s) => s[0].toUpperCase())
      .join();
  if (letters.isNotEmpty) return letters;
  return profile.email.isNotEmpty ? profile.email[0].toUpperCase() : '?';
}