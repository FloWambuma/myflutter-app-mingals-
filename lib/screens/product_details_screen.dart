import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/firebase_service.dart';
import '../models/product_model.dart'; // adjust path if needed

class ProductDetailsScreen extends StatefulWidget {
  final String id;
  final String name;
  final double price;
  final String category;
  final String description;
  final List<String> images;
  final int stock;
  final List<String> sizes;
  final List<String> colors;

  const ProductDetailsScreen({
    Key? key,
    required this.id,
    required this.name,
    required this.price,
    required this.category,
    required this.description,
    required this.images,
    required this.stock,
    required this.sizes,
    required this.colors,
  }) : super(key: key);

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  final FirebaseService _service = FirebaseService();
  bool isWishlisted = false;
  bool addingToCart = false;

  void _showMessage(String msg, {bool success = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: success ? Colors.green : Colors.red,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  ProductModel get _product => ProductModel(
        id: widget.id,
        name: widget.name,
        price: widget.price,
        category: widget.category,
        images: widget.images,
        description: widget.description,
        stock: widget.stock,
        sizes: widget.sizes,
        colors: widget.colors,
      );

  Future<void> _toggleWishlist() async {
    final user = _service.auth.currentUser;
    if (user == null) {
      _showMessage("Please log in first", success: false);
      return;
    }

    try {
      if (isWishlisted) {
        await _service.removeFromWishlist(widget.id);
        _showMessage("Removed from Wishlist");
      } else {
        await _service.addToWishlist(_product);
        _showMessage("Added to Wishlist 🎉");
      }

      setState(() => isWishlisted = !isWishlisted);
    } catch (e) {
      _showMessage("Failed: $e", success: false);
    }
  }

  Future<void> _addToCart() async {
    final user = _service.auth.currentUser;
    if (user == null) {
      _showMessage("Please log in first", success: false);
      return;
    }

    try {
      if (addingToCart) return;
      setState(() => addingToCart = true);

      await _service.addToCart(_product);

      _showMessage("✅ Added to cart!");
    } catch (e) {
      _showMessage("Failed: $e", success: false);
    } finally {
      setState(() => addingToCart = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ImageProvider img;
    try {
      if (widget.images.isNotEmpty) {
        img = MemoryImage(base64Decode(widget.images[0]));
      } else {
        img = const AssetImage('assets/images/no_image.png');
      }
    } catch (_) {
      img = const AssetImage('assets/images/no_image.png');
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        foregroundColor: Colors.white,
        backgroundColor: Colors.black,
        actions: [
          IconButton(
            onPressed: _toggleWishlist,
            icon: Icon(
              isWishlisted ? Icons.favorite : Icons.favorite_border,
              color: isWishlisted ? Colors.red : Colors.white,
            ),
          ),
          IconButton(
            onPressed: _addToCart,
            icon: const Icon(Icons.add_shopping_cart),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(12),
          height: 65,
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _toggleWishlist,
                  icon: Icon(isWishlisted ? Icons.favorite : Icons.favorite_border),
                  label: const Text("Wishlist"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isWishlisted ? Colors.red : Colors.grey,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _addToCart,
                  icon: addingToCart
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.add_shopping_cart),
                  label: const Text("Add to Cart"),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.black),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Image(image: img, width: double.infinity, height: 250, fit: BoxFit.cover),
            const SizedBox(height: 16),
            Text(widget.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Ksh ${widget.price.toStringAsFixed(0)}',
                style: const TextStyle(fontSize: 18, color: Colors.green)),
            const SizedBox(height: 12),
            Text('Category: ${widget.category}'),
            Text('Stock: ${widget.stock}'),
            const SizedBox(height: 16),
            Text('Description:', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(widget.description),
            const SizedBox(height: 16),
            if (widget.sizes.isNotEmpty)
              Text('Available Sizes: ${widget.sizes.join(", ")}'),
            if (widget.colors.isNotEmpty)
              Text('Available Colors: ${widget.colors.join(", ")}'),
          ],
        ),
      ),
    );
  }
}
