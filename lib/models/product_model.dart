import 'package:flutter/foundation.dart';

class ProductModel {
  final String id;
  final String name;
  final double price;
  final String description;
  final String category;
  final List<String> images;
  final int stock;
  final List<String> sizes;
  final List<String> colors;

  // Optional quantity for cart purposes
  int quantity;

  ProductModel({
    required this.id,
    required this.name,
    required this.price,
    required this.description,
    required this.category,
    required this.images,
    required this.stock,
    this.sizes = const [],
    this.colors = const [],
    this.quantity = 1,
  });

  factory ProductModel.fromMap(Map<String, dynamic> map, String id) {
    return ProductModel(
      id: id,
      name: map['name'] ?? '',
      price: (map['price'] ?? 0).toDouble(),
      description: map['description'] ?? '',
      category: map['category'] ?? '',
      images: map['images'] != null ? List<String>.from(map['images']) : [],
      stock: map['stock'] ?? 0,
      sizes: map['sizes'] != null ? List<String>.from(map['sizes']) : [],
      colors: map['colors'] != null ? List<String>.from(map['colors']) : [],
      quantity: map['qty'] != null ? (map['qty'] as int) : 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'price': price,
      'description': description,
      'category': category,
      'images': images,
      'stock': stock,
      'sizes': sizes,
      'colors': colors,
      'qty': quantity,
    };
  }
}
