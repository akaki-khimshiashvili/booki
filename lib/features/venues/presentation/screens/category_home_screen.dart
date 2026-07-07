// lib/features/venues/presentation/screens/category_home_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/language_switcher.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import 'category_venues_screen.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../../l10n/generated/app_localizations.dart';

class CategoryDefinition {
  final String title;
  final IconData icon;
  final List<String> categoryKeys; // matches venues.primary_category values

  const CategoryDefinition({
    required this.title,
    required this.icon,
    required this.categoryKeys,
  });
}

const categories = <CategoryDefinition>[
  CategoryDefinition(
    title: 'Restaurants & Cafes',
    icon: Icons.restaurant_outlined,
    categoryKeys: ['restaurant', 'cafe'],
  ),
  CategoryDefinition(
    title: 'Gaming Hubs',
    icon: Icons.sports_esports_outlined,
    categoryKeys: ['gaming_hub'],
  ),
];

class CategoryHomeScreen extends ConsumerWidget {
  const CategoryHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Booki'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
            },
          ),
        ],
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: categories.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.1,
        ),
        itemBuilder: (context, index) {
          final category = categories[index];
          return _CategoryCard(
            category: category,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CategoryVenuesScreen(category: category),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final CategoryDefinition category;
  final VoidCallback onTap;

  const _CategoryCard({required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              category.icon,
              size: 40,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              category.title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}
