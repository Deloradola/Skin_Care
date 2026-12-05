import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:skin_care/backend/repositories/firebase_auth_repository.dart';
import 'package:skin_care/backend/repositories/product_repository.dart';
import 'package:skin_care/backend/screens/add_product_backend.dart';
import 'package:skin_care/backend/screens/alerts_backend.dart';
import 'package:skin_care/backend/screens/inventory_backend.dart';
import 'package:skin_care/backend/screens/product_home_screen.dart';
import 'package:skin_care/backend/screens/alerts_screen.dart';
import 'package:skin_care/backend/screens/Inventory_screen.dart';

/// Signed-in app frame: Home, Inventory and Alerts behind a bottom bar.
/// Each tab keeps its own state while you switch between them.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.user,
    required this.authRepository,
    required this.productRepository,
    required this.profileRepositoryFactory,
  });

  final User user;
  final FirebaseAuthRepository authRepository;
  final ProductRepository productRepository;
  final ProfileRepositoryFactory profileRepositoryFactory;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  late final InventoryBackend _inventoryBackend =
      InventoryBackend(widget.productRepository);
  late final AlertsBackend _alertsBackend =
      AlertsBackend(widget.productRepository);
  late final AddProductBackend _addProductBackend =
      AddProductBackend(widget.productRepository);

  // Bumped when a product changes (use, restock, remove) so every tab reloads.
  final _productsChanged = ValueNotifier<int>(0);

  @override
  void dispose() {
    _productsChanged.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          ProductsHomeScreen(
            user: widget.user,
            authRepository: widget.authRepository,
            productRepository: widget.productRepository,
            profileRepositoryFactory: widget.profileRepositoryFactory,
            productsChanged: _productsChanged,
          ),
          InventoryScreen(
            backend: _inventoryBackend,
            addProductBackend: _addProductBackend,
            productsChanged: _productsChanged,
          ),
          AlertsScreen(
            backend: _alertsBackend,
            productsChanged: _productsChanged,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Inventory',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications),
            label: 'Alerts',
          ),
        ],
      ),
    );
  }
}