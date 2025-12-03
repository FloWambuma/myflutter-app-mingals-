// lib/screens/home_screen.dart
import 'dart:convert';
import 'package:flutter/material.dart' hide CarouselController;
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:carousel_slider/carousel_slider.dart';

import '../services/firebase_service.dart';
import '../services/auth_service.dart';
import '../utils/utility_colors.dart';
import '../widgets/search_bar.dart';
import '../models/product_model.dart';
import '../providers/cart_provider.dart';
import '../providers/wishlist_provider.dart';
import 'product_details_screen.dart';
import 'login_screen.dart';
import 'account_screen.dart';
import 'cart_screen.dart';
import 'wishlist_screen.dart';

/// HomeScreen with local dark/light mode toggle (moon icon in AppBar).
/// This file is self-contained: it wraps the screen in a ChangeNotifierProvider
/// that manages dark/light for this screen only. Copy & replace your existing
/// file with this one.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// Local ThemeNotifier that controls colors for this screen.
/// It's intentionally local so you can drop this file in without changing app root.
class ThemeNotifier extends ChangeNotifier {
  bool _isDark = true;

  bool get isDark => _isDark;

  void toggle() {
    _isDark = !_isDark;
    notifyListeners();
  }

  // Colors used across the screen (tweak here if desired)
  Color get backgroundColor => _isDark ? const Color(0xFF0B0B0D) : const Color(0xFFF5F5F5);
  Color get appBarColor => _isDark ? const Color(0xFF1F1F1F) : Colors.orangeAccent;
  Color get appBarTitleColor => _isDark ? Colors.white : Colors.black;
  Color get accentColor => Colors.orangeAccent;
  Color get cardColor => _isDark ? const Color(0xFF161616) : Colors.white;
  Color get cardTextColor => _isDark ? Colors.white : Colors.black87;
  Color get secondaryTextColor => _isDark ? Colors.grey.shade400 : Colors.grey.shade700;
  Color get categorySelectedBg => _isDark ? Colors.orangeAccent : Colors.orangeAccent;
  Color get categoryUnselectedBg => _isDark ? Colors.grey.shade800 : Colors.grey.shade200;
  Color get categorySelectedText => _isDark ? Colors.black : Colors.black;
  Color get categoryUnselectedText => _isDark ? Colors.orangeAccent : Colors.orangeAccent;
  Color get loaderColor => Colors.orangeAccent;
  Color get badgeColor => Colors.redAccent;
}

class _HomeScreenState extends State<HomeScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  final AuthService _authService = AuthService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  int _currentBanner = 0;

  final List<String> banners = [
    'assets/images/banner.jpeg',
    'assets/images/banner2.jpeg',
    'assets/images/banner3.jpeg',
  ];

  final List<String> categories = [
    'All',
    'Sneakers',
    'Formal',
    'Running',
    'Kids',
  ];

  String selectedCategory = 'All';

  // Require login before performing actions like adding to cart or wishlist
  Future<void> _requireLogin(Function() action) async {
    final loggedIn = await _authService.isLoggedIn();
    if (!loggedIn) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      return;
    }
    action();
  }

  @override
  Widget build(BuildContext context) {
    // Wrap the screen with a local ThemeNotifier so toggle is self-contained.
    return ChangeNotifierProvider<ThemeNotifier>(
      create: (_) => ThemeNotifier(),
      builder: (context, _) {
        final theme = Provider.of<ThemeNotifier>(context);
        final cartProvider = Provider.of<CartProvider>(context);
        final wishlistProvider = Provider.of<WishlistProvider>(context);

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: AppBar(
            backgroundColor: theme.appBarColor,
            elevation: 2,
            centerTitle: true,
            title: Text(
              'Mingals Sneakers Shop',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: theme.appBarTitleColor,
              ),
            ),
            leading: IconButton(
              icon: Icon(Icons.person, color: theme.appBarTitleColor),
              onPressed: () {
                _requireLogin(() {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AccountScreen()),
                  );
                });
              },
            ),
            actions: [
              // Theme toggle (moon/sun) - placed before wishlist & cart
              Padding(
                padding: const EdgeInsets.only(right: 6.0),
                child: IconButton(
                  tooltip: theme.isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                  onPressed: () {
                    Provider.of<ThemeNotifier>(context, listen: false).toggle();
                  },
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (child, animation) {
                      return RotationTransition(turns: animation, child: FadeTransition(opacity: animation, child: child));
                    },
                    child: theme.isDark
                        ? const Icon(
                            Icons.dark_mode,
                            key: ValueKey('dark'),
                            color: Colors.white,
                          )
                        : const Icon(
                            Icons.light_mode,
                            key: ValueKey('light'),
                            color: Colors.black,
                          ),
                  ),
                ),
              ),

              // Wishlist icon + badge
              Stack(
                children: [
                  IconButton(
                    icon: Icon(Icons.favorite_border, color: theme.appBarTitleColor),
                    onPressed: () {
                      _requireLogin(() {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const WishlistScreen()),
                        );
                      });
                    },
                  ),
                  if (wishlistProvider.count > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: _badge(wishlistProvider.count, theme),
                    ),
                ],
              ),

              // Cart icon + badge
              Stack(
                children: [
                  IconButton(
                    icon: Icon(Icons.shopping_cart_outlined, color: theme.appBarTitleColor),
                    onPressed: () {
                      _requireLogin(() {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CartScreen()),
                        );
                      });
                    },
                  ),
                  if (cartProvider.count > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: _badge(cartProvider.count, theme),
                    ),
                ],
              ),
            ],
          ),
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search bar (keeps its own styling; you may want to update it later to use theme)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: CustomSearchBar(
                    // If CustomSearchBar uses Theme.of(context) it will adapt; otherwise edit it as needed.
                  ),
                ),

                SizedBox(
                  height: 180,
                  child: CarouselSlider.builder(
                    itemCount: banners.length,
                    itemBuilder: (context, index, realIdx) => _bannerCard(banners[index], theme),
                    options: CarouselOptions(
                      height: 180,
                      autoPlay: true,
                      enlargeCenterPage: true,
                      viewportFraction: 0.9,
                      onPageChanged: (index, reason) {
                        setState(() => _currentBanner = index);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _categorySection(theme),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: _buildProductsStream(theme),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _badge(int count, ThemeNotifier theme) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: theme.badgeColor,
        shape: BoxShape.circle,
      ),
      child: Text(
        count.toString(),
        style: const TextStyle(
            color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _bannerCard(String image, ThemeNotifier theme) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.asset(
          image,
          fit: BoxFit.cover,
          width: double.infinity,
          // You could add colorBlendMode and color here to tint banners if desired per theme.
        ),
      ),
    );
  }

  Widget _categorySection(ThemeNotifier theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 14, bottom: 8),
          child: Text(
            "Categories",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: theme.cardTextColor,
            ),
          ),
        ),
        SizedBox(
          height: 90,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final cat = categories[index];
              final isSelected = selectedCategory == cat;
              return GestureDetector(
                onTap: () => setState(() => selectedCategory = cat),
                child: _categoryCard(cat, isSelected, theme),
              );
            },
          ),
        )
      ],
    );
  }

  Widget _categoryCard(String cat, bool selected, ThemeNotifier theme) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? theme.categorySelectedBg : theme.categoryUnselectedBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _getCategoryIcon(cat),
            color: selected ? theme.categorySelectedText : theme.categoryUnselectedText,
          ),
          const SizedBox(height: 6),
          Text(
            cat,
            style: TextStyle(
              color: selected ? theme.categorySelectedText : theme.categoryUnselectedText,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductsStream(ThemeNotifier theme) {
    return StreamBuilder<QuerySnapshot>(
      stream: selectedCategory == 'All'
          ? _firestore.collection('products').snapshots()
          : _firestore
              .collection('products')
              .where('category', isEqualTo: selectedCategory.toLowerCase())
              .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: CircularProgressIndicator(color: theme.loaderColor),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Text(
                'No products found',
                style: TextStyle(fontSize: 14, color: theme.secondaryTextColor),
              ),
            ),
          );
        }

        final products = snapshot.data!.docs
            .map((doc) {
              final data = doc.data();
              if (data is Map<String, dynamic>) {
                return ProductModel.fromMap(data, doc.id);
              }
              return null;
            })
            .whereType<ProductModel>()
            .toList();

        return GridView.builder(
          itemCount: products.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.78,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemBuilder: (context, index) {
            return _buildProductCard(products[index], theme);
          },
        );
      },
    );
  }

  Widget _buildProductCard(ProductModel product, ThemeNotifier theme) {
    ImageProvider img;
    try {
      if (product.images.isNotEmpty) {
        final bytes = base64Decode(product.images[0]);
        img = MemoryImage(bytes);
      } else {
        img = const AssetImage("assets/images/no_image.png");
      }
    } catch (_) {
      img = const AssetImage("assets/images/no_image.png");
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailsScreen(
              id: product.id,
              name: product.name,
              price: product.price,
              category: product.category,
              description: product.description,
              images: product.images,
              stock: product.stock,
              sizes: product.sizes,
              colors: product.colors,
            ),
          ),
        );
      },
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 4,
        color: theme.cardColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: Image(
                  image: img,
                  fit: BoxFit.cover,
                  width: double.infinity,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name,
                      style: TextStyle(
                          fontWeight: FontWeight.bold, color: theme.cardTextColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text('Ksh ${product.price.toStringAsFixed(0)}',
                      style: TextStyle(
                          color: theme.accentColor,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getCategoryIcon(String cat) {
    switch (cat) {
      case 'Sneakers':
        return Icons.directions_run;
      case 'Running':
        return Icons.directions_walk;
      case 'Casual':
        return Icons.style;
      case 'Formal':
        return Icons.workspace_premium;
      case 'Accessories':
        return Icons.watch;
      case 'Kids':
        return Icons.child_care;
      default:
        return Icons.apps;
    }
  }
}
