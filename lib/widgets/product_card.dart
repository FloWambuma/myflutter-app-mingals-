import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/product_model.dart';
import '../providers/cart_provider.dart';
import '../services/firebase_service.dart';

class ProductCard extends StatefulWidget {
  final ProductModel product;
  final VoidCallback? onTap;

  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
  });

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  final FirebaseService _service = FirebaseService();
  bool isWishlisted = false;
  bool addingToCart = false;

  void _showMessage(String msg, {bool success = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: success ? Colors.green : Colors.red,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// ❤️ Toggle wishlist
  Future<void> _toggleWishlist() async {
    try {
      setState(() => isWishlisted = !isWishlisted);

      if (isWishlisted) {
        await _service.addToWishlist(widget.product);
        _showMessage("Added to Wishlist ❤️");
      } else {
        await _service.removeFromWishlist(widget.product.id!);
        _showMessage("Removed from Wishlist");
      }
    } catch (e) {
      setState(() => isWishlisted = !isWishlisted);
      _showMessage("Failed: $e", success: false);
    }
  }

  /// 🛒 Add to cart using provider
  Future<void> _addToCart() async {
    if (addingToCart) return;
    setState(() => addingToCart = true);

    try {
      final cart = Provider.of<CartProvider>(context, listen: false);
      await cart.addItem(widget.product);
      _showMessage("✅ Added to Cart!");
    } catch (e) {
      _showMessage("Failed: $e", success: false);
    } finally {
      setState(() => addingToCart = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final image = product.images.isNotEmpty
        ? product.images.first
        : "https://via.placeholder.com/150";

    return GestureDetector(
      onTap: widget.onTap,
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// 🖼️ Product Image
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
              child: Image.network(
                image,
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),

            /// 📋 Product Info
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Ksh ${product.price.toStringAsFixed(2)}",
                    style: const TextStyle(
                      color: Colors.deepOrange,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),

            /// 🔘 Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // ❤️ Wishlist
                IconButton(
                  icon: Icon(
                    isWishlisted ? Icons.favorite : Icons.favorite_border,
                    color: isWishlisted ? Colors.red : Colors.grey,
                  ),
                  onPressed: _toggleWishlist,
                ),

                // 🛒 Add to Cart
                IconButton(
                  icon: addingToCart
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_shopping_cart),
                  onPressed: addingToCart ? null : _addToCart,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
