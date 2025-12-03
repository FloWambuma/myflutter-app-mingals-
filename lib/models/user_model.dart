class UserModel {
  final String uid;
  final String name;
  final String email;
  final String? profileImage;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.profileImage,
  });

  factory UserModel.fromMap(Map<String, dynamic> data) {
    return UserModel(
      uid: data['uid'],
      name: data['name'],
      email: data['email'],
      profileImage: data['profileImage'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'profileImage': profileImage,
    };
  }
}
