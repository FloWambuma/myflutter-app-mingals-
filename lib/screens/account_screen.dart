import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../utils/utility_colors.dart';
import '../services/firebase_service.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final FirebaseService _service = FirebaseService();
  final User? user = FirebaseAuth.instance.currentUser;

  Map<String, dynamic>? profile;
  List<Map<String, dynamic>> purchases = [];
  bool loading = true;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAccount();
  }

  Future<void> _loadAccount() async {
    setState(() => loading = true);
    try {
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user!.uid)
            .get();

        profile = doc.exists
            ? doc.data()
            : {
                'name': user!.displayName ?? 'User',
                'email': user!.email ?? '',
                'points': 0,
                'phone': '',
                'role': 'Customer',
              };

        // Fill controllers
        _nameController.text = profile?['name'] ?? '';
        _phoneController.text = profile?['phone'] ?? '';

        // Get purchases using updated method
        final orders = await _service.getOrders(uid: user!.uid);
        purchases = orders;

        // Save default profile if user doc doesn't exist
        if (!doc.exists) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user!.uid)
              .set({
            'name': profile?['name'] ?? '',
            'email': profile?['email'] ?? '',
            'phone': profile?['phone'] ?? '',
            'points': 0,
            'role': 'Customer',
            'createdAt': FieldValue.serverTimestamp(),
            'accountOrders': [],
          });
        }
      }
    } catch (e) {
      profile ??= {
        'name': user?.displayName ?? 'User',
        'email': user?.email ?? '',
        'points': 0,
        'phone': '',
        'role': 'Customer',
      };
      purchases = [];
    }
    setState(() => loading = false);
  }

  Future<void> _updateProfile() async {
    if (user == null) return;
    setState(() => loading = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(user!.uid).update({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
      });
      profile?['name'] = _nameController.text.trim();
      profile?['phone'] = _phoneController.text.trim();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Profile updated successfully")));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Failed to update profile")));
    }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text("Account"),
          backgroundColor: AppColors.primary,
        ),
        body: const Center(
          child: Text("Please log in to see account details."),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Account"),
        backgroundColor: AppColors.primary,
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _updateProfile,
            tooltip: 'Save Profile',
          )
        ],
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : RefreshIndicator(
              onRefresh: _loadAccount,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _buildProfileCard(),
                  const SizedBox(height: 18),
                  const Text(
                    "Purchase History",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 10),
                  purchases.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(
                            child: Text(
                              "No purchases made yet.",
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        )
                      : Column(
                          children: purchases.map((item) => _purchaseTile(item)).toList(),
                        ),
                ],
              ),
            ),
    );
  }

  Widget _buildProfileCard() {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: AppColors.primary.withOpacity(.8),
              child: Text(
                (_nameController.text.isNotEmpty ? _nameController.text : 'U')
                    .substring(0, 1)
                    .toUpperCase(),
                style: const TextStyle(fontSize: 26, color: Colors.white),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      border: InputBorder.none,
                    ),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(profile?['email'] ?? "", style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _phoneController,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      border: InputBorder.none,
                    ),
                    keyboardType: TextInputType.phone,
                  ),
                ],
              ),
            ),
            Column(
              children: [
                const Text("Points", style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 6),
                Text(
                  "${profile?['points'] ?? 0}",
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                )
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _purchaseTile(Map<String, dynamic> item) {
    ImageProvider img;

    try {
      if (item['items'] != null &&
          item['items'].isNotEmpty &&
          item['items'][0]['images'] != null &&
          item['items'][0]['images'].isNotEmpty) {
        img = MemoryImage(base64Decode(item['items'][0]['images'][0]));
      } else {
        img = const AssetImage('assets/images/no_image.png');
      }
    } catch (_) {
      img = const AssetImage('assets/images/no_image.png');
    }

    final delivered = (item['status'] ?? '').toLowerCase() == 'delivered';
    final pickup = item['pickupPoint'] ?? "-";

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image(image: img, width: 60, height: 60, fit: BoxFit.cover),
        ),
        title: Text(item['items']?[0]['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Pickup/Delivery: $pickup"),
            Row(
              children: [
                const Text("Status: "),
                Text(
                  delivered ? "Delivered" : "Pending",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: delivered ? Colors.green : Colors.orange,
                  ),
                ),
              ],
            )
          ],
        ),
        trailing: Text(
          "Ksh ${item['totalPrice']?.toStringAsFixed(0) ?? "-"}",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
